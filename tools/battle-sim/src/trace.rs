//! The per-turn trace written by `battle-sim trace` (same format as tests/lune/sim_trace.luau).
use crate::data::Data;
use crate::engine::{Battle, Outcome, Unit, P};
use crate::{smart, spec};

pub fn num(v: f64) -> String {
    if v == v.floor() && v.abs() < 9007199254740992.0 {
        format!("{}", v as i64)
    } else {
        let mut s = String::from("x");
        for b in v.to_be_bytes() { s.push_str(&format!("{b:02x}")); }
        s
    }
}

pub fn state(b: &Battle, i: usize) -> String {
    let u: &Unit = &b.units[i];
    let cds: Vec<String> = u.cds().iter().map(|&c| num(c as f64)).collect();
    [
        num(u.hp), num(u.shield), (u.alive as u8).to_string(), num(u.atk), num(u.spd), num(u.chill as f64),
        (u.frozen as u8).to_string(), (u.skipped_last as u8).to_string(), num(u.rally as f64),
        match u.regen { Some((t, _)) => num(t as f64), None => "-".into() },
        (u.marked as u8).to_string(), num(u.trapped as f64), num(u.taunt as f64), cds.join("/"),
        format!("{}:{}", u.n[0], num(b.total_burn(i as u8))), format!("{}:{}", u.n[1], num(b.total_poison(i as u8))),
        num(u.haste as f64), num(u.turns as f64), (u.undo_used as u8).to_string(),
    ].join(",")
}

pub fn unit_id(b: &Battle, i: u8) -> String {
    let side = b.units[i as usize].side;
    let n = b.units[..=i as usize].iter().filter(|u| u.side == side).count();
    format!("{}{}", if side == P { "P" } else { "E" }, n)
}

pub fn outcome(r: Outcome) -> &'static str { match r { Outcome::Win => "win", Outcome::Lose => "lose", Outcome::Draw => "draw" } }

pub fn trace(d: &Data, s: &spec::Spec) -> String {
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

