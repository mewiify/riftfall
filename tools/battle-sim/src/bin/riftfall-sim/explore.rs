//! "Explorer" (experimental, sim only): runs battles nonstop, tweaking every hero's stats, passive and
//! ability numbers, and remembers every set of changes that makes a hero the strongest. When you stop it,
//! the results are grouped by hero: "to make Riftwalker the best, these changes work", with every
//! different way that was found, cheapest first.
//!
//! Every number is an exact measurement (the same fights as the Hero balance tab). Fights a change can't
//! affect (teams and enemies without any changed hero) are reused instead of played again, which is what
//! makes each tweak quick to test.
use crate::live::TeamMaker;
use crate::{fields_for, Change};
use battle_sim::data::Data;
use battle_sim::engine::Layout;
use battle_sim::power::{self, Evaluator};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Instant;

const RAW: [f64; 6] = [0.0, 1.0, 0.0, 1.0, 0.0, 1.0];
/// How far ahead of the next hero a hero must be to count as "the best" (log scale, about 0.3%).
const AHEAD: f64 = 0.003;
const MAX_CHANGES: usize = 6;
const KEEP_PER_HERO: usize = 40;

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Kind { Stat, Number, Whole }

/// One number that can be tweaked.
#[derive(Clone, Debug)]
pub struct Knob { pub hero: usize, pub key: String, pub label: String, pub base: f64, pub kind: Kind }

/// A set of changes that made `hero` the best.
#[derive(Clone)]
pub struct Way {
    pub changes: Vec<(usize, f64)>, // knob index, new value
    pub cost: f64,                  // how big the changes are, all together
    pub value: f64,                 // the hero's strength with these changes (log scale, vs the average team)
    pub lead: f64,                  // how far ahead of the next hero
    pub runner_up: usize,
    pub moved: Vec<(usize, f64)>,   // heroes that moved most (index, change in strength)
}

pub struct State {
    pub names: Vec<String>,
    pub rarity: Vec<String>,
    pub knobs: Vec<Knob>,
    pub base: Vec<f64>,
    pub ways: Vec<Vec<Way>>,
    pub tried: u64,
    pub fights: u64,
    pub fights_if_full: u64,
    pub started: Instant,
    pub running: bool,
    pub phase: String,
    pub target: usize,
    /// best lead seen per hero (even when not yet the best), for the progress view
    pub best_lead: Vec<f64>,
    /// tries measured exactly (all of them without scouting)
    pub checked: u64,
    pub scouting: bool,
}

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 { self.0 ^= self.0 << 13; self.0 ^= self.0 >> 7; self.0 ^= self.0 << 17; self.0 }
    fn f(&mut self) -> f64 { (self.next() >> 11) as f64 / (1u64 << 53) as f64 }
    fn below(&mut self, n: usize) -> usize { (self.next() % n.max(1) as u64) as usize }
    fn range(&mut self, a: f64, b: f64) -> f64 { a + (b - a) * self.f() }
}

/// Every tweakable number of every hero.
pub fn knobs(d: &Data, names: &[String]) -> Vec<Knob> {
    let mut out = Vec::new();
    for (h, n) in names.iter().enumerate() {
        let c = Change { scope: "HeroData".into(), target: n.clone(), field: String::new(), value: 0.0 };
        for (field, label, v) in fields_for(d, &c) {
            let kind = if field == "hp" || field == "atk" || field == "spd" { Kind::Stat }
                else if field.ends_with("cooldown") || field.ends_with("turns") { Kind::Whole } else { Kind::Number };
            if kind == Kind::Number && v == 0.0 { continue; }
            if field == "spd" { continue; } // speed only sets turn order (approved rule); left alone
            out.push(Knob { hero: h, key: format!("HeroData.{n}.{field}"), label, base: v, kind });
        }
    }
    out
}

fn cost_of(k: &Knob, v: f64) -> f64 {
    match k.kind {
        Kind::Whole => 0.15 * (v - k.base).abs(),
        _ => (v / k.base).ln().abs(),
    }
}

/// A new value for a knob: `dir` +1 = stronger, -1 = weaker, 0 = either way.
fn tweak(rng: &mut Rng, k: &Knob, cur: f64, dir: i32) -> f64 {
    let dir = if dir == 0 { if rng.f() < 0.5 { 1 } else { -1 } } else { dir };
    match k.kind {
        Kind::Whole => {
            // cooldowns: lower is stronger; turns: more is (usually) stronger
            let stronger = if k.key.ends_with("cooldown") { -1.0 } else { 1.0 };
            let lo = 1.0f64.max(k.base - 3.0);
            (cur + stronger * dir as f64).clamp(lo, k.base + 3.0)
        }
        _ => {
            let f = rng.range(1.04, 1.25);
            let v = if dir > 0 { cur * f } else { cur / f };
            let v = v.clamp(k.base * 0.5, k.base * 2.0);
            if k.kind == Kind::Stat || k.base.abs() >= 10.0 { v.round() } else { (v * 1000.0).round() / 1000.0 }
        }
    }
}

pub fn start(d: Arc<Data>, evo: Option<String>, teams: usize, scout: bool, threads: usize, stop: Arc<AtomicBool>, ctx: eframe::egui::Context) -> Arc<Mutex<State>> {
    let mut names: Vec<String> = d.heroes.keys().cloned().collect();
    names.sort();
    let rarity: Vec<String> = names.iter().map(|x| d.rarities[d.defs[d.hero(x)].rarity as usize].clone()).collect();
    let ks = knobs(&d, &names);
    let h = names.len();
    let state = Arc::new(Mutex::new(State {
        names: names.clone(), rarity, knobs: ks.clone(), base: vec![0.0; h], ways: vec![Vec::new(); h], tried: 0, fights: 0, fights_if_full: 0,
        started: Instant::now(), running: true, phase: "Measuring the heroes as they are".into(), target: 0, best_lead: vec![f64::NEG_INFINITY; h], checked: 0, scouting: scout,
    }));
    let st = state.clone();
    std::thread::spawn(move || {
        let mut maker = TeamMaker::new(&d, &names, 0xe7_9107e);
        let list: Vec<Layout> = (0..teams).map(|_| {
            let m = maker.team();
            Layout { rows: [vec![names[m[0] as usize].clone(), names[m[1] as usize].clone()], Vec::new(), m[2..].iter().map(|&i| names[i as usize].clone()).collect()] }
        }).collect();
        let full = (teams * d.team_power.foes.len() * d.team_power.steps as usize) as u64;
        let mut ev = Evaluator::new((*d).clone(), list.clone(), threads);
        // Fast scouting: tries are first scored on the first half of each kind of enemy with 5 halving
        // steps instead of 7 (not exact), and anything that looks like a win is measured exactly before
        // it is kept.
        let mut sev = if scout {
            let mut sd = (*d).clone();
            let mut keep = Vec::new();
            for g in ["camp", "pvp", "boss"] {
                let all: Vec<_> = sd.team_power.foes.iter().filter(|f| f.group == g).cloned().collect();
                keep.extend(all.iter().take(all.len().div_ceil(2)).cloned());
            }
            sd.team_power.foes = keep;
            sd.team_power.steps = sd.team_power.steps.min(5);
            Some(Evaluator::new(sd, list, threads))
        } else { None };
        let eval = |set: &[(usize, f64)], ev: &mut Evaluator| -> Vec<f64> {
            let changes: Vec<(String, f64)> = set.iter().map(|&(k, v)| (ks[k].key.clone(), v)).collect();
            let s = ev.strengths(&changes, evo.clone(), None);
            let dd = ev.data_with(&changes);
            power::report(&dd, &ev.list, &s, &RAW).heroes.iter().map(|x| x.value).collect()
        };
        let base = eval(&[], &mut ev);
        let sbase = match sev.as_mut() { Some(s) => eval(&[], s), None => base.clone() };
        {
            let mut g = st.lock().unwrap();
            g.base = base.clone();
            g.fights = ev.played + sev.as_ref().map_or(0, |s| s.played);
            g.fights_if_full = full;
            g.phase = "Exploring".into();
        }
        ctx.request_repaint();
        let mut rng = Rng(0x9e37_79b9_7f4a_7c15 ^ std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(1, |t| t.as_nanos() as u64));
        let by_hero: Vec<Vec<usize>> = (0..h).map(|x| (0..ks.len()).filter(|&k| ks[k].hero == x).collect()).collect();
        // current route per target hero
        let mut cur: Vec<(Vec<(usize, f64)>, f64, Vec<f64>)> = (0..h).map(|_| (Vec::new(), f64::NEG_INFINITY, sbase.clone())).collect();
        let lead_of = |vals: &[f64], t: usize| -> (f64, usize) {
            let mut second = (f64::NEG_INFINITY, 0);
            for (i, &v) in vals.iter().enumerate() { if i != t && v > second.0 { second = (v, i); } }
            (vals[t] - second.0, second.1)
        };
        for t in 0..h { cur[t].1 = lead_of(&sbase, t).0; }
        let mut steps_at_best = vec![0usize; h];
        let mut target = 0usize;
        'outer: loop {
            // a few tries on one hero, then the next (fights of other heroes stay reusable meanwhile)
            for _ in 0..6 {
                if stop.load(Ordering::Relaxed) { break 'outer; }
                let (set, lead, vals) = cur[target].clone();
                let mut next = set.clone();
                let r = rng.f();
                let top = (0..h).filter(|&i| i != target).max_by(|&a, &b| vals[a].partial_cmp(&vals[b]).unwrap()).unwrap();
                let pick = |next: &mut Vec<(usize, f64)>, k: usize, dir: i32, rng: &mut Rng| {
                    let at = next.iter().position(|c| c.0 == k);
                    let curv = at.map_or(ks[k].base, |i| next[i].1);
                    let v = tweak(rng, &ks[k], curv, dir);
                    match at {
                        Some(i) => { if (v - ks[k].base).abs() < 1e-12 { next.remove(i); } else { next[i].1 = v; } }
                        None => { if (v - ks[k].base).abs() > 1e-12 { next.push((k, v)); } }
                    }
                };
                if lead > AHEAD && !next.is_empty() && r < 0.35 {
                    // already the best: try a smaller version (drop or soften one change)
                    let i = rng.below(next.len());
                    if rng.f() < 0.5 { next.remove(i); } else {
                        let (k, v) = next[i];
                        let soft = ks[k].base + (v - ks[k].base) * 0.5;
                        let soft = if ks[k].kind == Kind::Whole { soft.round() } else if ks[k].kind == Kind::Stat || ks[k].base.abs() >= 10.0 { soft.round() } else { (soft * 1000.0).round() / 1000.0 };
                        if (soft - ks[k].base).abs() < 1e-12 { next.remove(i); } else { next[i].1 = soft; }
                    }
                } else if r < 0.6 && !by_hero[target].is_empty() {
                    let k = by_hero[target][rng.below(by_hero[target].len())];
                    pick(&mut next, k, 1, &mut rng); // make the target stronger
                } else if r < 0.85 && !by_hero[top].is_empty() {
                    let k = by_hero[top][rng.below(by_hero[top].len())];
                    pick(&mut next, k, -1, &mut rng); // or the hero in front of it weaker
                } else if !by_hero[target].is_empty() {
                    let k = by_hero[target][rng.below(by_hero[target].len())];
                    pick(&mut next, k, 0, &mut rng); // or any direction (abilities can trade off)
                }
                if next.len() > MAX_CHANGES || next == set { continue; }
                let nv = match sev.as_mut() { Some(s) => eval(&next, s), None => eval(&next, &mut ev) };
                let (nl, runner) = lead_of(&nv, target);
                // scouting: re-check anything that looks like a win (a little early, to catch near misses)
                let exact = if sev.is_some() && nl > AHEAD { let v = eval(&next, &mut ev); let (l, r) = lead_of(&v, target); Some((v, l, r)) }
                    else if sev.is_none() { Some((nv.clone(), nl, runner)) } else { None };
                {
                    let mut g = st.lock().unwrap();
                    g.tried += 1;
                    g.fights = ev.played + sev.as_ref().map_or(0, |s| s.played);
                    g.target = target;
                    if let Some((v, l, r)) = &exact {
                        g.checked += 1;
                        if *l > g.best_lead[target] { g.best_lead[target] = *l; }
                        if *l > AHEAD { record(&mut g, &ks, target, &next, v, *l, *r); }
                    }
                }
                ctx.request_repaint();
                // keep it if it helps (when already the best: if it is still the best and smaller)
                let smaller = |a: &[(usize, f64)]| a.iter().map(|&(k, v)| cost_of(&ks[k], v)).sum::<f64>();
                let accept = if lead > AHEAD { nl > AHEAD && smaller(&next) < smaller(&set) } else { nl > lead || rng.f() < 0.05 };
                if accept { cur[target] = (next, nl, nv); }
                if cur[target].1 > AHEAD { steps_at_best[target] += 1; }
                // after a while at the top, start over from nothing to find a different way
                if steps_at_best[target] > 25 { steps_at_best[target] = 0; cur[target] = (Vec::new(), lead_of(&sbase, target).0, sbase.clone()); }
            }
            target = (target + 1) % h;
        }
        let mut g = st.lock().unwrap();
        g.running = false;
        g.phase = "Stopped".into();
        ctx.request_repaint();
    });
    state
}

fn record(g: &mut State, ks: &[Knob], t: usize, set: &[(usize, f64)], vals: &[f64], lead: f64, runner: usize) {
    let mut changes = set.to_vec();
    changes.sort_by(|a, b| a.0.cmp(&b.0).then(a.1.partial_cmp(&b.1).unwrap()));
    let list = &mut g.ways[t];
    if list.iter().any(|w| w.changes == changes) { return; }
    let cost = changes.iter().map(|&(k, v)| cost_of(&ks[k], v)).sum::<f64>();
    let mut moved: Vec<(usize, f64)> = vals.iter().enumerate().filter(|(i, _)| *i != t).map(|(i, v)| (i, v - g.base[i])).collect();
    moved.sort_by(|a, b| b.1.abs().partial_cmp(&a.1.abs()).unwrap());
    moved.truncate(3);
    // a way that only adds changes to a cheaper way already found says nothing new
    let covers = |a: &Way| a.changes.iter().all(|c| changes.contains(c));
    if list.iter().any(|w| w.cost <= cost && covers(w)) { return; }
    list.push(Way { changes, cost, value: vals[t], lead, runner_up: runner, moved });
    list.sort_by(|a, b| a.cost.partial_cmp(&b.cost).unwrap());
    list.truncate(KEEP_PER_HERO);
}

/// The whole result as text (for the "Save" button).
pub fn report_text(g: &State) -> String {
    let p = |v: f64| (v.exp() - 1.0) * 100.0;
    let mut s = format!("Riftfall Battle Sim: Explorer results\n{} sets of changes tried, {} fights played. Suggestions only; nothing here is approved.\n\n", g.tried, g.fights);
    let mut order: Vec<usize> = (0..g.names.len()).collect();
    order.sort_by(|&a, &b| g.ways[b].len().cmp(&g.ways[a].len()).then(g.names[a].cmp(&g.names[b])));
    for t in order {
        s += &format!("== To make {} ({}) the best: {} way(s) found (now {:+.1}%)\n", g.names[t], g.rarity[t], g.ways[t].len(), p(g.base[t]));
        for (i, w) in g.ways[t].iter().enumerate() {
            s += &format!("  {}. {:+.1}%, {:.1}% ahead of {}\n", i + 1, p(w.value), p(w.lead), g.names[w.runner_up]);
            for &(k, v) in &w.changes {
                let kn = &g.knobs[k];
                s += &format!("     - {} {}: {} -> {}\n", g.names[kn.hero], kn.label, num(kn.base), num(v));
            }
        }
        s += "\n";
    }
    s
}

pub fn num(v: f64) -> String { if v.fract() == 0.0 { format!("{v:.0}") } else { let t = format!("{v:.3}"); t.trim_end_matches('0').trim_end_matches('.').to_string() } }
