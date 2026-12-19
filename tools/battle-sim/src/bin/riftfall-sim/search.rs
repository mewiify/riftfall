//! "Best teams": the strongest of the random teams, and a search that improves teams one change at a time
//! (swap a hero for another, or swap a front and a back hero) until no single change helps.
use battle_sim::data::Data;
use battle_sim::engine::Layout;
use battle_sim::power::{self, Setup};
use std::collections::HashMap;
use std::sync::atomic::{AtomicUsize, Ordering};

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum RankBy { Overall, Campaign, Pvp, Boss }
impl RankBy {
    pub fn label(self) -> &'static str {
        match self { RankBy::Overall => "Overall (40% campaign, 40% PvP, 20% bosses)", RankBy::Campaign => "Campaign", RankBy::Pvp => "PvP", RankBy::Boss => "Bosses" }
    }
    pub fn score(self, s: &[f64; 3]) -> f64 {
        match self { RankBy::Overall => 0.4 * s[0] + 0.4 * s[1] + 0.2 * s[2], RankBy::Campaign => s[0], RankBy::Pvp => s[1], RankBy::Boss => s[2] }
    }
}

pub struct Filters { pub must: Vec<String>, pub never: Vec<String>, pub rank: RankBy }
impl Filters {
    pub fn allows(&self, t: &Layout) -> bool {
        let all: Vec<&String> = t.rows.iter().flatten().collect();
        self.must.iter().all(|m| all.contains(&m)) && !all.iter().any(|h| self.never.contains(h))
    }
}

pub fn members(t: &Layout) -> [String; 5] {
    let f = &t.rows[0];
    let b = &t.rows[2];
    [f[0].clone(), f[1].clone(), b[0].clone(), b[1].clone(), b[2].clone()]
}
pub fn layout(m: &[String; 5]) -> Layout { Layout { rows: [m[..2].to_vec(), Vec::new(), m[2..].to_vec()] } }

/// Every team one change away: one hero replaced by any hero not in the team, or a front and back hero
/// swapping places.
fn neighbours(m: &[String; 5], pool: &[String], f: &Filters) -> Vec<[String; 5]> {
    let mut out = Vec::new();
    for slot in 0..5 {
        if f.must.contains(&m[slot]) { continue; }
        for h in pool {
            if m.contains(h) || f.never.contains(h) { continue; }
            let mut n = m.clone();
            n[slot] = h.clone();
            out.push(n);
        }
    }
    for a in 0..2 { for b in 2..5 { let mut n = m.clone(); n.swap(a, b); out.push(n); } }
    out
}

pub struct Found { pub team: [String; 5], pub s: [f64; 3], pub score: f64 }

/// Measures teams (exact TeamPower), remembering every result so no team is played twice.
pub struct Measurer<'a> { d: &'a Data, setup: Setup, foes: Vec<power::Foe>, threads: usize, pub memo: HashMap<[String; 5], [f64; 3]>, pub fights: &'a AtomicUsize }
impl<'a> Measurer<'a> {
    pub fn new(d: &'a Data, evo: Option<String>, threads: usize, fights: &'a AtomicUsize) -> Measurer<'a> {
        Measurer { d, setup: Setup::new(d, evo), foes: power::foes(d), threads, memo: HashMap::new(), fights }
    }
    pub fn measure(&mut self, teams: &[[String; 5]]) -> Vec<[f64; 3]> {
        let todo: Vec<[String; 5]> = { let mut t: Vec<[String; 5]> = teams.iter().filter(|t| !self.memo.contains_key(*t)).cloned().collect(); t.sort(); t.dedup(); t };
        let per = self.foes.len() * self.d.team_power.steps as usize;
        let (d, s, foes, fights) = (self.d, &self.setup, &self.foes, self.fights);
        let res = power::parallel(todo.len(), self.threads, |i| {
            let r = power::strength(d, s, &layout(&todo[i]), foes, &mut None);
            fights.fetch_add(per, Ordering::Relaxed);
            r
        });
        for (t, r) in todo.into_iter().zip(res) { self.memo.insert(t, r); }
        teams.iter().map(|t| self.memo[t]).collect()
    }
}

/// Hill climbing from the best starting teams. `starts`: teams to begin from (best first).
pub fn search(m: &mut Measurer, pool: &[String], f: &Filters, starts: Vec<[String; 5]>, stop: &AtomicUsize) -> Vec<Found> {
    for start in starts {
        if stop.load(Ordering::Relaxed) != 0 { break; }
        let mut cur = start;
        let mut cur_s = m.measure(std::slice::from_ref(&cur))[0];
        // climb: take the best single change while it helps
        loop {
            if stop.load(Ordering::Relaxed) != 0 { break; }
            let ns = neighbours(&cur, pool, f);
            let rs = m.measure(&ns);
            let best = ns.iter().zip(&rs).max_by(|a, b| f.rank.score(a.1).partial_cmp(&f.rank.score(b.1)).unwrap_or(std::cmp::Ordering::Equal));
            match best {
                Some((t, s)) if f.rank.score(s) > f.rank.score(&cur_s) + 1e-12 => { cur = t.clone(); cur_s = *s; }
                _ => break,
            }
        }
    }
    // Every team measured on the way counts too: the list shows the best distinct line-ups seen.
    let mut all: Vec<Found> = m.memo.iter().filter(|(t, _)| f.allows(&layout(t))).map(|(t, s)| Found { team: t.clone(), s: *s, score: f.rank.score(s) }).collect();
    all.sort_by(|a, b| b.score.partial_cmp(&a.score).unwrap_or(std::cmp::Ordering::Equal));
    // Same five heroes in another order count once (keep the best order).
    let mut seen: Vec<[String; 5]> = Vec::new();
    let mut out = Vec::new();
    for x in all {
        let mut key = x.team.clone();
        key.sort();
        if seen.contains(&key) { continue; }
        seen.push(key);
        out.push(x);
        if out.len() >= 25 { break; }
    }
    out
}

/// Makes a starting team fit the filters: drops left-out heroes, puts must-have heroes in, fills gaps.
pub fn repair(t: &[String; 5], pool: &[String], f: &Filters) -> Option<[String; 5]> {
    let mut m = t.clone();
    let mut need: Vec<String> = f.must.iter().filter(|h| !m.contains(h)).cloned().collect();
    for slot in [4usize, 3, 2, 1, 0] {
        if f.never.contains(&m[slot]) || (!need.is_empty() && !f.must.contains(&m[slot])) {
            if let Some(h) = need.pop() { m[slot] = h; continue; }
            if f.never.contains(&m[slot]) {
                let h = pool.iter().find(|h| !m.contains(h) && !f.never.contains(h))?;
                m[slot] = h.clone();
            }
        }
    }
    if need.is_empty() && f.allows(&layout(&m)) { Some(m) } else { None }
}
