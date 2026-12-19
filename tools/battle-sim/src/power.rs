//! TeamPower (tests/lune/TeamPower.luau) and the fast.c command loop: how strong each team of 5 is,
//! measured with the real rules. A team's strength per group is how far the other side can be scaled up
//! before the team stops winning (binary search on a log scale, 7 steps), averaged over the group.
use crate::data::Data;
use crate::engine::{Battle, Layout, Options, Outcome, Pvp, E, P};
use crate::smart::{self, Scratch};
use std::collections::hash_map::DefaultHasher;
use std::hash::{Hash, Hasher};
use std::io::{BufRead, Write};
use std::sync::atomic::{AtomicUsize, Ordering};

/// Runs f(0..n) on `threads` threads; results in order.
pub fn parallel<T: Send, F: Fn(usize) -> T + Sync>(n: usize, threads: usize, f: F) -> Vec<T> {
    let next = AtomicUsize::new(0);
    let mut parts: Vec<Vec<(usize, T)>> = Vec::new();
    std::thread::scope(|s| {
        let hs: Vec<_> = (0..threads.max(1)).map(|_| s.spawn(|| {
            let mut out = Vec::new();
            loop {
                let from = next.fetch_add(16, Ordering::Relaxed);
                if from >= n { break; }
                for i in from..(from + 16).min(n) { out.push((i, f(i))); }
            }
            out
        })).collect();
        for h in hs { parts.push(h.join().unwrap()); }
    });
    let mut all: Vec<(usize, T)> = parts.into_iter().flatten().collect();
    all.sort_by_key(|x| x.0);
    all.into_iter().map(|x| x.1).collect()
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Group { Camp = 0, Pvp = 1, Boss = 2 }

pub struct Foe { pub group: Group, pub low: f64, pub high: f64, pub team: Layout, pub tie: u8 }

pub fn foes(d: &Data) -> Vec<Foe> {
    let mut nth = [0usize; 3];
    d.team_power.foes.iter().map(|f| {
        let group = match f.group.as_str() { "camp" => Group::Camp, "pvp" => Group::Pvp, "boss" => Group::Boss, g => panic!("group {g}") };
        nth[group as usize] += 1;
        // `if i % 2 == 0 then "P" else "E"`, i counted from 1 within the group
        let tie = if nth[group as usize] % 2 == 0 { P } else { E };
        Foe { group, low: f.low, high: f.high, team: Layout { rows: [f.front.clone(), Vec::new(), f.back.clone()] }, tie }
    }).collect()
}

/// Evolution for every hero in a measured team (and the PvP panel): None, "A" or "B".
pub struct Setup { pub level: f64, pub evo: Option<&'static str> }
impl Setup {
    pub fn new(d: &Data, evo: Option<String>) -> Setup {
        let evo = evo.map(|e| match e.as_str() { "A" => "A", "B" => "B", _ => panic!("evo must be A or B") });
        Setup { level: d.team_power.level, evo }
    }
}

/// The battle TeamPower's wins() plays: the team at LEVEL against one opponent scaled by `scale`.
pub fn foe_battle<'a>(d: &'a Data, s: &Setup, team: &Layout, foe: &Foe, scale: f64) -> Battle<'a> {
    let mut o = Options { tie_first: foe.tie, ..Default::default() };
    // heroMult lists every hero at LEVEL; enemyMult every hero at LEVEL * scale
    o.hero_mult_all = Some(s.level);
    o.hero_evo_all = s.evo;
    if foe.group == Group::Pvp {
        o.enemy_mult = Some(Vec::new());
        o.enemy_mult_all = Some(s.level * scale);
        o.pvp = Some(Pvp { round_limit: Some(30), sudden_death_round: Some(15.0), sudden_death_step: Some(0.25), limit_draw: false });
        o.enemy_evo_all = s.evo;
    } else {
        o.enemy_scale = Some(scale);
    }
    Battle::new(d, team, &foe.team, &o)
}

/// TeamPower's wins(): one fight on Auto. True if side P wins.
pub fn wins<'a>(d: &'a Data, s: &Setup, team: &Layout, foe: &Foe, scale: f64, sc: &mut Option<Scratch<'a>>) -> bool {
    let mut b = foe_battle(d, s, team, foe, scale);
    let sc = sc.get_or_insert_with(|| Scratch::new(&b));
    smart::run(&mut b, sc) == Outcome::Win
}

/// One team against one opponent: the binary search. The pairing is built once and rescaled for each step
/// (Battle::rescale_side gives exactly the battle a fresh build would).
pub fn measure<'a>(d: &'a Data, s: &Setup, team: &Layout, foe: &Foe, sc: &mut Option<Scratch<'a>>) -> f64 {
    let template = foe_battle(d, s, team, foe, 1.0);
    let sc = sc.get_or_insert_with(|| Scratch::new(&template));
    let mut b = template.clone();
    let (mut low, mut high) = (foe.low.ln(), foe.high.ln());
    for _ in 0..d.team_power.steps {
        let mid = (low + high) / 2.0;
        let scale = mid.exp();
        b.clone_from(&template);
        b.rescale_side(E, if foe.group == Group::Pvp { s.level * scale } else { scale });
        if smart::run(&mut b, sc) == Outcome::Win { low = mid; } else { high = mid; }
    }
    (low + high) / 2.0
}

pub fn strength<'a>(d: &'a Data, s: &Setup, team: &Layout, foes: &[Foe], sc: &mut Option<Scratch<'a>>) -> [f64; 3] {
    let mut sum = [0.0; 3];
    let mut n = [0usize; 3];
    for f in foes { sum[f.group as usize] += measure(d, s, team, f, sc); n[f.group as usize] += 1; }
    [sum[0] / n[0] as f64, sum[1] / n[1] as f64, sum[2] / n[2] as f64]
}

pub fn read_teams(path: &str) -> Vec<Layout> {
    std::fs::read_to_string(path).expect("teams file").lines().filter(|l| l.contains('|')).map(|l| {
        let (f, b) = l.trim().split_once('|').unwrap();
        let split = |s: &str| s.split(',').filter(|x| !x.is_empty()).map(String::from).collect::<Vec<_>>();
        Layout { rows: [split(f), Vec::new(), split(b)] }
    }).collect()
}

pub fn team_name(t: &Layout) -> String { format!("{}|{}", t.rows[0].join(","), t.rows[2].join(",")) }

pub fn teams_cmd(data: &str, teams: &str, out: &str, threads: usize, rest: &[String]) {
    let mut d = Data::load(data);
    let mut evo = None;
    for r in rest {
        if let Some(e) = r.strip_prefix("evo=") { evo = Some(e.to_string()); continue; }
        let v: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(r).expect("changes file")).expect("changes json");
        for (k, x) in v.as_object().expect("{ key: number }") { d.set(k, x.as_f64().expect("number")); }
    }
    let list = read_teams(teams);
    let foes = foes(&d);
    let s = Setup::new(&d, evo);
    let t = std::time::Instant::now();
    let d = &d;
    let res = parallel(list.len(), threads, |i| strength(d, &s, &list[i], &foes, &mut None));
    let mut o = std::io::BufWriter::new(std::fs::File::create(out).expect("out file"));
    for (t, r) in list.iter().zip(&res) { writeln!(o, "{} {:.4} {:.4} {:.4}", team_name(t), r[0], r[1], r[2]).unwrap(); }
    let fights = list.len() * foes.len() * d.team_power.steps as usize;
    let secs = t.elapsed().as_secs_f64();
    eprintln!("{} teams, {} fights in {:.2}s ({:.0} fights/s on {} threads)", list.len(), fights, secs, fights as f64 / secs, threads);
}

pub fn bench(data: &str, seconds: f64) {
    let d = Data::load(data);
    let foes = foes(&d);
    let s = Setup::new(&d, None);
    let teams = vec![
        Layout { rows: [vec!["Guard".into(), "Warden".into()], vec![], vec!["Tracker".into(), "Pyre".into(), "Stoker".into()]] },
        Layout { rows: [vec!["Duelist".into(), "FrostKnight".into()], vec![], vec!["Conductor".into(), "Riftwalker".into(), "Puppeteer".into()]] },
        Layout { rows: [vec!["Mason".into(), "Lancer".into()], vec![], vec!["Alchemist".into(), "Timekeeper".into(), "Baker".into()]] },
    ];
    let t = std::time::Instant::now();
    let mut n = 0u64;
    let mut sc = None;
    while t.elapsed().as_secs_f64() < seconds {
        for team in &teams { for f in &foes { let _ = wins(&d, &s, team, f, 1.0, &mut sc); n += 1; } }
    }
    let secs = t.elapsed().as_secs_f64();
    println!("{n} fights in {secs:.2}s: {:.0} fights per second on one thread", n as f64 / secs);
}

// ---- the fast.c command loop -------------------------------------------------------------------

fn def_key(d: &Data, i: usize) -> u64 {
    let x = &d.defs[i];
    let mut h = DefaultHasher::new();
    for v in [x.hp, x.atk, x.spd, x.value, x.team, x.turns, x.ambush_value] { v.to_bits().hash(&mut h); }
    for a in &x.abilities { a.cooldown.hash(&mut h); a.value.to_bits().hash(&mut h); }
    h.finish()
}
fn consts_key(d: &Data) -> u64 {
    let mut h = DefaultHasher::new();
    for m in [&d.effects, &d.tuning, &d.evo_tuning, &d.raw_weights] {
        let mut k: Vec<_> = m.iter().collect();
        k.sort_by(|a, b| a.0.cmp(b.0));
        for (name, v) in k { name.hash(&mut h); v.to_bits().hash(&mut h); }
    }
    h.finish()
}
fn layout_key(d: &Data, t: &Layout, h: &mut DefaultHasher) {
    for row in &t.rows {
        for id in row {
            id.hash(h);
            if let Some(&i) = d.heroes.get(id) {
                def_key(d, i).hash(h);
                let name = &d.defs[i].name;
                for (p, &e) in &d.evolved { if p.starts_with(name.as_str()) && p.as_bytes().get(name.len()) == Some(&b'.') { def_key(d, e).hash(h); } }
            }
            if let Some(&i) = d.enemies.get(id) { def_key(d, i).hash(h); }
        }
        0xFFu8.hash(h);
    }
}

/// Measures a fixed list of teams again and again with changed numbers, reusing every result it has seen:
/// asking again with one hero changed only replays the fights that hero is in (`serve` and the desktop app).
pub struct Evaluator {
    pub base: Data,
    pub list: Vec<Layout>,
    pub threads: usize,
    nf: usize,
    cache: Vec<[(u64, f64); 2]>,
    /// Fights actually played (results taken from the cache don't count).
    pub played: u64,
}
impl Evaluator {
    pub fn new(base: Data, list: Vec<Layout>, threads: usize) -> Evaluator {
        let nf = foes(&base).len();
        Evaluator { cache: vec![[(0, 0.0); 2]; list.len() * nf], base, list, threads: threads.max(1), nf, played: 0 }
    }
    /// The data with changes applied (keys as in `Data::set`).
    pub fn data_with(&self, changes: &[(String, f64)]) -> Data {
        let mut d = self.base.clone();
        for (k, v) in changes { d.set(k, *v); }
        d
    }
    /// Strength of every team (campaign, PvP, boss). `done` counts finished teams, for a progress bar.
    pub fn strengths(&mut self, changes: &[(String, f64)], evo: Option<String>, done: Option<&AtomicUsize>) -> Vec<[f64; 3]> {
        let d = self.data_with(changes);
        let nf = self.nf;
        let foes = foes(&d);
        let s = Setup::new(&d, evo.clone());
        let ck = consts_key(&d) ^ evo.as_ref().map_or(0, |e| { let mut h = DefaultHasher::new(); e.hash(&mut h); h.finish() });
        let team_keys: Vec<u64> = self.list.iter().map(|t| { let mut h = DefaultHasher::new(); ck.hash(&mut h); layout_key(&d, t, &mut h); h.finish() }).collect();
        let foe_keys: Vec<u64> = foes.iter().map(|f| { let mut h = DefaultHasher::new(); layout_key(&d, &f.team, &mut h); (f.group as u8, f.tie, f.low.to_bits(), f.high.to_bits()).hash(&mut h); h.finish() }).collect();
        let (dref, cache_ref, list) = (&d, &self.cache, &self.list);
        let res: Vec<(Vec<(usize, u64, f64)>, [f64; 3])> = parallel(list.len(), self.threads, |t| {
            let mut sc = None;
            let mut sum = [0.0; 3];
            let mut n = [0usize; 3];
            let mut fresh = Vec::new();
            for (fi, f) in foes.iter().enumerate() {
                let key = (team_keys[t] ^ foe_keys[fi].rotate_left(17)) | 1;
                let c = &cache_ref[t * nf + fi];
                let r = if c[0].0 == key { c[0].1 } else if c[1].0 == key { c[1].1 } else {
                    let r = measure(dref, &s, &list[t], f, &mut sc);
                    fresh.push((fi, key, r));
                    r
                };
                sum[f.group as usize] += r;
                n[f.group as usize] += 1;
            }
            if let Some(c) = done { c.fetch_add(1, Ordering::Relaxed); }
            (fresh, [sum[0] / n[0] as f64, sum[1] / n[1] as f64, sum[2] / n[2] as f64])
        });
        let mut strengths = Vec::with_capacity(self.list.len());
        for (t, (fresh, st)) in res.into_iter().enumerate() {
            self.played += fresh.len() as u64 * d.team_power.steps as u64;
            for (fi, key, r) in fresh { let c = &mut self.cache[t * nf + fi]; c[1] = c[0]; c[0] = (key, r); }
            strengths.push(st);
        }
        strengths
    }
}

/// `battle-sim serve DATA TEAMS THREADS`, then commands on stdin, like fast.exe:
///   ref M S M S M S          average and spread used to add up campaign, PvP and bosses
///   eval [KEY VALUE ...]     one line of results (see report)
///   dump FILE [KEY VALUE ...] one line per team, like tests/lune/teams
/// Results seen before are reused: asking again with one hero changed only replays that hero's fights.
pub fn serve(data: &str, teams: &str, threads: usize) {
    let mut ev = Evaluator::new(Data::load(data), read_teams(teams), threads);
    let mut reference = [0.0, 1.0, 0.0, 1.0, 0.0, 1.0];
    let stdin = std::io::stdin();
    for line in stdin.lock().lines() {
        let line = line.unwrap();
        let w: Vec<&str> = line.split_whitespace().collect();
        if w.is_empty() { continue; }
        let mut evo = None;
        let mut at = 1;
        let mut out = None;
        match w[0] {
            "ref" => { for i in 0..6 { reference[i] = w[1 + i].parse().unwrap(); } continue; }
            "dump" => { out = Some(w[1].to_string()); at = 2; }
            "eval" => {}
            _ => { eprintln!("unknown command {}", w[0]); continue; }
        }
        let mut changes = Vec::new();
        while at < w.len() {
            if let Some(e) = w[at].strip_prefix("evo=") { evo = Some(e.to_string()); at += 1; continue; }
            changes.push((w[at].to_string(), w[at + 1].parse().expect("number")));
            at += 2;
        }
        let strengths = ev.strengths(&changes, evo, None);
        match out {
            Some(path) => {
                let mut f = std::io::BufWriter::new(std::fs::File::create(&path).expect("dump file"));
                for (t, r) in ev.list.iter().zip(&strengths) { writeln!(f, "{} {:.4} {:.4} {:.4}", team_name(t), r[0], r[1], r[2]).unwrap(); }
                println!("ok 0");
            }
            None => println!("{}", report(&ev.base, &ev.list, &strengths, &reference).line()),
        }
        std::io::stdout().flush().unwrap();
    }
}

/// Average and spread of each group over a list of strengths: a `ref` line that makes every group count
/// the same (used by the app when no reference is given).
pub fn reference_of(st: &[[f64; 3]]) -> [f64; 6] {
    let n = st.len().max(1) as f64;
    let mut r = [0.0; 6];
    for g in 0..3 {
        let m = st.iter().map(|s| s[g]).sum::<f64>() / n;
        let v = st.iter().map(|s| (s[g] - m) * (s[g] - m)).sum::<f64>() / n;
        r[2 * g] = m;
        r[2 * g + 1] = v.sqrt().max(1e-9);
    }
    r
}

pub struct HeroRow { pub name: String, pub rarity: String, pub value: f64, pub top: f64, pub share: f64, pub teams: usize }
pub struct Report { pub camp: f64, pub cores: f64, pub mu: f64, pub heroes: Vec<HeroRow>, pub pairs: Vec<(String, String, f64)>, pub totals: Vec<f64> }
impl Report {
    pub fn line(&self) -> String {
        let mut line = format!("{:.6} {:.6} {:.6} 0", self.camp, self.cores, self.mu);
        for h in &self.heroes { line += &format!(" {} {:.5} {:.5} {:.5}", h.name, h.value, h.top, h.share); }
        for p in &self.pairs { line += &format!(" pair {:.5}", p.2); }
        line
    }
}

/// Same line as fast.c's report(): campaign average, share of Legendaries in the best 2% of teams without
/// Mythics, average, 0 (fast.c's overflow count; this engine has no limits), then per hero: NAME, value with
/// random teammates, value in its best 3% of teams, share of the best 2% without Timekeeper, then
/// "pair X" for each two Mythics.
pub fn report(d: &Data, list: &[Layout], st: &[[f64; 3]], r: &[f64; 6]) -> Report {
    let w = [0.4, 0.4, 0.2];
    let n = list.len();
    let tot: Vec<f64> = st.iter().map(|s| (0..3).map(|g| w[g] * (s[g] - r[2 * g]) / r[2 * g + 1]).sum()).collect();
    let mu = tot.iter().sum::<f64>() / n as f64;
    let camp = st.iter().map(|s| s[0]).sum::<f64>() / n as f64;
    let mut ord: Vec<usize> = (0..n).collect();
    ord.sort_by(|&a, &b| tot[b].partial_cmp(&tot[a]).unwrap());
    let mut names: Vec<&String> = d.heroes.keys().collect();
    names.sort();
    let idx = |id: &str| names.iter().position(|x| x.as_str() == id).unwrap();
    let h = names.len();
    let (mut sum, mut top, mut cnt, mut k1, mut in1) = (vec![0.0; h], vec![0.0; h], vec![0usize; h], vec![0usize; h], vec![0usize; h]);
    let mut pair = vec![vec![0.0; h]; h];
    let mut pn = vec![vec![0usize; h]; h];
    let members = |t: &Layout| -> Vec<usize> { t.rows.iter().flatten().map(|x| idx(x)).collect() };
    for (t, team) in list.iter().enumerate() {
        let m = members(team);
        for &a in &m { cnt[a] += 1; sum[a] += tot[t]; for &b in &m { pair[a][b] += tot[t]; pn[a][b] += 1; } }
    }
    let rarity = |i: usize| d.rarities[d.defs[d.hero(names[i])].rarity as usize].as_str();
    let tk = names.iter().position(|x| x.as_str() == "Timekeeper");
    let lim = n / 50;
    let (mut seen1, mut seen2, mut cores) = (0, 0, 0);
    for &o in &ord {
        let m = members(&list[o]);
        let has_tk = m.iter().any(|&a| Some(a) == tk);
        let myth = m.iter().any(|&a| rarity(a) == "Mythic");
        let leg = m.iter().any(|&a| rarity(a) == "Legendary");
        for &a in &m { if k1[a] < cnt[a] / 33 { k1[a] += 1; top[a] += tot[o]; } }
        if !has_tk && seen1 < lim { seen1 += 1; for &a in &m { in1[a] += 1; } }
        if !myth && seen2 < lim { seen2 += 1; cores += leg as usize; }
    }
    let heroes = (0..h).map(|i| HeroRow {
        name: names[i].clone(), rarity: rarity(i).to_string(), value: sum[i] / cnt[i] as f64 - mu,
        top: top[i] / k1[i] as f64, share: in1[i] as f64 / lim as f64, teams: cnt[i],
    }).collect();
    let mut pairs = Vec::new();
    for i in 0..h { for j in 0..i { if rarity(i) == "Mythic" && rarity(j) == "Mythic" {
        pairs.push((names[i].clone(), names[j].clone(), pair[i][j] / pn[i][j] as f64 - sum[i] / cnt[i] as f64 - sum[j] / cnt[j] as f64 + mu));
    } } }
    Report { camp, cores: cores as f64 / lim as f64, mu, heroes, pairs, totals: tot }
}
