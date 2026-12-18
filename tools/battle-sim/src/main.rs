//! Riftfall battle simulator: the game's fight rules in Rust, for balance tests. See README.md.
use battle_sim::data::Data;
use battle_sim::engine::Battle;
use battle_sim::trace::{outcome, trace};
use battle_sim::{power, smart, spec};
use std::io::Write;

const USAGE: &str = "battle-sim: Riftfall's fight rules in Rust (see tools/battle-sim/README.md)
  battle-sim trace  DATA SPECS.json OUT.txt        every turn of every fight (proof against tests/lune/sim_trace)
  battle-sim fights DATA SPECS.json [THREADS]       one line per fight: id result turns
  battle-sim teams  DATA TEAMS.txt OUT.txt [THREADS] [CHANGES.json] [evo=A|B]
                                                   TeamPower strength per team (same as tests/lune/teams)
  battle-sim serve  DATA TEAMS.txt [THREADS]       commands on stdin (ref / eval / dump), like fast.c
  battle-sim bench  DATA [SECONDS]                 fights per second
  battle-sim tries  DATA TEAMS.txt TRIES.txt OUT.bin [THREADS]
                    measure every team once per line of TRIES (\"KEY VALUE ...\", empty = no change), like a
                    night of balance tries; OUT gets every (team, foe) answer. Env: OLD=1 (the old way),
                    WARM=0, TABLE=0, SAVE=results.bin (load at start, save every 5 minutes and at the end)";

fn specs(path: &str) -> Vec<spec::Spec> {
    let v: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(path).expect("specs file")).expect("specs json");
    v.as_array().expect("a list of fights").iter().map(spec::parse).collect()
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let arg = |i: usize| a.get(i).map(|s| s.as_str());
    let threads = |i: usize| arg(i).and_then(|s| s.parse().ok()).unwrap_or_else(|| std::thread::available_parallelism().map_or(4, |n| n.get()));
    match arg(1) {
        Some("trace") if a.len() >= 5 => {
            let d = Data::load(&a[2]);
            let out: Vec<String> = specs(&a[3]).iter().map(|s| trace(&d, s)).collect();
            std::fs::write(&a[4], out.join("\n") + "\n").expect("write trace");
        }
        Some("fights") if a.len() >= 4 => {
            let d = Data::load(&a[2]);
            let list = specs(&a[3]);
            let t = std::time::Instant::now();
            let results = power::parallel(list.len(), threads(4), |i| {
                let s = &list[i];
                let mut b = Battle::new(&d, &s.team, &s.enemies, &s.opts);
                b.smart_auto = s.smart_auto;
                let mut sc = smart::Scratch::new(&b);
                let r = smart::run(&mut b, &mut sc);
                (outcome(r), b.turn)
            });
            let mut o = std::io::BufWriter::new(std::io::stdout());
            for (s, (r, turns)) in list.iter().zip(results) { writeln!(o, "{} {} {}", s.id, r, turns).unwrap(); }
            eprintln!("{} fights in {:.3}s", list.len(), t.elapsed().as_secs_f64());
        }
        Some("teams") if a.len() >= 5 => power::teams_cmd(&a[2], &a[3], &a[4], threads(5), &a[6.min(a.len())..]),
        Some("serve") if a.len() >= 4 => power::serve(&a[2], &a[3], threads(4)),
        Some("edges") if a.len() >= 5 => edges(&a[2], &a[3], a[4].parse().unwrap(), &a[5..]),
        Some("tries") if a.len() >= 6 => tries(&a[2], &a[3], &a[4], &a[5], threads(6)),
        Some("bench") if a.len() >= 3 => power::bench(&a[2], arg(3).and_then(|s| s.parse().ok()).unwrap_or(5.0)),
        _ => { eprintln!("{USAGE}"); std::process::exit(2); }
    }
}

fn tries(data: &str, teams: &str, tries: &str, out: &str, threads: usize) {
    let mut ev = power::Evaluator::new(Data::load(data), power::read_teams(teams), threads);
    let save = std::env::var("SAVE").ok().map(std::path::PathBuf::from);
    if let Some(p) = &save { eprintln!("loaded {} saved results", ev.load(p)); }
    eprintln!("speed-ups: {:?}", ev.speed);
    let mut raw: Vec<u8> = Vec::new();
    let t0 = std::time::Instant::now();
    let mut last_save = std::time::Instant::now();
    for (i, line) in std::fs::read_to_string(tries).expect("tries file").lines().enumerate() {
        let w: Vec<&str> = line.split_whitespace().collect();
        let mut changes = Vec::new();
        let mut evo = None;
        let mut at = 0;
        while at < w.len() {
            if let Some(e) = w[at].strip_prefix("evo=") { evo = Some(e.to_string()); at += 1; continue; }
            changes.push((w[at].to_string(), w[at + 1].parse::<f64>().expect("number")));
            at += 2;
        }
        let before = ev.fought.load(std::sync::atomic::Ordering::Relaxed);
        let t = std::time::Instant::now();
        let st = ev.strengths(&changes, evo, None);
        let avg = st.iter().map(|x| 0.4 * x[0] + 0.4 * x[1] + 0.2 * x[2]).sum::<f64>() / st.len() as f64;
        eprintln!("try {:>3}: {:>9} fights {:>7.2}s  avg {:.6}  {}", i + 1, ev.fought.load(std::sync::atomic::Ordering::Relaxed) - before, t.elapsed().as_secs_f64(), avg, line);
        for r in &ev.raw { raw.extend_from_slice(&r.to_bits().to_le_bytes()); }
        if let Some(p) = &save { if last_save.elapsed().as_secs() >= 300 { ev.save(p).expect("save"); last_save = std::time::Instant::now(); } }
    }
    if let Some(p) = &save { ev.save(p).expect("save"); eprintln!("saved {} results", ev.saved_results()); }
    std::fs::write(out, raw).expect("out");
    eprintln!("TOTAL {} fights in {:.2}s", ev.fought.load(std::sync::atomic::Ordering::Relaxed), t0.elapsed().as_secs_f64());
}

/// Debug: win or lose at every edge of the search grid for one pairing (is winning monotonic?).
pub fn edges(data: &str, team: &str, foe: usize, changes: &[String]) {
    let mut d = Data::load(data);
    for c in changes.chunks(2) { d.set(&c[0], c[1].parse().unwrap()); }
    let (f, b) = team.split_once('|').unwrap();
    let t = battle_sim::engine::Layout { rows: [f.split(',').map(String::from).collect(), vec![], b.split(',').map(String::from).collect()] };
    let foes = power::foes(&d);
    let fo = &foes[foe];
    let s = power::Setup::new(&d, None);
    let (lo, hi, steps) = (fo.low.ln(), fo.high.ln(), d.team_power.steps);
    let mut line = String::new();
    for j in 1..(1u32 << steps) {
        let x = power::grid_edge(lo, hi, steps, j);
        line.push(if power::wins(&d, &s, &t, fo, x.exp(), &mut None) { 'W' } else { '.' });
    }
    println!("{line}");
    let (full, n) = power::measure_from(&d, &s, &t, fo, &mut None, None);
    println!("halving: cell {} ({} fights) x{:.3}", power::grid_cell(lo, hi, steps, full), n, full.exp());
}
