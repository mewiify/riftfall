//! Smart Auto (src/shared/Combat/SmartAuto.luau): try every choice on a private copy of the battle,
//! measure what it did, keep the best score. Exactly the Lua rule; the only shortcut is that the copy
//! that played the winning move becomes the battle, instead of playing that move a second time
//! (the rules have no randomness, so both give the same battle).
use crate::data::{Weights, W};
use crate::engine::{Battle, Id, Outcome};

/// Two spare battles, reused for every decision so no memory is allocated per move.
pub struct Scratch<'a> { try_: Battle<'a>, best: Battle<'a> }
impl<'a> Scratch<'a> {
    pub fn new(b: &Battle<'a>) -> Scratch<'a> { Scratch { try_: b.clone(), best: b.clone() } }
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
struct Before { foe_max: f64, foe_atk: f64, ally_max: f64, dots: [f64; 64], bad: [i32; 64], stopped: [bool; 64], ours: f64 }
fn before(b: &Battle, side: u8) -> Before {
    let (mut foe_max, mut foe_atk, mut ally_max) = (0.0f64, 0.0f64, 0.0f64);
    for u in &b.units {
        if u.alive { if u.side == side { ally_max += u.max_hp; } else { foe_max += u.max_hp; foe_atk += u.atk; } }
    }
    let mut p = Before { foe_max: foe_max.max(1.0), foe_atk: foe_atk.max(1.0), ally_max: ally_max.max(1.0), dots: [0.0; 64], bad: [0; 64], stopped: [false; 64], ours: ours(b, side) };
    dot_totals(b, &mut p.dots);
    for (i, u) in b.units.iter().enumerate() { p.bad[i] = bad(u); p.stopped[i] = stopped(u); }
    p
}

/// SmartAuto.measure + SmartAuto.score.
fn score(before: &Battle, p: &Before, after: &Battle, side: u8, cooldown: i32, w: &Weights, dots_after: &mut [f64; 64]) -> f64 {
    let (foe_max, foe_atk, ally_max) = (p.foe_max, p.foe_atk, p.ally_max);
    let (mut damage, mut kill, mut heal, mut shield, mut loss, mut dots, mut debuff, mut buff, mut control, mut cds) =
        (0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64, 0.0f64);
    dot_totals(after, dots_after);
    for (i, u) in before.units.iter().enumerate() {
        let Some(v) = after.units.get(i) else { continue };
        if !u.alive { continue; }
        if u.side == side {
            let gained = v.hp - u.hp;
            if gained > 0.0 { heal += gained / ally_max; } else { loss += -gained / ally_max; }
            let added = (v.shield - u.shield).max(0.0);
            shield += added * (1.25 - u.hp / u.max_hp) / ally_max;
            buff += (if v.rally > u.rally { 1.0 } else { 0.0 }) + (if v.regen.is_some() && u.regen.is_none() { 1.0 } else { 0.0 });
            for (k, &left) in u.cds().iter().enumerate() {
                let now = v.cds().get(k).copied().unwrap_or(left);
                cds += (left - now).max(0) as f64;
            }
        } else {
            damage += (u.hp - v.hp) / foe_max;
            if !v.alive { kill += u.atk / foe_atk; }
            dots += (dots_after[i] - p.dots[i]).max(0.0) / foe_max;
            debuff += (bad(v) - p.bad[i]).max(0) as f64;
            if v.alive && stopped(v) && !p.stopped[i] { control += u.atk / foe_atk; }
        }
    }
    let tempo = (ours(after, side) - p.ours).max(0.0);
    let combo = after.combos as f64;
    let mut s = 0.0;
    for &(key, wk) in &w.order {
        let value = match key {
            W::Damage => damage, W::Kill => kill, W::Heal => heal, W::Shield => shield, W::AllyLoss => loss, W::Dots => dots,
            W::Debuff => debuff, W::Buff => buff, W::Control => control, W::Tempo => tempo, W::Cooldowns => cds, W::Combo => combo,
        };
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
    let p = before(b, side);
    let mut dots_after = [0.0; 64];
    for &option in &options {
        sc.try_.clone_from(b);
        sc.try_.smart_auto = false;
        sc.try_.combos = 0;
        sc.try_.resolve_pick(ui, option);
        let cooldown = if option > 0 { b.units[ui as usize].def.abilities[option - 1].cooldown } else { 0 };
        let s = score(b, &p, &sc.try_, side, cooldown, w, &mut dots_after);
        if s > best_score + 1e-9 {
            best = option;
            best_score = s;
            found = true;
            std::mem::swap(&mut sc.try_, &mut sc.best);
        }
    }
    if found {
        let (smart, weights) = (b.smart_auto, b.weights);
        std::mem::swap(b, &mut sc.best);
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
