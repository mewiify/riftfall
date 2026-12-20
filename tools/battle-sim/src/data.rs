//! Game data, read from data.json (written by `lune run tests/lune/sim_export` from the game's own files).
//! Nothing here is typed in by hand: heroes, enemies, evolved heroes, rule numbers and Smart Auto weights
//! all come from the export. Ids the Rust engine does not know stop the program, so a new passive or
//! ability can never be skipped by accident.
use serde::Deserialize;
use std::collections::HashMap;

macro_rules! names {
    ($name:ident { $($v:ident),* $(,)? }) => {
        #[derive(Clone, Copy, PartialEq, Eq, Debug)]
        pub enum $name { $($v),* }
        impl $name {
            pub fn parse(s: &str) -> $name {
                match s { $(stringify!($v) => $name::$v,)* _ => panic!(concat!("unknown ", stringify!($name), " {}: the Rust engine needs this rule added"), s) }
            }
        }
    };
}

names!(Passive {
    None, RegenOnAttack, DamageReduction, BurnAndDouble, PoisonAndMark, FrontShieldAtStart, LongBurnOnAttack,
    RallyOnAttack, ChillOnAttack, RallyFrontAtStart, MarkAndHunt, StrongWhileShielded, StrongWhileHurt, JumpToBack,
    PoisonHeals, MarkAfterChill, RegenTeamAtStart, CleanseOnTurn, Pierce, ChainLightning, StrikeBack, CopyEffects,
    HuntWeakest, OverhealToShield, PoisonOnAttack, FrostStance, RallyTeamAtStart, RiftPower, UndoDefeat, Snowfall,
    ShieldEvery3, WindUp,
});

names!(Ab {
    Volley, Protect, Taunt, Bulwark, Flare, Detonate, RibbonDance, VoidStep, Swarm, ToxicCloud, IceHook, GlacierCut,
    FreshBread, GreatBell, Charge, StaticField, Thunderclap, EnGarde, Flurry, PullStrings, Tangle, LineUp, LongShot,
    TimeBreak, WarmLight, Mend, Fireflies, Catalyst, IceArmor, Crescendo, Encore, Unravel, RiftTear, SlowTime,
    FastForward, Rewind, Snowglobe, FlurryShake, Keepsake, Smash,
    EvoAvalanche, EvoBlizzardGlobe, EvoCollector, EvoConvergence, EvoCutStrings, EvoElixir, EvoEmberGlow, EvoExecution,
    EvoFortissimo, EvoHourglass, EvoLastBastion, EvoLighthouse, EvoLunge, EvoMarionette, EvoOvercharge, EvoOverture,
    EvoParadox, EvoPermafrost, EvoRallytheRanks, EvoRicochet, EvoRiftAnchor, EvoRiposteStance, EvoStormFront,
    EvoTransmute, EvoWildfire,
});

impl Ab {
    /// Evolutions.Abilities[id]: an ability that comes from an evolution path.
    pub fn is_evo(self) -> bool {
        (self as u32) >= (Ab::EvoAvalanche as u32)
    }
}

/// Evolution paths the rules check by name (Evolutions `has(u, "Guard.A")`). Paths that only change
/// passive numbers or add an ability are already applied to the exported evolved hero.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Evo {
    None, Other, GuardA, GuardB, HerbalistA, HerbalistB, StokerA, StokerB, BrewerA, BrewerB, SkaterA, SkaterB,
    DrummerB, FalconerB, MasonA, MasonB, BrawlerA, TrackerA, TrackerB, AcrobatA, AcrobatB, BeekeeperA, BeekeeperB,
    IceFisherA, IceFisherB, BakerA, BellringerA, BellringerB, LancerB, PyreB, DuelistA,
}
impl Evo {
    fn parse(s: &str) -> Evo {
        match s {
            "" => Evo::None,
            "Guard.A" => Evo::GuardA, "Guard.B" => Evo::GuardB, "Herbalist.A" => Evo::HerbalistA, "Herbalist.B" => Evo::HerbalistB,
            "Stoker.A" => Evo::StokerA, "Stoker.B" => Evo::StokerB, "Brewer.A" => Evo::BrewerA, "Brewer.B" => Evo::BrewerB,
            "Skater.A" => Evo::SkaterA, "Skater.B" => Evo::SkaterB, "Drummer.B" => Evo::DrummerB, "Falconer.B" => Evo::FalconerB,
            "Mason.A" => Evo::MasonA, "Mason.B" => Evo::MasonB, "Brawler.A" => Evo::BrawlerA, "Tracker.A" => Evo::TrackerA,
            "Tracker.B" => Evo::TrackerB, "Acrobat.A" => Evo::AcrobatA, "Acrobat.B" => Evo::AcrobatB, "Beekeeper.A" => Evo::BeekeeperA,
            "Beekeeper.B" => Evo::BeekeeperB, "IceFisher.A" => Evo::IceFisherA, "IceFisher.B" => Evo::IceFisherB, "Baker.A" => Evo::BakerA,
            "Bellringer.A" => Evo::BellringerA, "Bellringer.B" => Evo::BellringerB, "Lancer.B" => Evo::LancerB, "Pyre.B" => Evo::PyreB,
            "Duelist.A" => Evo::DuelistA,
            _ => Evo::Other,
        }
    }
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Ambush { None, Damage, Mark }

/// The passive triggers heroes have (BattleEngine, "Passive triggers").
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Trigger { None, StartHasteTeam, StartShieldTeam, BreakBurnTarget }

/// One AutoUse.luau condition.
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Cond { Scored, AllyLow { row: u8, below: f64 }, EnemyActsNext(usize), EnemyCount(usize), EnemiesWith(With, usize) }
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum With { Burn, Poison, Mark, Chill, Shield, Rally, Regen, Debuff, Buff }

#[derive(Clone, Copy, Debug)]
pub struct Ability { pub id: Ab, pub cooldown: i32, pub value: f64, pub has_value: bool }
impl Ability {
    /// `ability.value or d`
    #[inline] pub fn value_or(&self, d: f64) -> f64 { if self.has_value { self.value } else { d } }
}

#[derive(Clone, Copy, Debug, Default)]
pub struct RowBuff { pub hp: Option<f64>, pub atk: Option<f64> }

#[derive(Clone, Debug)]
pub struct Def {
    pub name: String,
    pub is_hero: bool,
    pub rarity: u8, // interned rarity name ("Mythic" = MYTHIC)
    pub dps: bool,
    pub boss: bool, // isBoss(): def.boss, or id Boss / ClockBoss
    pub conductor: bool, // def.id == "Conductor" (Encore copies every ability but his)
    pub hp: f64, pub atk: f64, pub spd: f64,
    pub row_buff: [Option<RowBuff>; 4], // by row: 1 Front, 2 Mid, 3 Back
    pub evo: Evo,
    pub passive: Passive,
    pub value: f64, pub has_value: bool,
    pub team: f64,
    pub turns: f64, pub has_turns: bool,
    pub ambush: Ambush, pub ambush_value: f64,
    pub trigger: Trigger, pub trigger_value: f64, pub trigger_turns: i32,
    pub abilities: Vec<Ability>,
    pub overrides: Vec<String>, // evolved heroes: passive numbers their path sets itself
}
impl Def {
    #[inline] pub fn value_or(&self, d: f64) -> f64 { if self.has_value { self.value } else { d } }
}

pub const MYTHIC: u8 = 0;

/// Every number the rules use, by the names they have in the game code.
#[derive(Clone, Debug)]
pub struct Consts {
    // Effects
    pub burn_ticks: i32, pub pyre_burn_ticks: i32, pub flare_ticks: i32, pub burn_ratio: f64, pub poison_ratio: f64,
    pub poison_ticks: i32, pub poison_weaken: f64, pub regen_ratio: f64, pub regen_ticks: i32, pub chill_slow: f64,
    pub chill_ticks: i32, pub rally_bonus: f64, pub rally_ticks: i32, pub mark_bonus: f64, pub shield_reduction: f64,
    // BattleEngine.Tuning
    pub safety_limit: i32, pub guard_red: f64, pub protect: f64, pub bulwark: f64, pub front_shield: f64, pub taunt_turns: i32,
    pub mythic_clash: f64, pub boss_shield: f64, pub rule_shield: f64, pub rule_swift: f64, pub rule_healing: f64,
    pub rule_thorns: f64, pub rule_enrage: f64, pub rule_last_stand: f64, pub rule_back_shield: f64, pub rule_round_limit: i32,
    pub globe_turns: i32, pub keepsake_turns: i32,
    // Evolutions.Tuning
    pub bodyguard_self: f64, pub bodyguard_behind: f64, pub hold_line: f64, pub hold_line_shielded: f64, pub hunters_eye: f64,
    pub black_ice: f64, pub mortar: f64, pub cornerstone: f64, pub second_wind_at: f64, pub second_wind_heal: f64, pub tumble: f64,
    pub big_catch: f64, pub deep_freeze: f64, pub second_batch: f64, pub toll: f64, pub sanctuary: f64, pub encore_beat: i32,
    pub rally_ranks: f64, pub bastion_share: f64, pub phoenix: f64, pub lighthouse: f64, pub ember_glow: f64, pub elixir: f64,
    pub fortissimo_turns: i32, pub fortissimo_shield: f64, pub hourglass: i32, pub permafrost: i32, pub blizzard_extra: i32,
    pub riposte_turns: i32, pub riposte_value: f64,
}

/// Smart Auto weights, kept in the order Luau adds them up (see sim_export.luau).
#[derive(Clone, Debug)]
pub struct Weights { pub order: Vec<(W, f64)>, pub cost: f64 }
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum W { Damage, Kill, Heal, Shield, AllyLoss, Dots, Debuff, Buff, Control, Tempo, Cooldowns, Combo }

#[derive(Clone)]
pub struct Data {
    pub effects: HashMap<String, f64>,
    pub tuning: HashMap<String, f64>,
    pub evo_tuning: HashMap<String, f64>,
    pub defs: Vec<Def>,
    pub heroes: HashMap<String, usize>,
    pub enemies: HashMap<String, usize>,
    pub evolved: HashMap<String, usize>, // "Guard.A" -> def
    pub evo_index: HashMap<String, [Option<usize>; 2]>, // hero id -> its A and B paths
    pub rarities: Vec<String>,
    pub c: Consts,
    pub weights: Weights,
    pub raw_weights: HashMap<String, f64>,
    pub weight_order: Vec<String>,
    pub auto_use: Vec<(Ab, Cond)>, // abilities with a condition
    pub auto_bonus: f64,
    pub team_power: TeamPowerData,
}

#[derive(Deserialize, Clone, Debug)]
pub struct Foe {
    pub group: String,
    pub low: f64,
    pub high: f64,
    #[serde(rename = "Front", default, deserialize_with = "list")]
    pub front: Vec<String>,
    #[serde(rename = "Back", default, deserialize_with = "list")]
    pub back: Vec<String>,
}
#[derive(Deserialize, Clone, Debug)]
pub struct TeamPowerData { pub level: f64, pub steps: u32, pub foes: Vec<Foe> }

/// An empty Lua table has no JSON shape of its own: it can come out as [] or {}.
pub fn list<'de, D: serde::Deserializer<'de>>(d: D) -> Result<Vec<String>, D::Error> {
    let v = serde_json::Value::deserialize(d)?;
    Ok(match v {
        serde_json::Value::Array(a) => a.into_iter().map(|x| x.as_str().expect("unit id").to_string()).collect(),
        _ => Vec::new(),
    })
}

#[derive(Deserialize)]
struct RawAbility { id: String, cooldown: f64, value: f64, #[serde(rename = "hasValue")] has_value: bool }
#[derive(Deserialize)]
struct RawPassive {
    id: String, value: f64, #[serde(rename = "hasValue")] has_value: bool, team: f64, turns: f64,
    #[serde(rename = "hasTurns")] has_turns: bool, ambush: String, #[serde(rename = "ambushValue")] ambush_value: f64,
    trigger: String, #[serde(rename = "triggerValue")] trigger_value: f64, #[serde(rename = "triggerTurns")] trigger_turns: f64,
}
#[derive(Deserialize)]
struct RawBuff { hp: Option<f64>, atk: Option<f64> }
#[derive(Deserialize)]
struct RawUnit {
    id: String, kind: String, rarity: String, class: String, hp: f64, atk: f64, spd: f64,
    #[serde(rename = "rowBuff")] row_buff: serde_json::Value,
    boss: bool, evo: String, passive: RawPassive,
    #[serde(default, deserialize_with = "list")] overrides: Vec<String>,
    #[serde(deserialize_with = "abilities")] abilities: Vec<RawAbility>,
}
fn abilities<'de, D: serde::Deserializer<'de>>(d: D) -> Result<Vec<RawAbility>, D::Error> {
    let v = serde_json::Value::deserialize(d)?;
    Ok(match v {
        serde_json::Value::Array(a) => a.into_iter().map(|x| serde_json::from_value(x).expect("ability")).collect(),
        _ => Vec::new(),
    })
}
#[derive(Deserialize)]
struct RawCond { when: String, below: f64, row: String, #[serde(rename = "atLeast")] at_least: f64, effect: String }
impl RawCond {
    fn cond(&self) -> Cond {
        let n = self.at_least as usize;
        match self.when.as_str() {
            "scored" => Cond::Scored,
            "allyLow" => Cond::AllyLow { row: if self.row.is_empty() { 0 } else { row_rank(&self.row) as u8 }, below: self.below },
            "enemyActsNext" => Cond::EnemyActsNext(n),
            "enemyCount" => Cond::EnemyCount(n),
            "enemiesWith" => Cond::EnemiesWith(match self.effect.as_str() {
                "Burn" => With::Burn, "Poison" => With::Poison, "Mark" => With::Mark, "Chill" => With::Chill, "Shield" => With::Shield,
                "Rally" => With::Rally, "Regen" => With::Regen, "debuff" => With::Debuff, "buff" => With::Buff, x => panic!("unknown effect {x}"),
            }, n),
            x => panic!("unknown AutoUse condition {x}"),
        }
    }
}
#[derive(Deserialize)]
struct Raw {
    heroes: HashMap<String, RawUnit>,
    enemies: HashMap<String, RawUnit>,
    evolved: HashMap<String, RawUnit>,
    effects: HashMap<String, f64>,
    tuning: HashMap<String, f64>,
    #[serde(rename = "evoTuning")] evo_tuning: HashMap<String, f64>,
    weights: HashMap<String, f64>,
    #[serde(rename = "weightOrder")] weight_order: Vec<String>,
    #[serde(rename = "autoUse")] auto_use: HashMap<String, RawCond>,
    #[serde(rename = "autoUseBonus")] auto_bonus: f64,
    #[serde(rename = "teamPower")] team_power: TeamPowerData,
}

fn int(m: &HashMap<String, f64>, k: &str) -> i32 {
    let v = num(m, k);
    assert!(v == v.floor() && v.abs() < 1e9, "{k} = {v}: the Rust engine counts this in whole turns");
    v as i32
}
fn num(m: &HashMap<String, f64>, k: &str) -> f64 {
    *m.get(k).unwrap_or_else(|| panic!("missing number {k} in data.json: re-run the export, or the Rust engine needs updating"))
}

impl Consts {
    fn new(e: &HashMap<String, f64>, t: &HashMap<String, f64>, v: &HashMap<String, f64>) -> Consts {
        Consts {
            burn_ticks: int(e, "BURN_TICKS"), pyre_burn_ticks: int(e, "PYRE_ATTACK_BURN_TICKS"), flare_ticks: int(e, "FLARE_BURN_TICKS"),
            burn_ratio: num(e, "BURN_RATIO"), poison_ratio: num(e, "POISON_RATIO"), poison_ticks: int(e, "POISON_TICKS"),
            poison_weaken: num(e, "POISON_WEAKEN"), regen_ratio: num(e, "REGEN_RATIO"), regen_ticks: int(e, "REGEN_TICKS"),
            chill_slow: num(e, "CHILL_SLOW"), chill_ticks: int(e, "CHILL_TICKS"), rally_bonus: num(e, "RALLY_BONUS"),
            rally_ticks: int(e, "RALLY_TICKS"), mark_bonus: num(e, "MARK_BONUS"), shield_reduction: num(e, "SHIELD_REDUCTION"),
            safety_limit: int(t, "SAFETY_ROUND_LIMIT"), guard_red: num(t, "GUARD_DAMAGE_REDUCTION"), protect: num(t, "PROTECT_SHIELD_RATIO"),
            bulwark: num(t, "BULWARK_SHIELD_RATIO"), front_shield: num(t, "FRONT_SHIELD_RATIO"), taunt_turns: int(t, "TAUNT_TURNS"),
            mythic_clash: num(t, "MYTHIC_CLASH"), boss_shield: num(t, "BOSS_SHIELD"), rule_shield: num(t, "RULE_SHIELD_RATIO"),
            rule_swift: num(t, "RULE_SWIFT"), rule_healing: num(t, "RULE_HEALING"), rule_thorns: num(t, "RULE_THORNS"),
            rule_enrage: num(t, "RULE_ENRAGE"), rule_last_stand: num(t, "RULE_LAST_STAND"), rule_back_shield: num(t, "RULE_BACK_SHIELD_RATIO"),
            rule_round_limit: int(t, "RULE_ROUND_LIMIT"), globe_turns: int(t, "GLOBE_TURNS"), keepsake_turns: int(t, "KEEPSAKE_TURNS"),
            bodyguard_self: num(v, "BODYGUARD_SELF"), bodyguard_behind: num(v, "BODYGUARD_BEHIND"), hold_line: num(v, "HOLD_LINE"),
            hold_line_shielded: num(v, "HOLD_LINE_SHIELDED"), hunters_eye: num(v, "HUNTERS_EYE_MARK"), black_ice: num(v, "BLACK_ICE"),
            mortar: num(v, "MORTAR"), cornerstone: num(v, "CORNERSTONE"), second_wind_at: num(v, "SECOND_WIND_AT"),
            second_wind_heal: num(v, "SECOND_WIND_HEAL"), tumble: num(v, "TUMBLE"), big_catch: num(v, "BIG_CATCH"),
            deep_freeze: num(v, "DEEP_FREEZE"), second_batch: num(v, "SECOND_BATCH"), toll: num(v, "TOLL"), sanctuary: num(v, "SANCTUARY"),
            encore_beat: int(v, "ENCORE_BEAT_EVERY"), rally_ranks: num(v, "RALLY_RANKS_SHIELD"), bastion_share: num(v, "BASTION_SHARE"),
            phoenix: num(v, "PHOENIX_HEALTH"), lighthouse: num(v, "LIGHTHOUSE"), ember_glow: num(v, "EMBER_GLOW"), elixir: num(v, "ELIXIR"),
            fortissimo_turns: int(v, "FORTISSIMO_TURNS"), fortissimo_shield: num(v, "FORTISSIMO_SHIELD"), hourglass: int(v, "HOURGLASS"),
            permafrost: int(v, "PERMAFROST"), blizzard_extra: int(v, "BLIZZARD_EXTRA"), riposte_turns: int(v, "RIPOSTE_TURNS"),
            riposte_value: num(v, "RIPOSTE_VALUE"),
        }
    }
}

pub fn weights_from(raw: &HashMap<String, f64>, order: &[String]) -> Weights {
    let w = order.iter().map(|k| {
        let key = match k.as_str() {
            "damage" => W::Damage, "kill" => W::Kill, "heal" => W::Heal, "shield" => W::Shield, "allyLoss" => W::AllyLoss,
            "dots" => W::Dots, "debuff" => W::Debuff, "buff" => W::Buff, "control" => W::Control, "tempo" => W::Tempo,
            "cooldowns" => W::Cooldowns, "combo" => W::Combo, _ => panic!("unknown Smart Auto measure {k}"),
        };
        (key, raw.get(k).copied().unwrap_or(0.0)) // `w[key] or 0`
    }).collect();
    Weights { order: w, cost: raw.get("cost").copied().unwrap_or(0.0) }
}

impl Data {
    pub fn load(path: &str) -> Data {
        let text = std::fs::read_to_string(path).unwrap_or_else(|e| panic!("{path}: {e}. Run `lune run tests/lune/sim_export` first"));
        let raw: Raw = serde_json::from_str(&text).expect("data.json");
        let mut rarities = vec!["Mythic".to_string()];
        let mut defs = Vec::new();
        let mut table = |m: &HashMap<String, RawUnit>| -> HashMap<String, usize> {
            let mut keys: Vec<_> = m.keys().collect();
            keys.sort();
            let mut out = HashMap::new();
            for k in keys {
                let u = &m[k];
                let rarity = match rarities.iter().position(|r| *r == u.rarity) {
                    Some(i) => i as u8,
                    None => { rarities.push(u.rarity.clone()); (rarities.len() - 1) as u8 }
                };
                let mut row_buff = [None; 4];
                if let serde_json::Value::Object(o) = &u.row_buff {
                    for (row, b) in o {
                        let b: RawBuff = serde_json::from_value(b.clone()).expect("row buff");
                        row_buff[row_rank(row)] = Some(RowBuff { hp: b.hp, atk: b.atk });
                    }
                }
                let p = &u.passive;
                defs.push(Def {
                    name: u.id.clone(),
                    is_hero: u.kind == "hero",
                    rarity,
                    dps: u.class == "DPS",
                    boss: u.boss || u.id == "Boss" || u.id == "ClockBoss",
                    conductor: u.id == "Conductor",
                    hp: u.hp, atk: u.atk, spd: u.spd,
                    row_buff,
                    evo: Evo::parse(&u.evo),
                    passive: Passive::parse(&p.id),
                    value: p.value, has_value: p.has_value, team: p.team, turns: p.turns, has_turns: p.has_turns,
                    ambush: match p.ambush.as_str() {
                        "" => Ambush::None, "damage" => Ambush::Damage, "mark" => Ambush::Mark,
                        x => panic!("unknown ambush {x}"),
                    },
                    ambush_value: p.ambush_value,
                    trigger: match p.trigger.as_str() {
                        "" => Trigger::None, "battleStart Haste team" => Trigger::StartHasteTeam, "battleStart Shield team" => Trigger::StartShieldTeam,
                        "shieldBreak Burn target" => Trigger::BreakBurnTarget, x => panic!("unknown trigger {x}: the Rust engine needs this rule added"),
                    },
                    trigger_value: p.trigger_value, trigger_turns: p.trigger_turns as i32,
                    abilities: u.abilities.iter().map(|a| {
                        assert!(a.cooldown == a.cooldown.floor(), "cooldown of {} is not whole", a.id);
                        Ability { id: Ab::parse(&a.id), cooldown: a.cooldown as i32, value: a.value, has_value: a.has_value }
                    }).collect(),
                    overrides: u.overrides.clone(),
                });
                out.insert(k.clone(), defs.len() - 1);
            }
            out
        };
        let heroes = table(&raw.heroes);
        let enemies = table(&raw.enemies);
        let evolved = table(&raw.evolved);
        let mut evo_index: HashMap<String, [Option<usize>; 2]> = HashMap::new();
        for (path, &i) in &evolved {
            let (hero, key) = path.split_once('.').expect("path id");
            let k = match key { "A" => 0, "B" => 1, _ => continue };
            evo_index.entry(hero.to_string()).or_default()[k] = Some(i);
        }
        let c = Consts::new(&raw.effects, &raw.tuning, &raw.evo_tuning);
        let weights = weights_from(&raw.weights, &raw.weight_order);
        let auto_use = raw.auto_use.iter().map(|(id, c)| (Ab::parse(id), c.cond())).filter(|(_, c)| *c != Cond::Scored).collect();
        Data { auto_use, auto_bonus: raw.auto_bonus, defs, heroes, enemies, evolved, evo_index, rarities, c, weights, raw_weights: raw.weights, team_power: raw.team_power, effects: raw.effects, tuning: raw.tuning, evo_tuning: raw.evo_tuning, weight_order: raw.weight_order }
    }

    /// Evolutions.def(def, Evolutions.pathId(id, key)): the evolved hero, if that path exists.
    pub fn evolution(&self, id: &str, key: &str) -> Option<usize> {
        let k = match key { "A" => 0, "B" => 1, _ => return None };
        self.evo_index.get(id).and_then(|p| p[k])
    }

    pub fn hero(&self, id: &str) -> usize {
        *self.heroes.get(id).unwrap_or_else(|| panic!("Unknown unit {id}"))
    }
}

pub fn row_rank(row: &str) -> usize {
    match row { "Front" => 1, "Mid" => 2, "Back" => 3, _ => panic!("unknown row {row}") }
}

impl Data {
    /// Tries a number without changing the game, like TeamPower.set / fast.c: "HeroData.Pyre.hp", "HeroData.Lancer.abilities.1.value",
    /// "HeroData.Baker.passive.value", "Effects.BURN_RATIO", "Tuning.MYTHIC_CLASH", "Evolutions.TUMBLE", "SmartAuto.damage".
    /// A hero change reaches its evolved forms too, except passive numbers the path sets itself.
    pub fn set(&mut self, key: &str, v: f64) {
        let k: Vec<&str> = key.split('.').collect();
        match k[0] {
            "Effects" => { self.effects.insert(k[1].into(), v); }
            "Tuning" => { self.tuning.insert(k[1].into(), v); }
            "Evolutions" => { self.evo_tuning.insert(k[1].into(), v); }
            "SmartAuto" => { self.raw_weights.insert(k[1].into(), v); }
            "HeroData" => {
                let base = self.hero(k[1]);
                let name = self.defs[base].name.clone();
                let mut targets = vec![base];
                for (path, &i) in &self.evolved { if path.split('.').next() == Some(name.as_str()) { targets.push(i); } }
                for i in targets {
                    let d = &mut self.defs[i];
                    match (k.get(2).copied(), k.get(3).copied(), k.get(4).copied()) {
                        (Some("hp"), None, _) => d.hp = v,
                        (Some("atk"), None, _) => d.atk = v,
                        (Some("spd"), None, _) => d.spd = v,
                        (Some("abilities"), Some(n), Some(f)) => {
                            let a = &mut d.abilities[n.parse::<usize>().expect("ability number") - 1];
                            match f { "value" => { a.value = v; a.has_value = true; } "cooldown" => a.cooldown = v as i32, _ => panic!("bad key {key}") }
                        }
                        (Some("passive"), Some(f), None) => {
                            if d.overrides.iter().any(|o| o == f) { continue; }
                            match f {
                                "value" => { d.value = v; d.has_value = true; }
                                "team" => d.team = v,
                                "turns" => { d.turns = v; d.has_turns = true; }
                                "ambushValue" => d.ambush_value = v,
                                _ => panic!("bad key {key}"),
                            }
                        }
                        _ => panic!("bad key {key}"),
                    }
                }
            }
            _ => panic!("bad key {key}"),
        }
        self.c = Consts::new(&self.effects, &self.tuning, &self.evo_tuning);
        self.weights = weights_from(&self.raw_weights, &self.weight_order);
    }
}
