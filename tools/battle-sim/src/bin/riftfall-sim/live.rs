//! "Timed run": plays fresh random teams on every core for as long as you choose, and keeps running totals
//! so the charts and the table update live. Each team gets the same exact TeamPower measurement as the Hero
//! balance tab (16 enemy teams, 7 fights each), so after a long run the numbers settle on the same answers
//! with a much smaller margin of error.
use battle_sim::data::Data;
use battle_sim::engine::Layout;
use battle_sim::power::{self, Setup};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

pub const HIST_BINS: usize = 250;
pub const HIST_LO: f64 = -0.5;
pub const HIST_HI: f64 = 2.0;
/// Teams kept for the "best teams" and "top 2%" numbers. Past this, a fair random sample is kept.
const KEEP: usize = 3_000_000;
const W: [f64; 3] = [0.4, 0.4, 0.2];

pub struct Sample { pub t: f64, pub fps: f64, pub values: Vec<f32> }

#[derive(Clone, Default)]
pub struct Detail { pub top: Vec<f64>, pub share: Vec<f64>, pub cores: f64, pub from: usize }

pub struct Stats {
    pub names: Vec<String>,
    pub rarity: Vec<String>,
    pub n: u64,
    pub fights: u64,
    pub sum: f64,
    pub sumsq: f64,
    pub sum_g: [f64; 3],
    pub cnt: Vec<u64>,
    pub hsum: Vec<f64>,
    pub hsumsq: Vec<f64>,
    pub hsum_g: Vec<[f64; 3]>,
    pub pair: Vec<Vec<f64>>,
    pub pn: Vec<Vec<u64>>,
    pub hist: [u64; HIST_BINS],
    pub best: Vec<([u8; 5], [f64; 3], f64)>,
    store: Vec<([u8; 5], f32)>,
    rng: u64,
    pub history: Vec<Sample>,
    pub detail: Detail,
}

impl Stats {
    fn new(d: &Data) -> Stats {
        let mut names: Vec<String> = d.heroes.keys().cloned().collect();
        names.sort();
        let h = names.len();
        let rarity = names.iter().map(|x| d.rarities[d.defs[d.hero(x)].rarity as usize].clone()).collect();
        Stats {
            names, rarity, n: 0, fights: 0, sum: 0.0, sumsq: 0.0, sum_g: [0.0; 3], cnt: vec![0; h], hsum: vec![0.0; h],
            hsumsq: vec![0.0; h], hsum_g: vec![[0.0; 3]; h], pair: vec![vec![0.0; h]; h], pn: vec![vec![0; h]; h],
            hist: [0; HIST_BINS], best: Vec::new(), store: Vec::new(), rng: 0x9e3779b97f4a7c15, history: Vec::new(), detail: Detail::default(),
        }
    }

    fn add(&mut self, m: [u8; 5], s: [f64; 3], fights: u64) {
        let tot: f64 = (0..3).map(|g| W[g] * s[g]).sum();
        self.n += 1;
        self.fights += fights;
        self.sum += tot;
        self.sumsq += tot * tot;
        for g in 0..3 { self.sum_g[g] += s[g]; }
        for &a in &m {
            let a = a as usize;
            self.cnt[a] += 1;
            self.hsum[a] += tot;
            self.hsumsq[a] += tot * tot;
            for g in 0..3 { self.hsum_g[a][g] += s[g]; }
            for &b in &m { self.pair[a][b as usize] += tot; self.pn[a][b as usize] += 1; }
        }
        let bin = (((tot - HIST_LO) / (HIST_HI - HIST_LO)) * HIST_BINS as f64).floor().clamp(0.0, HIST_BINS as f64 - 1.0) as usize;
        self.hist[bin] += 1;
        // best distinct line-ups (the same five heroes in another order count once)
        let mut key = m;
        key.sort();
        if self.best.len() < 10 || tot > self.best.last().unwrap().2 {
            match self.best.iter().position(|b| { let mut k = b.0; k.sort(); k == key }) {
                Some(i) if self.best[i].2 >= tot => {}
                Some(i) => { self.best[i] = (m, s, tot); }
                None => { self.best.push((m, s, tot)); }
            }
            self.best.sort_by(|a, b| b.2.partial_cmp(&a.2).unwrap_or(std::cmp::Ordering::Equal));
            self.best.truncate(10);
        }
        // reservoir sample for the rank-based numbers
        if self.store.len() < KEEP { self.store.push((m, tot as f32)); } else {
            self.rng ^= self.rng << 13; self.rng ^= self.rng >> 7; self.rng ^= self.rng << 17;
            let j = (self.rng % self.n) as usize;
            if j < KEEP { self.store[j] = (m, tot as f32); }
        }
    }

    pub fn mean(&self) -> f64 { self.sum / self.n.max(1) as f64 }
    /// Strength of teams with hero `h`, compared with the average team (same as the Hero balance tab).
    pub fn value(&self, h: usize) -> f64 { if self.cnt[h] == 0 { 0.0 } else { self.hsum[h] / self.cnt[h] as f64 - self.mean() } }
    pub fn value_g(&self, h: usize, g: usize) -> f64 {
        if self.cnt[h] == 0 { 0.0 } else { self.hsum_g[h][g] / self.cnt[h] as f64 - self.sum_g[g] / self.n.max(1) as f64 }
    }
    /// 95% margin of error of `value(h)`.
    pub fn margin(&self, h: usize) -> f64 {
        let c = self.cnt[h] as f64;
        if c < 2.0 { return f64::INFINITY; }
        let m = self.hsum[h] / c;
        let var = (self.hsumsq[h] / c - m * m).max(0.0) * c / (c - 1.0);
        1.96 * (var / c).sqrt()
    }
    pub fn spread(&self) -> f64 {
        let n = self.n as f64;
        if n < 2.0 { return 0.0; }
        let m = self.mean();
        ((self.sumsq / n - m * m).max(0.0)).sqrt()
    }
    pub fn pairs(&self) -> Vec<(String, String, f64)> {
        let h = self.names.len();
        let mut out = Vec::new();
        for i in 0..h { for j in 0..i {
            if self.rarity[i] == "Mythic" && self.rarity[j] == "Mythic" && self.pn[i][j] > 0 && self.cnt[i] > 0 && self.cnt[j] > 0 {
                out.push((self.names[i].clone(), self.names[j].clone(),
                    self.pair[i][j] / self.pn[i][j] as f64 - self.hsum[i] / self.cnt[i] as f64 - self.hsum[j] / self.cnt[j] as f64 + self.mean()));
            }
        } }
        out
    }
}

/// The rank-based numbers of the Hero balance tab (best 3% per hero, share of the best 2% without
/// Timekeeper, Legendaries in the best 2% without Mythics), from the kept teams.
fn detail(store: &[([u8; 5], f32)], names: &[String], rarity: &[String]) -> Detail {
    let n = store.len();
    let h = names.len();
    let mut ord: Vec<usize> = (0..n).collect();
    ord.sort_unstable_by(|&a, &b| store[b].1.partial_cmp(&store[a].1).unwrap_or(std::cmp::Ordering::Equal));
    let mut cnt = vec![0usize; h];
    for (m, _) in store { for &a in m { cnt[a as usize] += 1; } }
    let mu = store.iter().map(|x| x.1 as f64).sum::<f64>() / n.max(1) as f64;
    let tk = names.iter().position(|x| x == "Timekeeper");
    let lim = n / 50;
    let (mut top, mut k1, mut in1) = (vec![0.0; h], vec![0usize; h], vec![0usize; h]);
    let (mut seen1, mut seen2, mut cores) = (0, 0, 0);
    for &o in &ord {
        let (m, tot) = store[o];
        let has_tk = m.iter().any(|&a| Some(a as usize) == tk);
        let myth = m.iter().any(|&a| rarity[a as usize] == "Mythic");
        let leg = m.iter().any(|&a| rarity[a as usize] == "Legendary");
        for &a in &m { let a = a as usize; if k1[a] < cnt[a] / 33 { k1[a] += 1; top[a] += tot as f64; } }
        if !has_tk && seen1 < lim { seen1 += 1; for &a in &m { in1[a as usize] += 1; } }
        if !myth && seen2 < lim { seen2 += 1; cores += leg as usize; }
    }
    Detail {
        top: (0..h).map(|i| if k1[i] > 0 { top[i] / k1[i] as f64 - mu } else { f64::NAN }).collect(),
        share: (0..h).map(|i| if lim > 0 { in1[i] as f64 / lim as f64 } else { 0.0 }).collect(),
        cores: if lim > 0 { cores as f64 / lim as f64 } else { 0.0 },
        from: n,
    }
}

/// Random teams made the same way as the game's TeamPower.random: 2 front heroes from the heroes with a
/// front row buff (not Pyre), 3 back heroes from those with a back row buff, no hero twice, each row sorted.
pub struct TeamMaker { front: Vec<u8>, back: Vec<u8>, rng: u64 }
impl TeamMaker {
    pub fn new(d: &Data, names: &[String], seed: u64) -> TeamMaker {
        let pick = |row: usize| (0..names.len() as u8).filter(|&i| d.defs[d.hero(&names[i as usize])].row_buff[row].is_some() && !(row == 1 && names[i as usize] == "Pyre")).collect();
        TeamMaker { front: pick(1), back: pick(3), rng: seed | 1 }
    }
    fn next(&mut self, n: usize) -> usize {
        // splitmix64
        self.rng = self.rng.wrapping_add(0x9e3779b97f4a7c15);
        let mut z = self.rng;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d049bb133111eb);
        ((z ^ (z >> 31)) % n as u64) as usize
    }
    pub fn team(&mut self) -> [u8; 5] {
        let mut m = [u8::MAX; 5];
        let mut k = 0;
        for (pool, count) in [(self.front.clone(), 2), (self.back.clone(), 3)] {
            let start = k;
            while k < start + count {
                let id = pool[self.next(pool.len())];
                if !m[..k].contains(&id) { m[k] = id; k += 1; }
            }
            m[start..k].sort();
        }
        m
    }
}

pub struct Run {
    pub stats: Arc<Mutex<Stats>>,
    pub stop: Arc<AtomicBool>,
    pub done: Arc<AtomicBool>,
    pub started: Instant,
    pub length: Duration,
    pub evo_label: String,
}

impl Run {
    pub fn start(d: Arc<Data>, evo: Option<String>, evo_label: String, length: Duration, threads: usize, ctx: eframe::egui::Context) -> Run {
        let stats = Arc::new(Mutex::new(Stats::new(&d)));
        let stop = Arc::new(AtomicBool::new(false));
        let done = Arc::new(AtomicBool::new(false));
        let started = Instant::now();
        let deadline = started + length;
        let (st, sp, dn) = (stats.clone(), stop.clone(), done.clone());
        let seed = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(1, |t| t.as_nanos() as u64);
        std::thread::spawn(move || {
            let names = st.lock().unwrap().names.clone();
            let rarity = st.lock().unwrap().rarity.clone();
            let per = (d.team_power.foes.len() * d.team_power.steps as usize) as u64;
            let workers_left = std::sync::atomic::AtomicUsize::new(threads);
            std::thread::scope(|s| {
                for w in 0..threads {
                    let (d, names, st, sp, evo, wl) = (&d, &names, &st, &sp, evo.clone(), &workers_left);
                    s.spawn(move || {
                        let setup = Setup::new(d, evo);
                        let foes = power::foes(d);
                        let mut maker = TeamMaker::new(d, names, seed ^ (w as u64 + 1).wrapping_mul(0xd1b54a32d192ed03));
                        let mut sc = None;
                        let mut batch: Vec<([u8; 5], [f64; 3])> = Vec::with_capacity(8);
                        while !sp.load(Ordering::Relaxed) && Instant::now() < deadline {
                            let m = maker.team();
                            let t = Layout { rows: [vec![names[m[0] as usize].clone(), names[m[1] as usize].clone()], Vec::new(),
                                m[2..].iter().map(|&i| names[i as usize].clone()).collect()] };
                            batch.push((m, power::strength(d, &setup, &t, &foes, &mut sc)));
                            if batch.len() >= 8 { let mut g = st.lock().unwrap(); for (m, r) in batch.drain(..) { g.add(m, r, per); } }
                        }
                        let mut g = st.lock().unwrap();
                        for (m, r) in batch.drain(..) { g.add(m, r, per); }
                        wl.fetch_sub(1, Ordering::Relaxed);
                    });
                }
                // sampler: one point per interval for the charts, rank-based numbers every few seconds
                let mut every = 0.5f64;
                let (mut last_t, mut last_f, mut last_detail) = (0.0f64, 0u64, Instant::now());
                loop {
                    std::thread::sleep(Duration::from_millis(100));
                    let finished = workers_left.load(Ordering::Relaxed) == 0;
                    let t = started.elapsed().as_secs_f64();
                    if t - last_t >= every || finished {
                        let mut g = st.lock().unwrap();
                        let fps = (g.fights - last_f) as f64 / (t - last_t).max(1e-6);
                        let values = (0..g.names.len()).map(|h| g.value(h) as f32).collect();
                        if g.n > 0 { g.history.push(Sample { t, fps, values }); }
                        if g.history.len() > 1200 {
                            // keep the chart light on long runs: halve the points, sample half as often
                            let old = std::mem::take(&mut g.history);
                            g.history = old.into_iter().enumerate().filter(|(i, _)| i % 2 == 1).map(|x| x.1).collect();
                            every *= 2.0;
                        }
                        last_t = t;
                        last_f = g.fights;
                        ctx.request_repaint();
                    }
                    let gap = if st.lock().unwrap().store.len() > 500_000 { 15 } else { 4 };
                    if last_detail.elapsed().as_secs() >= gap || finished {
                        let store = st.lock().unwrap().store.clone();
                        if store.len() >= 50 { let det = detail(&store, &names, &rarity); st.lock().unwrap().detail = det; }
                        last_detail = Instant::now();
                        ctx.request_repaint();
                    }
                    if finished { break; }
                }
            });
            dn.store(true, Ordering::Relaxed);
            ctx.request_repaint();
        });
        Run { stats, stop, done, started, length, evo_label }
    }
    pub fn running(&self) -> bool { !self.done.load(Ordering::Relaxed) }
}

#[cfg(test)]
mod tests {
    use super::*;
    /// Running totals give the same hero numbers as the Hero balance tab's report on the same teams.
    #[test]
    fn matches_report() {
        // needs data.json (sim_export) and 200 teams in out/teams200.txt (first lines of a teams file)
        if !std::path::Path::new("out/teams200.txt").exists() || !std::path::Path::new("data.json").exists() { return; }
        let d = Data::load("data.json");
        let teams = power::read_teams("out/teams200.txt");
        let s = Setup::new(&d, None);
        let foes = power::foes(&d);
        let st: Vec<[f64; 3]> = teams.iter().map(|t| power::strength(&d, &s, t, &foes, &mut None)).collect();
        let r = power::report(&d, &teams, &st, &[0.0, 1.0, 0.0, 1.0, 0.0, 1.0]);
        let mut g = Stats::new(&d);
        for (t, x) in teams.iter().zip(&st) {
            let ids: Vec<u8> = t.rows.iter().flatten().map(|h| g.names.iter().position(|n| n == h).unwrap() as u8).collect();
            g.add([ids[0], ids[1], ids[2], ids[3], ids[4]], *x, 1);
        }
        let det = detail(&g.store, &g.names, &g.rarity);
        assert!((g.mean() - r.mu).abs() < 1e-9);
        assert!((det.cores - r.cores).abs() < 1e-9);
        for (i, h) in r.heroes.iter().enumerate() {
            assert_eq!(g.names[i], h.name);
            assert!((g.value(i) - h.value).abs() < 1e-9, "{}", h.name);
            assert!((det.top[i] - (h.top - r.mu)).abs() < 1e-5 || h.top.is_nan(), "{} top", h.name);
            assert!((det.share[i] - h.share).abs() < 1e-9, "{} share", h.name);
        }
        let p = g.pairs();
        for (a, b) in p.iter().zip(&r.pairs) { assert!((a.2 - b.2).abs() < 1e-9); }
        // the team maker follows the row rules
        let mut m = TeamMaker::new(&d, &g.names, 7);
        for _ in 0..1000 {
            let t = m.team();
            let mut u = t.to_vec(); u.sort(); u.dedup();
            assert_eq!(u.len(), 5);
            assert!(t[..2].iter().all(|x| m.front.contains(x)) && t[2..].iter().all(|x| m.back.contains(x)));
        }
    }
}
