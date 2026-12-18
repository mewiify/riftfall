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
  battle-sim bench  DATA [SECONDS]                 fights per second";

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
        Some("bench") if a.len() >= 3 => power::bench(&a[2], arg(3).and_then(|s| s.parse().ok()).unwrap_or(5.0)),
        _ => { eprintln!("{USAGE}"); std::process::exit(2); }
    }
}
