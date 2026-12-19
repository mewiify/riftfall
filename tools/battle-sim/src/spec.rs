//! Fight specs in JSON: the same shape as BattleEngine.new(team, enemies, opts), so a fight written
//! for the Lua engine (tests/lune/sim_trace.luau) can be played here unchanged.
use crate::engine::{Layout, Options, Pvp, E, P};
use serde_json::Value;

fn strings(v: Option<&Value>) -> Vec<String> {
    match v {
        Some(Value::Array(a)) => a.iter().map(|x| x.as_str().expect("unit id").to_string()).collect(),
        _ => Vec::new(),
    }
}
pub fn layout(v: &Value) -> Layout {
    Layout { rows: [strings(v.get("Front")), strings(v.get("Mid")), strings(v.get("Back"))] }
}
fn map_f(v: Option<&Value>) -> Vec<(String, f64)> {
    match v {
        Some(Value::Object(o)) => o.iter().map(|(k, x)| (k.clone(), x.as_f64().expect("number"))).collect(),
        _ => Vec::new(),
    }
}
fn map_s(v: Option<&Value>) -> Vec<(String, String)> {
    match v {
        Some(Value::Object(o)) => o.iter().map(|(k, x)| (k.clone(), x.as_str().expect("path key").to_string())).collect(),
        _ => Vec::new(),
    }
}

pub struct Spec { pub id: String, pub team: Layout, pub enemies: Layout, pub opts: Options, pub smart_auto: bool }

pub fn parse(v: &Value) -> Spec {
    let o = v.get("opts").cloned().unwrap_or(Value::Null);
    let pvp = o.get("pvp").map(|p| Pvp {
        round_limit: p.get("roundLimit").and_then(|x| x.as_f64()).map(|x| x as i32),
        sudden_death_round: p.get("suddenDeathRound").and_then(|x| x.as_f64()),
        sudden_death_step: p.get("suddenDeathStep").and_then(|x| x.as_f64()),
        limit_draw: p.get("limitRule").and_then(|x| x.as_str()) == Some("draw"),
    });
    let opts = Options {
        pvp,
        enemy_mult: o.get("enemyMult").map(|m| map_f(Some(m))),
        hero_mult: map_f(o.get("heroMult")),
        partner_team: o.get("partnerTeam").map(layout),
        partner_mult: map_f(o.get("partnerMult")),
        enemy_scale: o.get("enemyScale").and_then(|x| x.as_f64()),
        enemy_hp_scale: o.get("enemyHpScale").and_then(|x| x.as_f64()),
        enemy_hero_mult: o.get("enemyHeroMult").and_then(|x| x.as_f64()),
        rules: strings(o.get("rules")),
        tie_first: match o.get("tieFirst").and_then(|x| x.as_str()) {
            Some("P") => P,
            Some("E") => E,
            _ => panic!("tieFirst must be \"P\" or \"E\" (the game picks it at random)"),
        },
        hero_evo: map_s(o.get("heroEvo")),
        partner_evo: map_s(o.get("partnerEvo")),
        enemy_evo: map_s(o.get("enemyEvo")),
        ..Default::default()
    };
    Spec {
        id: match v.get("id") { Some(Value::String(s)) => s.clone(), Some(x) => x.to_string(), None => String::new() },
        team: layout(v.get("team").expect("team")),
        enemies: layout(v.get("enemies").expect("enemies")),
        smart_auto: o.get("smartAuto").and_then(|x| x.as_bool()) != Some(false),
        opts,
    }
}
