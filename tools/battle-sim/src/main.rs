//! Riftfall battle simulator: the game's fight rules in Rust, for balance tests. See README.md.
mod data;
mod engine;
mod power;
mod smart;
mod spec;

use data::Data;
use engine::{Battle, Outcome, Unit, P};
use std::io::Write;

const USAGE: &str = "battle-sim: Riftfall's fight rules in Rust (see tools/battle-sim/README.md)
  battle-sim trace  DATA SPECS.json OUT.txt        every turn of every fight (proof against tests/lune/sim_trace)
  battle-sim fights DATA SPECS.json [THREADS]       one line per fight: id result turns
  battle-sim teams  DATA TEAMS.txt OUT.txt [THREADS] [CHANGES.json] [evo=A|B]
                                                   TeamPower strength per team (same as tests/lune/teams)
  battle-sim serve  DATA TEAMS.txt [THREADS]       commands on stdin (ref / eval / dump), like fast.c
  battle-sim bench  DATA [SECONDS]                 fights per second";

fn num(v: f64) -> String {
    if v == v.floor() && v.abs() < 9007199254740992.0 {
        format!("{}", v as i64)
    } else {
        let mut s = String::from("x");
        for b in v.to_be_bytes() { s.push_str(&format!("{b:02x}")); }
        s
    }
}

fn state(b: &Battle, i: usize) -> String {
    let u: &Unit = &b.units[i];
    let cds: Vec<String> = u.cds().iter().map(|&c| num(c as f64)).collect();
    [
        num(u.hp), num(u.shield), (u.alive as u8).to_string(), num(u.atk), num(u.spd), num(u.chill as f64),
        (u.frozen as u8).to_string(), (u.skipped_last as u8).to_string(), num(u.rally as f64),
        match u.regen { Some((t, _)) => num(t as f64), None => "-".into() },
        (u.marked as u8).to_string(), num(u.trapped as f64), num(u.taunt as f64), cds.join("/"),
        format!("{}:{}", u.n[0], num(b.total_burn(i as u8))), format!("{}:{}", u.n[1], num(b.total_poison(i as u8))),
        num(u.turns as f64), (u.undo_used as u8).to_string(),
    ].join(",")
}

fn unit_id(b: &Battle, i: u8) -> String {
    let side = b.units[i as usize].side;
    let n = b.units[..=i as usize].iter().filter(|u| u.side == side).count();
    format!("{}{}", if side == P { "P" } else { "E" }, n)
}

fn outcome(r: Outcome) -> &'static str { match r { Outcome::Win => "win", Outcome::Lose => "lose", Outcome::Draw => "draw" } }

fn trace(d: &Data, s: &spec::Spec) -> String {
    let mut b = Battle::new(d, &s.team, &s.enemies, &s.opts);
    b.smart_auto = s.smart_auto;
    let mut sc = smart::Scratch::new(&b);
    let mut out = format!("F {}", s.id);
    for _ in 0..100000 {
        let mut choice = "-".to_string();
        let can = b.start_turn();
        if can {
            let ui = b.current.unwrap();
            if b.smart_applies(ui) {
                if let Some(c) = smart::play(&mut b, &mut sc) { choice = c.to_string(); }
            } else {
                b.resolve_action(None);
            }
        }
        let result = b.end_turn();
        let units: Vec<String> = (0..b.units.len()).map(|i| state(&b, i)).collect();
        out += &format!("\nT {} {} {} {} {} q{} | {}", b.turn, b.round, unit_id(&b, b.current.unwrap()), can as u8, choice, b.queue.len(), units.join(" "));
        if let Some(r) = result {
            out += &format!("\nR {} {}", outcome(r), b.turn);
            break;
        }
    }
    out
}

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
