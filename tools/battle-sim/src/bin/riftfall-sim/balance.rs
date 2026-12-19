//! "Auto balance" (experimental, sim only): nudges each hero's attack and health, a round at a time, until
//! the heroes line up by rarity (Mythic strongest, then Legendary, Epic, Rare, Common), with small gaps so
//! Commons and Rares stay useful. Nothing here touches the game: the result is a list of suggested numbers.
//!
//! Team units (heroes that are weak alone but strong in the right team, like Timekeeper) are judged by how
//! strong their best teams are instead of their average, so they are allowed to look weak on their own.
use crate::live::TeamMaker;
use battle_sim::data::Data;
use battle_sim::engine::Layout;
use battle_sim::power::{self, Evaluator};
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};

pub const RARITIES: [&str; 5] = ["Common", "Rare", "Epic", "Legendary", "Mythic"];
const RAW: [f64; 6] = [0.0, 1.0, 0.0, 1.0, 0.0, 1.0];

#[derive(Clone)]
pub struct Settings {
    /// Target strength by rarity, in % compared with the other rarities (only the gaps matter).
    pub ladder: [f64; 5],
    /// How close every hero must get, in %.
    pub tolerance: f64,
    pub teams: usize,
    pub max_rounds: usize,
    /// Largest change to a hero's attack and health, in % (bigger gaps need a kit change, not stats).
    pub max_change: f64,
    /// Keep going until Stop: fresh random teams every round, small steps forever.
    pub forever: bool,
    /// Heroes kept exactly as they are (Earl: Timekeeper is right as she is).
    pub locked: Vec<String>,
    /// Team units: judged by their best teams. None = find them automatically in the first round.
    pub team_units: Option<Vec<bool>>,
}
impl Default for Settings {
    fn default() -> Settings { Settings { ladder: [-3.0, -1.5, 0.0, 1.5, 3.0], tolerance: 0.5, teams: 4000, max_rounds: 14, max_change: 30.0, forever: true, locked: vec!["Timekeeper".into()], team_units: None } }
}

#[derive(Clone)]
pub struct Hero {
    pub name: String,
    pub rarity: usize,
    pub atk: f64,
    pub hp: f64,
    pub mult: f64,
    pub team_unit: bool,
    /// average strength (log scale, vs the average team), strength in its best 3% of teams, share of the
    /// best 2% of teams, and the targets for the first two
    pub alone: f64,
    pub best: f64,
    pub share: f64,
    pub target_alone: f64,
    pub target_best: f64,
    pub start_alone: f64,
    pub start_best: f64,
    pub start_share: f64,
    /// At the largest change allowed and still off target: needs a kit change, not stats.
    pub capped: bool,
    /// Distance from target averaged over recent rounds (forever mode; each round has new teams).
    pub avg_err: f64,
    /// Kept as it is: never changed, and not counted when checking if everyone is on target.
    pub locked: bool,
}
impl Hero {
    pub fn error(&self) -> f64 { if self.team_unit { self.best - self.target_best } else { self.alone - self.target_alone } }
    pub fn new_atk(&self) -> f64 { (self.atk * self.mult).round() }
    pub fn new_hp(&self) -> f64 { (self.hp * self.mult).round() }
}

pub struct State {
    pub heroes: Vec<Hero>,
    /// per round: every hero's error (log scale), and the biggest one
    pub rounds: Vec<(Vec<f64>, f64)>,
    pub phase: String,
    pub done: bool,
    pub settled: bool,
    pub fights: Arc<AtomicUsize>,
    pub per_round: usize,
    /// Round number of the first entry in `rounds` (forever mode keeps the last 400).
    pub first_round: usize,
}
impl State {
    /// The suggested numbers as Try-changes keys (only heroes that changed).
    pub fn changes(&self) -> Vec<(String, f64)> {
        let mut out = Vec::new();
        for h in &self.heroes {
            if h.new_atk() != h.atk { out.push((format!("HeroData.{}.atk", h.name), h.new_atk())); }
            if h.new_hp() != h.hp { out.push((format!("HeroData.{}.hp", h.name), h.new_hp())); }
        }
        out
    }
}

pub fn rarity_index(r: &str) -> usize { RARITIES.iter().position(|x| *x == r).unwrap_or(2) }

/// Measures every hero with the given changes: (alone, best, share) per hero, names sorted.
fn measure(ev: &mut Evaluator, changes: &[(String, f64)], evo: Option<String>, done: &AtomicUsize) -> Vec<(f64, f64, f64)> {
    let st = ev.strengths(changes, evo, Some(done));
    let d = ev.data_with(changes);
    let r = power::report(&d, &ev.list, &st, &RAW);
    r.heroes.iter().map(|h| (h.value, h.top - r.mu, h.share)).collect()
}

/// Targets for this round: the rarity ladder, shifted so the heroes' (team-weighted) average stays where it is.
fn targets(heroes: &mut [Hero], ladder: &[f64; 5]) {
    let step: Vec<f64> = ladder.iter().map(|p| (1.0 + p / 100.0).ln()).collect();
    let n = heroes.len() as f64;
    let lad_mean = heroes.iter().map(|h| step[h.rarity]).sum::<f64>() / n;
    let alone_mean = heroes.iter().map(|h| h.alone).sum::<f64>() / n;
    let best_mean = heroes.iter().map(|h| h.best).sum::<f64>() / n;
    for h in heroes.iter_mut() {
        h.target_alone = alone_mean + step[h.rarity] - lad_mean;
        h.target_best = best_mean + step[h.rarity] - lad_mean;
    }
}

pub fn start(d: Arc<Data>, evo: Option<String>, settings: Settings, threads: usize, stop: Arc<AtomicBool>, ctx: eframe::egui::Context) -> Arc<Mutex<State>> {
    let fights = Arc::new(AtomicUsize::new(0));
    let per_round = settings.teams * d.team_power.foes.len() * d.team_power.steps as usize;
    let state = Arc::new(Mutex::new(State { heroes: Vec::new(), rounds: Vec::new(), phase: "Picking teams".into(), done: false, settled: false, fights: fights.clone(), per_round, first_round: 0 }));
    let st = state.clone();
    std::thread::spawn(move || {
        let mut names: Vec<String> = d.heroes.keys().cloned().collect();
        names.sort();
        let mut maker = TeamMaker::new(&d, &names, 0x5eed_ba1a);
        let list: Vec<Layout> = (0..settings.teams).map(|_| {
            let m = maker.team();
            Layout { rows: [vec![names[m[0] as usize].clone(), names[m[1] as usize].clone()], Vec::new(), m[2..].iter().map(|&i| names[i as usize].clone()).collect()] }
        }).collect();
        let mut ev = Evaluator::new((*d).clone(), list, threads);
        let mut team_seed = 0x5eed_ba1au64;
        let counter = AtomicUsize::new(0);
        let mut heroes: Vec<Hero> = names.iter().map(|n| {
            let def = &d.defs[d.hero(n)];
            Hero { name: n.clone(), rarity: rarity_index(&d.rarities[def.rarity as usize]), atk: def.atk, hp: def.hp, mult: 1.0, team_unit: false,
                alone: 0.0, best: 0.0, share: 0.0, target_alone: 0.0, target_best: 0.0, start_alone: 0.0, start_best: 0.0, start_share: 0.0, capped: false, avg_err: 0.0, locked: false }
        }).collect();
        for h in heroes.iter_mut() { h.locked = settings.locked.contains(&h.name); }
        let tol = (1.0 + settings.tolerance / 100.0).ln();
        let mut slope = vec![0.45f64; heroes.len()];
        let mut prev: Vec<Option<(f64, f64)>> = vec![None; heroes.len()]; // (ln mult, measured value) last round
        let lim = (1.0 + settings.max_change / 100.0).ln();
        let mut best_round: Option<(f64, Vec<Hero>)> = None;
        let mut since_best = 0;
        let mut round = 0usize;
        loop {
            if stop.load(Ordering::Relaxed) { break; }
            if settings.forever && round > 0 {
                // a fresh set of random teams every round, so the numbers fit the game, not one set of teams
                team_seed = team_seed.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
                let mut maker = TeamMaker::new(&d, &names, team_seed);
                let list: Vec<Layout> = (0..settings.teams).map(|_| {
                    let m = maker.team();
                    Layout { rows: [vec![names[m[0] as usize].clone(), names[m[1] as usize].clone()], Vec::new(), m[2..].iter().map(|&i| names[i as usize].clone()).collect()] }
                }).collect();
                ev = Evaluator::new((*d).clone(), list, threads);
            }
            st.lock().unwrap().phase = if round == 0 { "Measuring the heroes as they are".into() }
                else if settings.forever { format!("Round {round} (runs until you press Stop): fresh teams, trying new numbers") }
                else { format!("Round {round}: trying new numbers") };
            ctx.request_repaint();
            let changes: Vec<(String, f64)> = heroes.iter().flat_map(|h| {
                let mut v = Vec::new();
                if h.new_atk() != h.atk { v.push((format!("HeroData.{}.atk", h.name), h.new_atk())); }
                if h.new_hp() != h.hp { v.push((format!("HeroData.{}.hp", h.name), h.new_hp())); }
                v
            }).collect();
            let before = counter.load(Ordering::Relaxed);
            let m = std::thread::scope(|s| {
                let (ev, changes, evo, counter) = (&mut ev, &changes, evo.clone(), &counter);
                let h = s.spawn(move || measure(ev, changes, evo, counter));
                while !h.is_finished() {
                    let done = counter.load(Ordering::Relaxed) - before;
                    fights.store(done * (per_round / settings.teams.max(1)), Ordering::Relaxed);
                    std::thread::sleep(std::time::Duration::from_millis(100));
                }
                h.join().unwrap()
            });
            for (h, (a, b, s)) in heroes.iter_mut().zip(&m) { h.alone = *a; h.best = *b; h.share = *s; }
            targets(&mut heroes, &settings.ladder);
            if round == 0 {
                for h in heroes.iter_mut() { h.start_alone = h.alone; h.start_best = h.best; h.start_share = h.share; }
                // Team units: picked by hand, or weak alone but on target (or better) in their best teams.
                match &settings.team_units {
                    Some(t) => for (h, &u) in heroes.iter_mut().zip(t) { h.team_unit = u; },
                    None => for h in heroes.iter_mut() { h.team_unit = h.alone < h.target_alone - tol && h.best >= h.target_best - tol; },
                }
            }
            for h in heroes.iter_mut() {
                h.avg_err = if round == 0 || !settings.forever { h.error() } else { 0.7 * h.avg_err + 0.3 * h.error() };
                h.capped = !h.locked && h.mult.ln().abs() >= lim - 1e-9 && h.avg_err.abs() >= tol;
            }
            let errs: Vec<f64> = heroes.iter().map(|h| h.error()).collect();
            // heroes stuck at the largest change don't count (stats can't fix them)
            let worst = heroes.iter().zip(&errs).filter(|(h, _)| !h.capped && !h.locked).fold(0.0f64, |a, (_, e)| a.max(e.abs()));
            let improved = best_round.as_ref().is_none_or(|(w, _)| worst < *w - 1e-9);
            if improved { best_round = Some((worst, heroes.clone())); since_best = 0; } else { since_best += 1; }
            {
                let mut g = st.lock().unwrap();
                // the table shows the best round so far (forever mode: the latest numbers, judged on the average)
                g.heroes = if settings.forever { heroes.clone() } else { best_round.as_ref().unwrap().1.clone() };
                let shown = if settings.forever { heroes.iter().map(|h| h.avg_err).collect() } else { errs.clone() };
                g.rounds.push((shown, worst));
                if g.rounds.len() > 400 { g.rounds.remove(0); g.first_round += 1; }
            }
            ctx.request_repaint();
            round += 1;
            if !settings.forever {
                if worst < tol { st.lock().unwrap().settled = true; break; }
                // it stops early when 4 rounds in a row did no better (results bounce around the target by a
                // little, because every change reshuffles which teams are best)
                if round > settings.max_rounds || since_best >= 4 { break; }
            }
            // next numbers: Newton-style step per hero, using how much its last change moved it
            for (i, h) in heroes.iter_mut().enumerate() {
                if h.locked { continue; }
                let x = h.mult.ln();
                let y = if h.team_unit { h.best } else { h.alone };
                // (with fresh teams every round the measured slope is mostly noise after the first few rounds)
                if let Some((px, py)) = prev[i] { if (x - px).abs() > 1e-6 && (!settings.forever || round <= 4) { slope[i] = ((y - py) / (x - px)).clamp(0.08, 1.5); } }
                prev[i] = Some((x, y));
                if errs[i].abs() < tol && (!settings.forever || h.avg_err.abs() < tol) { continue; }
                let r = round as f64 - 1.0;
                // smaller steps later on; forever mode never stops tweaking, but its steps shrink to a floor
                let damp = if settings.forever { (0.85 / (1.0 + 0.15 * r)).max(0.25) } else { 0.85 / (1.0 + 0.15 * r) };
                let stepx = (-errs[i] / slope[i] * damp).clamp(-0.15, 0.15);
                h.mult = (x + stepx).clamp(-lim, lim).exp();
            }
            // Keep the overall level where it is (campaign enemies don't change): the average change is 0.
            let free = heroes.iter().filter(|h| !h.locked).count().max(1) as f64;
            let shift = heroes.iter().filter(|h| !h.locked).map(|h| h.mult.ln()).sum::<f64>() / free;
            for h in heroes.iter_mut().filter(|h| !h.locked) { h.mult = (h.mult.ln() - shift).clamp(-lim, lim).exp(); }
        }
        let mut g = st.lock().unwrap();
        let capped = g.heroes.iter().filter(|h| h.capped).count();
        let kit = if capped > 0 { format!(" ({capped} need a kit change, see red)") } else { String::new() };
        g.phase = if g.settled { format!("Done: every hero is on target{kit}") } else if stop.load(Ordering::Relaxed) { if settings.forever { format!("Stopped after {round} rounds: showing the latest numbers{kit}") } else { format!("Stopped: showing the best round so far{kit}") } }
            else { format!("Done: showing the best of {} rounds{kit}", g.rounds.len()) };
        g.done = true;
        ctx.request_repaint();
    });
    state
}

#[cfg(test)]
mod tests {
    use super::*;
    fn hero(r: usize, alone: f64, best: f64) -> Hero {
        Hero { name: String::new(), rarity: r, atk: 100.0, hp: 1000.0, mult: 1.0, team_unit: false, alone, best, share: 0.0,
            target_alone: 0.0, target_best: 0.0, start_alone: 0.0, start_best: 0.0, start_share: 0.0, capped: false, avg_err: 0.0, locked: false }
    }
    /// The ladder puts Mythics above Legendaries above ... above Commons, centred on the heroes' average.
    #[test]
    fn ladder_orders_rarities() {
        let mut hs: Vec<Hero> = (0..5).map(|r| hero(r, 0.0, 0.2)).collect();
        targets(&mut hs, &Settings::default().ladder);
        for w in hs.windows(2) { assert!(w[1].target_alone > w[0].target_alone && w[1].target_best > w[0].target_best); }
        let mean: f64 = hs.iter().map(|h| h.target_alone).sum::<f64>() / 5.0;
        assert!(mean.abs() < 1e-12);
    }
    /// A team unit that is weak alone but strong in its best teams counts as on target.
    #[test]
    fn team_unit_judged_by_best_teams() {
        let mut hs = vec![hero(4, -0.03, 0.25), hero(4, 0.03, 0.20), hero(0, 0.0, 0.2), hero(0, 0.0, 0.2)];
        targets(&mut hs, &Settings::default().ladder);
        hs[0].best = hs[0].target_best; // on target in its best teams
        assert!(hs[0].error().abs() > 0.03); // looks weak alone...
        hs[0].team_unit = true;
        assert!(hs[0].error().abs() < 1e-12); // ...but is fine as a team unit
    }
}
