//! Smart Auto (src/shared/Combat/SmartAuto.luau): try every choice on a private copy of the battle,
//! measure what it did, keep the best score. Exactly the Lua rule; the only shortcut is that the copy
//! that played the winning move becomes the battle, instead of playing that move a second time
//! (the rules have no randomness, so both give the same battle).
use crate::data::{Weights, W};
use crate::engine::{Battle, Id, Outcome};

/// Two spare battles, reused for every decision so no memory is allocated per move.
pub struct Scratch<'a> { bufs: [Battle<'a>; 2], before: Before, dots_after: [f64; 64] }
impl<'a> Scratch<'a> {
    pub fn new(b: &Battle<'a>) -> Scratch<'a> { Scratch { bufs: [b.clone(), b.clone()], before: Before { foe_max: 0.0, foe_atk: 0.0, ally_max: 0.0, dots: [0.0; 64], bad: [0; 64], stopped: [false; 64], ours: 0.0, n: 0, units: [Snap::default(); 64] }, dots_after: [0.0; 64] } }
}

#[inline] fn bad(u: &crate::engine::Unit) -> i32 {
    u.burning() as i32 + u.poisoned() as i32 + u.marked as i32 + (u.chill > 0) as i32
}
/// Burn and Poison damage still to come, per unit. Every Burn and Poison deals a whole number for a whole
/// number of turns, so these sums are exact in any order (the Lua adds Burns then Poisons, unit by unit).
#[inline] fn dot_totals(b: &Battle, out: &mut [f64; 64]) {
    for x in out.iter_mut().take(b.units.len()) { *x = 0.0; }
    for d in &b.dots { out[d.owner as usize] += d.dmg() * d.ticks as f64; }
}
#[inline] fn stopped(u: &crate::engine::Unit) -> bool { u.frozen || u.trapped > 0 }
fn ours(b: &Battle, side: u8) -> f64 { b.queue.iter().filter(|&&q| b.units[q as usize].side == side).count() as f64 }

/// What the score needs from the battle before the move (the same for every option).
struct Before { foe_max: f64, foe_atk: f64, ally_max: f64, dots: [f64; 64], bad: [i32; 64], stopped: [bool; 64], ours: f64, n: usize, units: [Snap; 64] }
/// The parts of a unit the score compares before and after the move.
#[derive(Clone, Copy, Default)]
struct Snap { alive: bool, side: u8, ncd: u8, regen: bool, rally: i32, hp: f64, max_hp: f64, shield: f64, atk: f64, cds: [i32; 4] }
fn before(b: &Battle, side: u8, p: &mut Before) {
    let (mut foe_max, mut foe_atk, mut ally_max) = (0.0f64, 0.0f64, 0.0f64);
    for u in &b.units {
        if u.alive { if u.side == side { ally_max += u.max_hp; } else { foe_max += u.max_hp; foe_atk += u.atk; } }
    }
    p.foe_max = foe_max.max(1.0); p.foe_atk = foe_atk.max(1.0); p.ally_max = ally_max.max(1.0); p.ours = ours(b, side);
    dot_totals(b, &mut p.dots);
    p.n = b.units.len();
    for (i, u) in b.units.iter().enumerate() {
        p.bad[i] = bad(u);
        p.stopped[i] = stopped(u);
        p.units[i] = Snap { alive: u.alive, side: u.side, ncd: u.ncd, regen: u.regen.is_some(), rally: u.rally, hp: u.hp, max_hp: u.max_hp, shield: u.shield, atk: u.atk, cds: u.cds };
    }
}

/// SmartAuto.measure + SmartAuto.score.
fn score(p: &Before, after: &Battle, side: u8, cooldown: i32, w: &Weights, dots_after: &mut [f64; 64]) -> f64 {
    let (foe_max, foe_atk, ally_max) = (p.foe_max, p.foe_atk, p.ally_max);
    let (mut damage, mut kill, mut heal, mut shield, mut loss, mut dots, mut debuff, mut buff, mut control, mut cds) =
        (0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64);
    dot_totals(after, dots_after);
    for (i, u) in p.units[..p.n].iter().enumerate() {
        let Some(v) = after.units.get(i) else { continue };
        if !u.alive { continue; }
        // Terms that are zero are skipped: adding 0 to a sum changes nothing (most units are untouched by
        // one move, so this saves most of the divisions).
        if u.side == side {
            let gained = v.hp - u.hp;
            if gained > 0.0 { heal += gained / ally_max; } else if gained < 0.0 { loss += -gained / ally_max; }
            let added = (v.shield - u.shield).max(0.0);
            if added > 0.0 { shield += added * (1.25 - u.hp / u.max_hp) / ally_max; }
            if v.rally > u.rally { buff += 1.0; }
            if v.regen.is_some() && !u.regen { buff += 1.0; }
            for (k, &left) in u.cds[..u.ncd as usize].iter().enumerate() {
                let now = v.cds().get(k).copied().unwrap_or(left);
                if left > now { cds += (left - now) as f64; }
            }
        } else {
            if u.hp != v.hp { damage += (u.hp - v.hp) / foe_max; }
            if !v.alive { kill += u.atk / foe_atk; }
            let gain = dots_after[i] - p.dots[i];
            if gain > 0.0 { dots += gain / foe_max; }
            let b = bad(v) - p.bad[i];
            if b > 0 { debuff += b as f64; }
            if v.alive && stopped(v) && !p.stopped[i] { control += u.atk / foe_atk; }
        }
    }
    let tempo = (ours(after, side) - p.ours).max(0.0);
    let combo = after.combos as f64;
    // same order as W's variants
    let vals = [damage, kill, heal, shield, loss, dots, debuff, buff, control, tempo, cds, combo];
    let mut s = 0.0;
    for &(key, wk) in &w.order {
        let value = vals[key as usize];
        if key == W::AllyLoss { s -= wk * value; } else { s += wk * value; }
    }
    s - w.cost * cooldown as f64
}

/// resolveAction(nil) for a unit Smart Auto plays. Returns SmartAuto.choose's answer (None = nothing to choose).
pub fn play<'a>(b: &mut Battle<'a>, sc: &mut Scratch<'a>) -> Option<usize> {
    let ui: Id = b.current?;
    if !b.units[ui as usize].alive { return None; }
    let ready = b.ready_abilities(ui);
    if ready.is_empty() {
        b.resolve_action(None);
        return None;
    }
    let side = b.units[ui as usize].side;
    let data: &'a crate::data::Data = b.d;
    let w: &'a Weights = b.weights.unwrap_or(&data.weights);
    let (mut best, mut best_score, mut found) = (0usize, f64::NEG_INFINITY, false);
    let mut options: smallvec::SmallVec<[usize; 5]> = smallvec::smallvec![0];
    options.extend_from_slice(&ready);
    assert!(b.units.len() <= 64, "more than 64 units");
    before(b, side, &mut sc.before);
    let bonus: smallvec::SmallVec<[f64; 5]> = options.iter().map(|&o| if o > 0 && b.condition_met(ui, b.units[ui as usize].def.abilities[o - 1].id) { data.auto_bonus } else { 0.0 }).collect();
    let mut t = 0usize; // bufs[t] is the scratch copy for the next option; bufs[1 - t] holds the best so far
    let last = options.len() - 1;
    for (k, &option) in options.iter().enumerate() {
        let cooldown = if option > 0 { b.units[ui as usize].def.abilities[option - 1].cooldown } else { 0 };
        if k == last && found {
            // The last option can be played on the battle itself (saves a copy): everything the score
            // compares against was saved in `before`, and a better earlier option is swapped back in.
            let (smart, weights) = (b.smart_auto, b.weights);
            b.smart_auto = false;
            b.combos = 0;
            b.resolve_pick(ui, option);
            let s = score(&sc.before, b, side, cooldown, w, &mut sc.dots_after) + bonus[k];
            if s > best_score + 1e-9 {
                best = option;
            } else {
                std::mem::swap(b, &mut sc.bufs[1 - t]);
            }
            b.smart_auto = smart;
            b.weights = weights;
            return Some(best);
        }
        let tr = &mut sc.bufs[t];
        tr.clone_from(b);
        tr.smart_auto = false;
        tr.combos = 0;
        tr.resolve_pick(ui, option);
        let s = score(&sc.before, &sc.bufs[t], side, cooldown, w, &mut sc.dots_after) + bonus[k];
        if s > best_score + 1e-9 {
            best = option;
            best_score = s;
            found = true;
            t = 1 - t;
        }
    }
    if found {
        let (smart, weights) = (b.smart_auto, b.weights);
        std::mem::swap(b, &mut sc.bufs[1 - t]);
        b.smart_auto = smart;
        b.weights = weights;
    } else {
        b.resolve_action(Some(best));
    }
    Some(best)
}

/// One whole fight on Auto, as the game plays it (startTurn, resolveAction(nil), endTurn).
pub fn run<'a>(b: &mut Battle<'a>, sc: &mut Scratch<'a>) -> Outcome {
    loop {
        if b.start_turn() {
            let ui = b.current.unwrap();
            if b.smart_applies(ui) { play(b, sc); } else { b.resolve_action(None); }
        }
        if let Some(r) = b.end_turn() { return r; }
    }
}
