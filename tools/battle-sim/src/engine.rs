//! The fight rules: a line-by-line copy of src/shared/Combat/BattleEngine.luau, Evolutions.luau and
//! SmartAuto.luau. Function names, the order of every step and every rounding match the Lua, so a fight
//! plays out exactly the same (tests/lune/sim_trace.luau + check.py prove it turn by turn).
//! Lua loops over `self:aliveOn(...)` / `self:hittable(...)` walk a list made when the loop starts;
//! the copies here do the same (`alive_on` / `hittable` return a list first).
use crate::data::*;
use smallvec::SmallVec;

pub const P: u8 = 0;
pub const E: u8 = 1;
pub const FRONT: u8 = 1;
pub const MID: u8 = 2;
pub const BACK: u8 = 3;
pub type Id = u8;
pub type List = SmallVec<[Id; 16]>;

/// One Burn or Poison. Its damage is always a whole number (every rule floors it, at least 1), so it is
/// kept as an i32; `Dot::new` checks that it stays exact.
/// All Burns and Poisons of a battle live in one list (`Battle::dots`), each tagged with the unit that has
/// it, in the order they were given. A unit's own Burns are the BURN entries with its id, in list order,
/// which is the order of its Lua list. One list keeps units plain data, so copying a battle (Smart Auto
/// does it for every option) is a few block copies.
#[derive(Clone, Copy, Debug)]
pub struct Dot { dmg: i32, pub ticks: i16, pub src: Id, pub owner: Id, pub kind: u8 }
pub const BURN: u8 = 0;
pub const POISON: u8 = 1;
impl Dot {
    #[inline] pub fn new(owner: Id, kind: u8, dmg: f64, ticks: i32, src: Id) -> Dot {
        assert!(dmg == dmg.floor() && dmg.abs() < 2147483647.0 && ticks.abs() < 32767, "Burn/Poison {dmg} x{ticks} does not fit");
        Dot { dmg: dmg as i32, ticks: ticks as i16, src, owner, kind }
    }
    #[inline] pub fn dmg(&self) -> f64 { self.dmg as f64 }
}

#[derive(Debug, Clone, Copy)]
pub struct Unit<'a> {
    pub def: &'a Def,
    pub side: u8,
    pub owner: u8,
    pub row: u8,
    pub slot: i32,
    pub max_hp: f64,
    pub hp: f64,
    pub atk: f64,
    pub spd: f64,
    pub shield: f64,
    pub n: [u16; 2], // how many Burns / Poisons it has (entries in Battle::dots)
    pub gen: [u32; 2], // goes up whenever its Burn / Poison list is replaced by a new one (Lua compares tables by identity)
    pub regen: Option<(i32, Id)>, // ticks, source
    pub chill: i32,
    pub frozen: bool,
    pub skipped_last: bool,
    pub rally: i32,
    pub haste: i32,
    pub haste_share: f64,
    pub counter_turn: i32,
    pub extra_round: i32,
    pub undo_used: bool,
    pub marked: bool,
    pub mark_src: Option<Id>,
    pub chill_src: Option<Id>,
    pub shield_src: Option<Id>,
    pub trapped: i32,
    pub trap_src: Option<Id>,
    pub rescued: bool,
    pub taunt: i32,
    pub cds: [i32; 4], // cooldowns; the first `ncd` are used
    pub ncd: u8,
    pub alive: bool,
    pub turns: i32,
    pub acted_round: i32,
    // evoState
    pub tumble_round: Option<i32>,
    pub phoenix_used: bool,
    pub second_wind: bool,
    pub deep_freeze: Option<i32>,
    pub bastion_end: Option<i32>,
    pub riposte_end: Option<i32>,
}

impl<'a> Unit<'a> {
    #[inline] fn evo(&self) -> Evo { self.def.evo }
    #[inline] fn below_half(&self) -> bool { self.hp < self.max_hp * 0.5 }
    #[inline] pub fn burning(&self) -> bool { self.n[0] > 0 }
    #[inline] pub fn poisoned(&self) -> bool { self.n[1] > 0 }
    #[inline] pub fn bad(&self) -> i32 {
        self.burning() as i32 + self.poisoned() as i32 + self.marked as i32 + (self.chill > 0) as i32 + self.frozen as i32
    }
    #[inline] fn buffs(&self) -> i32 { (self.shield > 0.0) as i32 + (self.rally > 0) as i32 + self.regen.is_some() as i32 }
    #[inline] pub fn cds(&self) -> &[i32] { &self.cds[..self.ncd as usize] }
    #[inline] pub fn cds_mut(&mut self) -> &mut [i32] { &mut self.cds[..self.ncd as usize] }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind { Attack, Ability, Burn, Poison, Thorns }

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Outcome { Win, Lose, Draw }

#[derive(Clone, Copy, Debug, Default)]
pub struct Pvp { pub round_limit: Option<i32>, pub sudden_death_round: Option<f64>, pub sudden_death_step: Option<f64>, pub limit_draw: bool }

// Tower floor rules, as bits.
pub mod rule {
    pub const SHIELDED: u32 = 1; pub const CHILLED: u32 = 2; pub const HALF_HEALING: u32 = 4; pub const RALLIED: u32 = 8;
    pub const SWIFT: u32 = 16; pub const THORNS: u32 = 32; pub const ENRAGE: u32 = 64; pub const RIFT_SURGE: u32 = 128;
    pub const LAST_STAND: u32 = 256; pub const REGROWTH: u32 = 512; pub const GUARDED_BACK: u32 = 1024; pub const FLIPPED: u32 = 2048;
    pub const COOLDOWNS: u32 = 4096; pub const EXPOSED: u32 = 8192; pub const SHORT_FUSE: u32 = 16384;
    pub const BURN_PROOF: u32 = 32768; pub const POISON_PROOF: u32 = 65536; pub const CHILL_PROOF: u32 = 131072;
    pub fn parse(s: &str) -> u32 {
        match s {
            "Shielded" => SHIELDED, "Chilled" => CHILLED, "HalfHealing" => HALF_HEALING, "Rallied" => RALLIED, "Swift" => SWIFT,
            "Thorns" => THORNS, "Enrage" => ENRAGE, "RiftSurge" => RIFT_SURGE, "LastStand" => LAST_STAND, "Regrowth" => REGROWTH,
            "GuardedBack" => GUARDED_BACK, "Flipped" => FLIPPED, "Cooldowns" => COOLDOWNS, "Exposed" => EXPOSED,
            "ShortFuse" => SHORT_FUSE, "BurnProof" => BURN_PROOF, "PoisonProof" => POISON_PROOF, "ChillProof" => CHILL_PROOF,
            _ => 0, // rules the fight code never checks (Humble, Sealed, ...) change only who may enter
        }
    }
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Effect { Burn, Poison, Chill }

pub struct Battle<'a> {
    pub d: &'a Data,
    pub c: &'a Consts,
    pub units: Vec<Unit<'a>>,
    pub dots: Vec<Dot>,
    pub queue: SmallVec<[Id; 48]>,
    pub turn: i32,
    pub round: i32,
    pub current: Option<Id>,
    pub result: Option<Outcome>,
    pub started: bool,
    pub last_ability: [Option<Ability>; 2],
    pub heal_scale: f64,
    pub rules: u32,
    pub extra_turns: i32,
    pub round_limit: i32,
    pub last_stand_done: bool,
    pub all_rarities: [bool; 2],
    pub pvp: Option<Pvp>,
    pub using_ability: Option<Ab>,
    pub no_rescue: Option<Id>,
    pub tie_first: u8,
    pub smart_auto: bool,
    pub weights: Option<&'a Weights>, // battle.smartWeights (nil = SmartAuto.WEIGHTS)
    pub combos: u32, // "combo" events since the counter was last cleared (all Smart Auto reads)
    pub any_bastion: bool, // shortcuts: skip checks that can't apply in this battle
    pub any_bodyguard: bool,
    pub snow: [i32; 2], // Chills since the last blizzard, per side
    pub broken: SmallVec<[(Id, Id); 4]>, // Shields an enemy's hit broke during this step: (unit, who broke it)
    pub live: [u64; 2], // bit i = unit i is alive, per side (kept in step with Unit::alive)
}

impl<'a> Clone for Battle<'a> {
    fn clone(&self) -> Self {
        let mut b = self.empty();
        b.clone_from(self);
        b
    }
    /// Copies another battle into this one, reusing this one's memory (Smart Auto does this for every option).
    fn clone_from(&mut self, s: &Self) {
        self.units.clone_from(&s.units);
        self.dots.clone_from(&s.dots);
        self.queue.clone_from(&s.queue);
        self.d = s.d; self.c = s.c; self.turn = s.turn; self.round = s.round; self.current = s.current; self.result = s.result;
        self.started = s.started; self.last_ability = s.last_ability; self.heal_scale = s.heal_scale; self.rules = s.rules;
        self.extra_turns = s.extra_turns; self.round_limit = s.round_limit; self.last_stand_done = s.last_stand_done;
        self.all_rarities = s.all_rarities; self.pvp = s.pvp; self.using_ability = s.using_ability; self.no_rescue = s.no_rescue;
        self.tie_first = s.tie_first; self.smart_auto = s.smart_auto; self.weights = s.weights; self.combos = s.combos;
        self.any_bastion = s.any_bastion; self.any_bodyguard = s.any_bodyguard; self.live = s.live;
        self.snow = s.snow; self.broken.clone_from(&s.broken);
    }
}
impl<'a> Battle<'a> {
    fn empty(&self) -> Battle<'a> {
        Battle {
            d: self.d, c: self.c, units: Vec::with_capacity(24), dots: Vec::with_capacity(64), queue: SmallVec::new(), turn: 0, round: 0, current: None, result: None,
            started: false, last_ability: [None, None], heal_scale: 1.0, rules: 0, extra_turns: 0, round_limit: 0,
            last_stand_done: false, all_rarities: [false, false], pvp: None, using_ability: None, no_rescue: None, tie_first: 0,
            smart_auto: true, weights: None, combos: 0, any_bastion: false, any_bodyguard: false, snow: [0, 0], broken: SmallVec::new(), live: [0, 0],
        }
    }
}

/// A team layout: unit ids by row (Front, Mid, Back).
#[derive(Clone, Debug, Default)]
pub struct Layout { pub rows: [Vec<String>; 3] }

/// BattleEngine.new options. Multipliers are looked up by unit id (`heroMult[id] or 1`).
#[derive(Clone, Debug, Default)]
pub struct Options {
    pub pvp: Option<Pvp>,
    pub enemy_mult: Option<Vec<(String, f64)>>,
    pub hero_mult: Vec<(String, f64)>,
    /// What a hero id missing from hero_mult / enemy_mult gets: None = 1 (the game's `or 1`). TeamPower
    /// lists every hero at the same level, which is the same as setting these.
    pub hero_mult_all: Option<f64>,
    pub enemy_mult_all: Option<f64>,
    /// Same for evolutions: a path key for every hero not listed.
    pub hero_evo_all: Option<&'static str>,
    pub enemy_evo_all: Option<&'static str>,
    pub partner_team: Option<Layout>,
    pub partner_mult: Vec<(String, f64)>,
    pub enemy_scale: Option<f64>,
    pub enemy_hp_scale: Option<f64>,
    pub enemy_hero_mult: Option<f64>,
    pub rules: Vec<String>,
    pub tie_first: u8,
    pub hero_evo: Vec<(String, String)>,
    pub partner_evo: Vec<(String, String)>,
    pub enemy_evo: Vec<(String, String)>,
}

fn lookup<'s, T>(list: &'s [(String, T)], id: &str) -> Option<&'s T> {
    list.iter().find(|(k, _)| k == id).map(|(_, v)| v)
}

#[inline] fn other(side: u8) -> u8 { 1 - side }
#[inline] fn floor(x: f64) -> f64 { x.floor() }

/// Luau's table.sort (VM/src/ltablib.cpp sort_rec), so lists with equal keys end up in the same order.
pub fn luau_sort<T: Copy>(a: &mut [T], less: &mut impl FnMut(T, T) -> bool) {
    let n = a.len();
    if n > 0 { sort_rec(a, 0, n as isize - 1, n as isize, less); }
}
fn sort_rec<T: Copy>(a: &mut [T], mut l: isize, mut u: isize, mut limit: isize, less: &mut impl FnMut(T, T) -> bool) {
    while l < u {
        if limit == 0 { sort_heap(a, l, u, less); return; }
        if less(a[u as usize], a[l as usize]) { a.swap(u as usize, l as usize); }
        if u - l == 1 { break; }
        let m = l + ((u - l) >> 1);
        if less(a[m as usize], a[l as usize]) { a.swap(m as usize, l as usize); }
        else if less(a[u as usize], a[m as usize]) { a.swap(m as usize, u as usize); }
        if u - l == 2 { break; }
        let p = u - 1;
        a.swap(m as usize, (u - 1) as usize);
        let mut i = l;
        let mut j = u - 1;
        loop {
            loop { i += 1; if !less(a[i as usize], a[p as usize]) { break; } assert!(i < u, "invalid order function for sorting"); }
            loop { j -= 1; if !less(a[p as usize], a[j as usize]) { break; } assert!(j > l, "invalid order function for sorting"); }
            if j < i { break; }
            a.swap(i as usize, j as usize);
        }
        a.swap(p as usize, i as usize);
        limit = (limit >> 1) + (limit >> 2);
        if i - l < u - i { sort_rec(a, l, i - 1, limit, less); l = i + 1; }
        else { sort_rec(a, i + 1, u, limit, less); u = i - 1; }
    }
}
fn sort_siftheap<T: Copy>(a: &mut [T], l: isize, u: isize, less: &mut impl FnMut(T, T) -> bool, mut root: isize) {
    let count = u - l + 1;
    while root * 2 + 2 < count {
        let left = root * 2 + 1; let right = root * 2 + 2;
        let mut next = root;
        next = if less(a[(l + next) as usize], a[(l + left) as usize]) { left } else { next };
        next = if less(a[(l + next) as usize], a[(l + right) as usize]) { right } else { next };
        if next == root { break; }
        a.swap((l + root) as usize, (l + next) as usize);
        root = next;
    }
    let lastleft = root * 2 + 1;
    if lastleft == count - 1 && less(a[(l + root) as usize], a[(l + lastleft) as usize]) { a.swap((l + root) as usize, (l + lastleft) as usize); }
}
fn sort_heap<T: Copy>(a: &mut [T], l: isize, u: isize, less: &mut impl FnMut(T, T) -> bool) {
    let count = u - l + 1;
    let mut i = count / 2 - 1;
    while i >= 0 { sort_siftheap(a, l, u, less, i); i -= 1; }
    let mut i = count - 1;
    while i > 0 { a.swap(l as usize, (l + i) as usize); sort_siftheap(a, l, l + i - 1, less, 0); i -= 1; }
}

impl<'a> Battle<'a> {
    // ---- setup ---------------------------------------------------------------------------------

    fn make_unit(def: &'a Def, side: u8, row: u8, slot: i32, owner: u8) -> Unit<'a> {
        let mut max_hp = def.hp;
        let mut atk = def.atk;
        if let Some(buff) = def.row_buff[row as usize] {
            if let Some(h) = buff.hp { max_hp = floor(max_hp * (1.0 + h)); }
            if let Some(a) = buff.atk { atk = floor(atk * (1.0 + a)); }
        }
        Unit {
            def, side, owner, row, slot, max_hp, hp: max_hp, atk, spd: def.spd, shield: 0.0,
            n: [0, 0], gen: [0, 0], regen: None, chill: 0, frozen: false,
            skipped_last: false, rally: 0, haste: 0, haste_share: 0.0, counter_turn: -1, extra_round: 0, undo_used: false, marked: false, mark_src: None,
            chill_src: None, shield_src: None, trapped: 0, trap_src: None, rescued: false, taunt: 0,
            cds: [0; 4], ncd: { assert!(def.abilities.len() <= 4, "more than 4 abilities"); def.abilities.len() as u8 }, alive: true, turns: 0, acted_round: 0,
            tumble_round: None, phoenix_used: false, second_wind: false, deep_freeze: None, bastion_end: None, riposte_end: None,
        }
    }

    pub fn new(d: &'a Data, team: &Layout, enemies: &Layout, opts: &Options) -> Battle<'a> {
        let c = &d.c;
        let mut b = Battle {
            d, c, units: Vec::with_capacity(24), dots: Vec::with_capacity(64), queue: SmallVec::new(), turn: 0, round: 0, current: None, result: None,
            started: false, last_ability: [None, None], heal_scale: 1.0, rules: 0, extra_turns: 0,
            round_limit: c.safety_limit, last_stand_done: false, all_rarities: [false, false], pvp: opts.pvp,
            using_ability: None, no_rescue: None, tie_first: opts.tie_first, smart_auto: true, weights: None, combos: 0,
            any_bastion: false, any_bodyguard: false, snow: [0, 0], broken: SmallVec::new(), live: [0, 0],
        };
        let mut row_used = [[0i32; 4]; 2];
        // which table a unit id comes from: 0 heroes, 1 enemies, 2 enemies then heroes (Duo Tower groups)
        let mut add = |b: &mut Battle<'a>, layout: &Layout, side: u8, defs: u8, mult_for: &dyn Fn(&str, bool) -> (f64, f64), owner: u8, evo: Option<(&[(String, String)], Option<&'static str>)>| {
            for (r, ids) in layout.rows.iter().enumerate() {
                let row = r as u8 + 1;
                for id in ids {
                    let (mut di, is_creature) = match defs {
                        0 => (d.hero(id), false),
                        1 => (*d.enemies.get(id).unwrap_or_else(|| panic!("Unknown unit {id}")), true),
                        _ => match d.enemies.get(id) { Some(&i) => (i, true), None => (d.hero(id), false) },
                    };
                    if let Some((evo, all)) = evo {
                        let key = lookup(evo, id).map(|k| k.as_str()).or(if is_creature { None } else { all });
                        if let Some(key) = key {
                            if let Some(e) = d.evolution(id, key) {
                                if d.defs[e].name == d.defs[di].name { di = e; } // Evolutions.def: path.hero == def.id
                            }
                        }
                    }
                    row_used[side as usize][row as usize] += 1;
                    let mut unit = Battle::make_unit(&d.defs[di], side, row, row_used[side as usize][row as usize], owner);
                    let (mult, hp_mult) = mult_for(id, is_creature);
                    if mult != 1.0 || hp_mult != 1.0 {
                        unit.max_hp = floor(unit.max_hp * hp_mult);
                        unit.hp = unit.max_hp;
                        unit.atk = floor(unit.atk * mult);
                    }
                    b.units.push(unit);
                }
            }
        };
        let hero_mult = |id: &str, _: bool| { let m = *lookup(&opts.hero_mult, id).unwrap_or(&opts.hero_mult_all.unwrap_or(1.0)); (m, m) };
        add(&mut b, team, P, 0, &hero_mult, 1, Some((&opts.hero_evo, opts.hero_evo_all)));
        if let Some(partner) = &opts.partner_team {
            let pm = |id: &str, _: bool| { let m = *lookup(&opts.partner_mult, id).unwrap_or(&1.0); (m, m) };
            add(&mut b, partner, P, 0, &pm, 2, Some((&opts.partner_evo, None)));
        }
        let enemy_scale = opts.enemy_scale.unwrap_or(1.0);
        let enemy_hp_scale = opts.enemy_hp_scale.unwrap_or(enemy_scale);
        if let Some(pvp) = opts.pvp {
            let empty = Vec::new();
            let em = opts.enemy_mult.as_ref().unwrap_or(&empty);
            let f = |id: &str, _: bool| { let m = *lookup(em, id).unwrap_or(&opts.enemy_mult_all.unwrap_or(1.0)); (m, m) };
            add(&mut b, enemies, E, 0, &f, 1, Some((&opts.enemy_evo, opts.enemy_evo_all)));
            b.round_limit = pvp.round_limit.unwrap_or(c.safety_limit);
        } else if let Some(hero_scale) = opts.enemy_hero_mult {
            let f = |_: &str, creature: bool| if creature { (enemy_scale, enemy_hp_scale) } else { (hero_scale, hero_scale) };
            add(&mut b, enemies, E, 2, &f, 1, Some((&opts.enemy_evo, opts.enemy_evo_all)));
        } else {
            let f = |_: &str, _: bool| (enemy_scale, enemy_hp_scale);
            add(&mut b, enemies, E, 1, &f, 1, None);
        }
        // Rift Clash
        let n = b.units.len();
        for i in 0..n {
            let mut rarities: SmallVec<[u8; 8]> = SmallVec::new();
            let mut others = 0.0;
            for j in 0..n {
                let ally = &b.units[j];
                if ally.side == b.units[i].side {
                    if !rarities.contains(&ally.def.rarity) { rarities.push(ally.def.rarity); }
                    if j != i && ally.owner == b.units[i].owner && ally.def.rarity == MYTHIC { others += 1.0; }
                }
            }
            let u = &mut b.units[i];
            if u.def.rarity == MYTHIC && others > 0.0 {
                u.atk = floor(u.atk * (1.0 - c.mythic_clash * others));
                u.max_hp = floor(u.max_hp * (1.0 - c.mythic_clash * others));
                u.hp = u.max_hp;
            }
            b.all_rarities[u.side as usize] = rarities.len() == 5;
        }
        if !opts.rules.is_empty() {
            b.apply_rules(&opts.rules);
        }
        b.any_bodyguard = b.units.iter().any(|u| u.def.evo == Evo::GuardA);
        assert!(b.units.len() <= 64, "more than 64 units");
        for (i, u) in b.units.iter().enumerate() { if u.alive { b.live[u.side as usize] |= 1u64 << i; } }
        b
    }

    /// The same battle as `new` would make with every unit on `side` scaled by `mult` (attack and health,
    /// as enemyScale / enemyMult do), for a battle that hasn't started and has no floor rules. TeamPower
    /// builds each pairing once and rescales it for every step of its search instead of building it again.
    pub fn rescale_side(&mut self, side: u8, mult: f64) {
        assert!(!self.started && self.rules == 0, "rescale_side needs a fresh battle without rules");
        let n = self.units.len();
        for i in 0..n {
            if self.units[i].side != side { continue; }
            let base = Battle::make_unit(self.units[i].def, side, self.units[i].row, self.units[i].slot, self.units[i].owner);
            let (mut max_hp, mut atk) = (base.max_hp, base.atk);
            if mult != 1.0 { max_hp = floor(max_hp * mult); atk = floor(atk * mult); }
            let u = &self.units[i];
            if u.def.rarity == MYTHIC {
                let others = (0..n).filter(|&j| j != i && self.units[j].side == side && self.units[j].owner == u.owner && self.units[j].def.rarity == MYTHIC).count() as f64;
                if others > 0.0 {
                    atk = floor(atk * (1.0 - self.c.mythic_clash * others));
                    max_hp = floor(max_hp * (1.0 - self.c.mythic_clash * others));
                }
            }
            let u = &mut self.units[i];
            u.max_hp = max_hp;
            u.hp = max_hp;
            u.atk = atk;
        }
    }

    fn apply_rules(&mut self, rules: &[String]) {
        for r in rules { self.rules |= rule::parse(r); }
        let c = self.c;
        if self.has(rule::RIFT_SURGE) { self.extra_turns = 1; }
        if self.has(rule::HALF_HEALING) { self.heal_scale = c.rule_healing; }
        if self.has(rule::SHORT_FUSE) { self.round_limit = c.rule_round_limit; }
        let (extra, rules) = (self.extra_turns, self.rules);
        for u in self.units.iter_mut() {
            if u.side == P {
                if rules & rule::CHILLED != 0 { u.chill = c.chill_ticks + extra; }
                if rules & rule::COOLDOWNS != 0 { for (i, a) in u.def.abilities.iter().enumerate() { u.cds_mut()[i] = a.cooldown; } }
                if rules & rule::EXPOSED != 0 && u.row == BACK { u.marked = true; }
            } else {
                if rules & rule::SHIELDED != 0 { u.shield = floor(u.max_hp * c.rule_shield); }
                if rules & rule::GUARDED_BACK != 0 && u.row == BACK { u.shield = floor(u.max_hp * c.rule_back_shield); }
                if rules & rule::RALLIED != 0 { u.rally = c.rally_ticks + extra; }
                if rules & rule::REGROWTH != 0 { u.regen = Some((c.regen_ticks + extra, 0)); }
                if rules & rule::SWIFT != 0 { u.spd *= 1.0 + c.rule_swift; }
            }
        }
        if rules & rule::REGROWTH != 0 {
            // the source of each Regen is the unit itself
            for i in 0..self.units.len() { if self.units[i].side == E { self.units[i].regen = Some((self.units[i].regen.unwrap().0, i as Id)); } }
        }
    }

    #[inline] fn has(&self, r: u32) -> bool { self.rules & r != 0 }

    // ---- helpers -------------------------------------------------------------------------------

    #[inline] fn speed_of(&self, i: Id) -> f64 { 
        let u = &self.units[i as usize];
        let spd = if u.haste > 0 { u.spd * (1.0 + u.haste_share) } else { u.spd };
        if u.chill > 0 { spd * (1.0 - self.c.chill_slow) } else { spd }
    }

    fn speed_order(&self, a: Id, b: Id, tie_first: u8) -> bool {
        let (sa, sb) = (self.speed_of(a), self.speed_of(b));
        if sa != sb { return sa > sb; }
        let (x, y) = (&self.units[a as usize], &self.units[b as usize]);
        if x.side != y.side { return x.side == tie_first; }
        if x.row != y.row { return x.row < y.row; }
        x.slot < y.slot
    }

    pub fn alive_on(&self, side: u8) -> List {
        let mut l = List::new();
        let mut m = self.live[side as usize];
        while m != 0 { l.push(m.trailing_zeros() as Id); m &= m - 1; }
        l
    }
    #[inline] fn count_alive(&self, side: u8) -> usize { self.live[side as usize].count_ones() as usize }
    pub fn hittable(&self, side: u8) -> List {
        let mut l = List::new();
        let mut m = self.live[side as usize];
        while m != 0 { let i = m.trailing_zeros() as usize; m &= m - 1; if self.units[i].trapped <= 0 { l.push(i as Id); } }
        l
    }

    fn team_bonus(&self, side: u8, p: Passive) -> f64 {
        let mut best = 0.0f64;
        let mut m = self.live[side as usize];
        while m != 0 { let u = &self.units[m.trailing_zeros() as usize]; m &= m - 1; if u.def.passive == p { best = best.max(u.def.team); } }
        best
    }
    /// The bigger of the Alchemist's and the Herbalist's bonus against Poisoned enemies.
    fn poisoned_bonus(&self, side: u8) -> f64 {
        let mut best = 0.0f64;
        for i in self.alive_on(side) { let d = self.units[i as usize].def; if matches!(d.passive, Passive::PoisonOnAttack | Passive::RegenOnAttack) { best = best.max(d.value_or(0.0)); } }
        best
    }
    fn first_with(&self, side: u8, p: Passive) -> Option<Id> {
        self.alive_on(side).into_iter().find(|&i| self.units[i as usize].def.passive == p)
    }
    fn globe_up(&self, side: u8) -> bool { self.alive_on(other(side)).iter().any(|&f| self.units[f as usize].trapped > 0) }

    fn least_health(&self, l: &[Id]) -> Option<Id> {
        let mut best: Option<Id> = None;
        for &i in l { if best.map_or(true, |b| self.units[i as usize].hp < self.units[b as usize].hp) { best = Some(i); } }
        best
    }
    fn highest_attack(&self, l: &[Id], except: Option<Id>) -> Option<Id> {
        let mut best: Option<Id> = None;
        for &i in l { if Some(i) != except && best.map_or(true, |b| self.units[i as usize].atk > self.units[b as usize].atk) { best = Some(i); } }
        best
    }
    fn best_attacker(&self, l: &[Id], except: Option<Id>) -> Option<Id> {
        let dps: List = l.iter().copied().filter(|&i| Some(i) != except && self.units[i as usize].def.dps).collect();
        self.highest_attack(if !dps.is_empty() { &dps } else { l }, except)
    }
    fn most_effects(&self, l: &[Id]) -> Option<Id> {
        let mut best: Option<Id> = None;
        for &i in l {
            let c = self.units[i as usize].bad();
            if c > 0 && best.map_or(true, |b| c > self.units[b as usize].bad()) { best = Some(i); }
        }
        best
    }
    fn weakest(&self, l: &[Id]) -> Option<Id> {
        let mut best: Option<Id> = None;
        for &i in l {
            let u = &self.units[i as usize];
            if best.map_or(true, |b| { let v = &self.units[b as usize]; (u.hp / u.max_hp) < (v.hp / v.max_hp) }) { best = Some(i); }
        }
        best
    }

    fn check_rules(&mut self) {
        // Enrage only announces here; the extra damage is checked in hit().
        if self.has(rule::LAST_STAND) && !self.last_stand_done {
            let enemies = self.alive_on(E);
            if enemies.len() == 1 {
                self.last_stand_done = true;
                self.units[enemies[0] as usize].atk *= self.c.rule_last_stand;
            }
        }
    }

    fn immune(&self, t: Id, effect: Effect) -> bool {
        if self.units[t as usize].side != E { return false; }
        let r = match effect { Effect::Burn => rule::BURN_PROOF, Effect::Poison => rule::POISON_PROOF, Effect::Chill => rule::CHILL_PROOF };
        self.has(r)
    }

    pub fn pick_target(&self, side: u8, attacker: Option<Id>) -> Option<Id> {
        let l = self.hittable(side);
        for &i in &l { if self.units[i as usize].taunt > 0 { return Some(i); } }
        let passive = attacker.map(|a| self.units[a as usize].def.passive);
        if passive == Some(Passive::HuntWeakest) {
            return self.least_health(&l);
        } else if passive == Some(Passive::JumpToBack) {
            for &i in &l { if self.units[i as usize].row == BACK { return Some(i); } }
        }
        let first_row = if self.has(rule::FLIPPED) && side == P { BACK } else { FRONT };
        let mut best: Option<Id> = None;
        for &i in &l {
            match best {
                None => best = Some(i),
                Some(b) => {
                    let (u, v) = (&self.units[i as usize], &self.units[b as usize]);
                    let ru = if u.row == first_row { 0 } else { u.row };
                    let rb = if v.row == first_row { 0 } else { v.row };
                    if ru < rb || (ru == rb && u.slot < v.slot) { best = Some(i); }
                }
            }
        }
        best
    }

    pub fn ready_abilities(&self, ui: Id) -> SmallVec<[usize; 4]> {
        let u = &self.units[ui as usize];
        let mut ready = SmallVec::new();
        for (i, &cd) in u.cds().iter().enumerate() {
            let id = u.def.abilities[i].id;
            let blocked = match id {
                Ab::Bulwark | Ab::IceArmor => u.shield > 0.0,
                Ab::Encore => match self.last_ability[u.side as usize] {
                    None => true,
                    Some(last) => ((last.id == Ab::Bulwark || last.id == Ab::IceArmor) && u.shield > 0.0) || (last.id == Ab::Snowglobe && self.globe_up(u.side)),
                },
                Ab::PullStrings => self.hittable(other(u.side)).len() < 2,
                Ab::Catalyst => self.hittable(other(u.side)).iter().all(|&f| !self.units[f as usize].poisoned()),
                Ab::Tangle => { let foes = self.alive_on(other(u.side)); foes.len() < 2 || self.most_effects(&foes).is_none() }
                Ab::Rewind => {
                    let mut blocked = true;
                    for a in self.alive_on(u.side) {
                        for &left in self.units[a as usize].cds() { blocked = blocked && (a == ui || left <= 0); }
                    }
                    blocked
                }
                Ab::TimeBreak => !(u.shield > 0.0 && u.turns > 1 && u.turns % 3 == 1),
                Ab::Mend => self.alive_on(u.side).iter().all(|&a| self.units[a as usize].hp >= self.units[a as usize].max_hp),
                Ab::FastForward => self.count_alive(u.side) < 2,
                Ab::Snowglobe => self.hittable(other(u.side)).is_empty() || self.globe_up(u.side),
                Ab::Keepsake => self.hittable(u.side).iter().all(|&a| self.units[a as usize].hp >= self.units[a as usize].max_hp),
                x if x.is_evo() => self.evo_blocked(ui, x),
                _ => false,
            };
            if cd <= 0 && !blocked { ready.push(i + 1); }
        }
        ready
    }

    // ---- damage --------------------------------------------------------------------------------

    pub fn heal(&mut self, t: Id, amount: f64, _src: Id) {
        if !self.units[t as usize].alive { return; }
        let amount = floor(amount * self.heal_scale);
        let before = self.units[t as usize].hp;
        { let u = &mut self.units[t as usize]; u.hp = u.max_hp.min(u.hp + amount); }
        let extra = before + amount - self.units[t as usize].max_hp;
        if extra > 0.0 {
            let side = self.units[t as usize].side;
            for a in self.alive_on(side) {
                if self.units[a as usize].def.passive == Passive::OverhealToShield {
                    let (max_hp, shield) = (self.units[t as usize].max_hp, self.units[t as usize].shield);
                    let cap = floor(max_hp * self.units[a as usize].def.value_or(0.0));
                    if shield < cap { self.add_shield(t, cap.min(shield + extra), a); }
                    break;
                }
            }
        }
    }

    fn sudden_death_bonus(&self) -> f64 {
        match self.pvp {
            Some(p) => match p.sudden_death_round {
                Some(r) if self.round as f64 >= r => (self.round as f64 - r + 1.0) * p.sudden_death_step.unwrap_or(0.0),
                _ => 0.0,
            },
            None => 0.0,
        }
    }

    pub fn apply_damage(&mut self, target: Id, amount: f64, src: Id, kind: Kind) {
        let mut amount = amount;
        let bonus = self.sudden_death_bonus();
        if bonus > 0.0 { amount = floor(amount * (1.0 + bonus)); }
        let (target, a2) = self.evo_redirect(target, amount, kind);
        amount = a2;
        let t = target as usize;
        let guard = if self.units[t].def.passive == Passive::DamageReduction { self.units[t].def.value_or(self.c.guard_red) } else { 0.0 };
        let reduction = self.evo_damage_reduction(target, guard, kind);
        if reduction > 0.0 {
            amount = floor(amount * (1.0 - reduction));
        }
        let sr = self.c.shield_reduction;
        let mut broke = false;
        {
            let u = &mut self.units[t];
            if u.shield > 0.0 {
                let absorbed = u.shield.min(floor(amount * sr));
                u.shield -= absorbed;
                amount -= absorbed;
                broke = u.shield <= 0.0;
            }
            if kind == Kind::Thorns { amount = amount.min(u.hp - 1.0); }
            u.hp = (u.hp - amount).max(0.0);
        }
        if broke && matches!(kind, Kind::Attack | Kind::Ability) && self.units[src as usize].side != self.units[t].side { self.broken.push((target, src)); }
        if self.units[t].hp <= 0.0 {
            let rescuable = self.no_rescue != Some(target);
            if rescuable && self.evo_on_lethal(target) { return; }
            let side = self.units[t].side;
            for a in self.alive_on(side) {
                let ally = &self.units[a as usize];
                if a != target && ally.def.passive == Passive::UndoDefeat && !ally.undo_used && rescuable {
                    let v = ally.def.value_or(0.0);
                    self.units[a as usize].undo_used = true;
                    let u = &mut self.units[t];
                    u.rescued = true;
                    u.hp = 1.0f64.max(floor(u.max_hp * v));
                    self.cleanse(target);
                    return;
                }
            }
            self.units[t].alive = false;
            self.live[side as usize] &= !(1u64 << t);
            self.clear_dots(target, BURN);
            self.clear_dots(target, POISON);
            let u = &mut self.units[t];
            u.chill = 0; u.frozen = false; u.rally = 0; u.haste = 0;
            u.regen = None; u.marked = false; u.taunt = 0; u.shield = 0.0;
            return;
        }
        self.evo_after_damaged(target);
    }

    pub fn add_burn(&mut self, t: Id, s: Id, ticks: Option<i32>) {
        let tu = &self.units[t as usize];
        if !tu.alive || (tu.trapped > 0 && tu.side != self.units[s as usize].side) || self.immune(t, Effect::Burn) { return; }
        let su = &self.units[s as usize];
        let dmg = 1.0f64.max(floor(su.atk * self.c.burn_ratio * (1.0 + self.team_bonus(su.side, Passive::LongBurnOnAttack))));
        let ticks = ticks.unwrap_or(self.c.burn_ticks) + self.extra_turns + self.evo_extra_ticks(Some(s), Effect2::Burn);
        self.push_dot(Dot::new(t, BURN, dmg, ticks, s));
    }

    pub fn add_poison(&mut self, t: Id, s: Id) {
        let tu = &self.units[t as usize];
        if !tu.alive || (tu.trapped > 0 && tu.side != self.units[s as usize].side) || self.immune(t, Effect::Poison) { return; }
        let su = &self.units[s as usize];
        let dmg = 1.0f64.max(floor(su.atk * self.c.poison_ratio * (1.0 + self.team_bonus(su.side, Passive::PoisonOnAttack))));
        let ticks = self.c.poison_ticks + self.extra_turns + self.evo_extra_ticks(Some(s), Effect2::Poison);
        self.push_dot(Dot::new(t, POISON, dmg, ticks, s));
    }

    pub fn add_regen(&mut self, t: Id, src: Id, ticks: Option<i32>) {
        if !self.units[t as usize].alive { return; }
        let ticks = ticks.unwrap_or(self.c.regen_ticks) + self.extra_turns + self.evo_extra_ticks(Some(src), Effect2::Regen);
        self.units[t as usize].regen = Some((ticks, src));
    }

    pub fn add_mark(&mut self, t: Id, s: Id) {
        let tu = &self.units[t as usize];
        if !tu.alive || (tu.trapped > 0 && tu.side != self.units[s as usize].side) { return; }
        let tu = &mut self.units[t as usize];
        tu.marked = true;
        tu.mark_src = Some(s);
    }

    pub fn add_chill(&mut self, t: Id, s: Id) {
        let tu = &self.units[t as usize];
        if !tu.alive || (tu.trapped > 0 && tu.side != self.units[s as usize].side) || self.immune(t, Effect::Chill) { return; }
        let ticks = self.c.chill_ticks + self.extra_turns;
        { let tu = &mut self.units[t as usize]; tu.chill = ticks; tu.chill_src = Some(s); }
        if let Some(at) = self.queue.iter().position(|&q| q == t) {
            self.queue.remove(at);
            let mut spot = self.queue.len();
            for i in 0..self.queue.len() {
                if self.speed_order(t, self.queue[i], self.tie_first) { spot = i; break; }
            }
            self.queue.insert(spot, t);
        }
        let (side, foe_side) = (self.units[s as usize].side, self.units[t as usize].side);
        if side != foe_side {
            if let Some(k) = self.first_with(side, Passive::Snowfall) {
                self.snow[side as usize] += 1;
                let def = self.units[k as usize].def;
                if self.snow[side as usize] >= if def.has_turns { def.turns as i32 } else { 1 } {
                    self.snow[side as usize] = 0;
                    let dmg = floor(self.units[k as usize].atk * def.value_or(0.0));
                    for f in self.hittable(foe_side) { self.apply_damage(f, dmg, k, Kind::Ability); }
                }
            }
        }
    }

    pub fn add_haste(&mut self, t: Id, share: f64, ticks: i32) {
        let extra = self.extra_turns;
        let u = &mut self.units[t as usize];
        if !u.alive || (u.haste > 0 && u.haste_share > share) { return; }
        u.haste = ticks + extra;
        u.haste_share = share;
    }

    pub fn add_rally(&mut self, t: Id, src: Id, ticks: Option<i32>) {
        if !self.units[t as usize].alive { return; }
        let v = ticks.unwrap_or(self.c.rally_ticks) + self.extra_turns + self.evo_extra_ticks(Some(src), Effect2::Rally);
        let u = &mut self.units[t as usize];
        u.rally = u.rally.max(v);
    }

    pub fn cleanse(&mut self, t: Id) {
        self.clear_dots(t, BURN);
        self.clear_dots(t, POISON);
        let u = &mut self.units[t as usize];
        u.marked = false; u.chill = 0; u.frozen = false;
    }

    // ---- the Burn / Poison list ----------------------------------------------------------------
    #[inline] pub fn push_dot(&mut self, d: Dot) {
        self.units[d.owner as usize].n[d.kind as usize] += 1;
        self.dots.push(d);
    }
    /// `u.burns = {}`: a new, empty list.
    pub fn clear_dots(&mut self, u: Id, kind: u8) {
        let k = kind as usize;
        if self.units[u as usize].n[k] > 0 { self.dots.retain(|d| !(d.owner == u && d.kind == kind)); }
        self.units[u as usize].n[k] = 0;
        self.units[u as usize].gen[k] += 1;
    }
    /// Copies (in order) every Burn or Poison `from` has onto the end of `to`'s list, as `kind`.
    fn copy_dots(&mut self, from: Id, kind: u8, to: Id, as_kind: u8, newest: bool) {
        if self.units[from as usize].n[kind as usize] == 0 { return; }
        let list: SmallVec<[Dot; 16]> = self.dots.iter().filter(|d| d.owner == from && d.kind == kind).copied().collect();
        let skip = if newest { list.len() - 1 } else { 0 };
        for d in list.into_iter().skip(skip) { self.push_dot(Dot { owner: to, kind: as_kind, ..d }); }
    }
    pub fn total(&self, u: Id, kind: u8) -> f64 {
        let mut t = 0.0;
        if self.units[u as usize].n[kind as usize] > 0 {
            for d in &self.dots { if d.owner == u && d.kind == kind { t += d.dmg() * d.ticks as f64; } }
        }
        t
    }
    #[inline] pub fn total_burn(&self, u: Id) -> f64 { self.total(u, BURN) }
    #[inline] pub fn total_poison(&self, u: Id) -> f64 { self.total(u, POISON) }
    /// fromOther(u.burns / u.poisons, id)
    fn from_other(&self, u: Id, kind: u8, id: Id) -> bool {
        self.units[u as usize].n[kind as usize] > 0 && self.dots.iter().any(|d| d.owner == u && d.kind == kind && d.src != id)
    }

    fn copy_effects(&mut self, from: Id, to: Id, s: Id) {
        let (marked, chill) = (self.units[from as usize].marked, self.units[from as usize].chill);
        let newest = self.units[s as usize].def.passive == Passive::CopyEffects;
        let tu = &self.units[to as usize];
        let shut = !tu.alive || (tu.trapped > 0 && tu.side != self.units[s as usize].side);
        if !shut && !self.immune(to, Effect::Burn) { self.copy_dots(from, BURN, to, BURN, newest); }
        if !shut && !self.immune(to, Effect::Poison) { self.copy_dots(from, POISON, to, POISON, newest); }
        if marked { self.add_mark(to, s); }
        if chill > 0 { self.add_chill(to, s); }
    }

    fn trap(&mut self, t: Id, s: Id, turns: i32) {
        let u = &mut self.units[t as usize];
        if !u.alive { return; }
        u.trapped = u.trapped.max(turns);
        u.trap_src = Some(s);
    }

    pub fn add_shield(&mut self, t: Id, amount: f64, src: Id) {
        let u = &mut self.units[t as usize];
        if !u.alive { return; }
        if amount >= u.shield { u.shield_src = Some(src); }
        u.shield = u.shield.max(amount);
    }

    pub fn hit(&mut self, ai: Id, ti: Id, base: f64, is_ability: bool, counter: bool) {
        let (a, t) = (ai as usize, ti as usize);
        if !self.units[t].alive || !self.units[a].alive || self.units[t].trapped > 0 { return; }
        let c = self.c;
        let mut dmg = base;
        let was_burning = self.units[t].burning();
        let def = self.units[a].def;
        let (aside, tside) = (self.units[a].side, self.units[t].side);
        if self.units[a].poisoned() { dmg *= 1.0 - c.poison_weaken; }
        if def.passive == Passive::BurnAndDouble && self.from_other(ti, BURN, ai) {
            dmg *= 1.0 + def.value_or(1.0);
            self.combos += 1;
        }
        if self.units[a].rally > 0 { dmg *= 1.0 + c.rally_bonus + self.team_bonus(aside, Passive::RallyTeamAtStart); }
        if aside != tside && self.units[t].chill > 0 { dmg *= 1.0 + self.team_bonus(aside, Passive::FrostStance); }
        if aside != tside && self.units[t].poisoned() { dmg *= 1.0 + self.poisoned_bonus(aside); }
        if self.has(rule::ENRAGE) && aside == E && self.units[a].below_half() { dmg *= 1.0 + c.rule_enrage; }
        let value = def.value_or(0.0);
        let ambush = def.ambush;
        let first = tside != aside && self.units[t].acted_round != self.round;
        let counts_marked = self.units[t].marked || (ambush == Ambush::Mark && first);
        if ambush == Ambush::Damage && first {
            dmg *= 1.0 + def.ambush_value;
            self.combos += 1;
        }
        match def.passive {
            Passive::MarkAndHunt if counts_marked => { dmg *= 1.0 + value; }
            Passive::StrongWhileShielded if self.units[a].shield > 0.0 => { dmg *= 1.0 + value; self.combos += 1; }
            Passive::StrongWhileHurt => { let u = &self.units[a]; dmg *= 1.0 + value * (1.0 - u.hp / u.max_hp); }
            Passive::FrostStance if self.units[a].row == FRONT && self.units[t].chill > 0 => { dmg *= 1.0 + value; self.combos += 1; }
            Passive::RiftPower => {
                let mut count = 0;
                for f in self.alive_on(tside) { count += self.units[f as usize].bad(); }
                dmg *= 1.0 + value * count as f64;
            }
            Passive::Pierce if tside != aside && self.units[t].bad() > 0 => { dmg *= 1.0 + def.team; }
            _ => {}
        }
        dmg *= self.evo_hit_mult(ai, ti, counter);
        let was_marked = self.units[t].marked;
        if counts_marked {
            dmg *= 1.0 + self.evo_mark_bonus(ti);
            self.combos += 1;
        }
        let marked_by_other = self.units[t].marked && self.units[t].mark_src != Some(ai);
        let hp_before = self.units[t].hp;
        self.apply_damage(ti, floor(dmg), ai, if is_ability { Kind::Ability } else { Kind::Attack });
        if self.has(rule::THORNS) && tside == E && aside == P {
            let back = floor((hp_before - self.units[t].hp) * c.rule_thorns);
            if back > 0.0 { self.apply_damage(ai, back, ti, Kind::Thorns); }
        }
        if is_ability && was_marked && self.units[t].alive && def.passive != Passive::HuntWeakest { self.units[t].marked = false; }
        let passive = def.passive;
        if !self.units[t].alive {
            self.evo_on_kill(ai);
            if passive == Passive::HuntWeakest && was_marked && self.units[a].extra_round != self.round {
                let _ = marked_by_other;
                self.units[a].extra_round = self.round;
                self.queue.insert(0, ai);
            }
            return;
        }
        if !counter && tside != aside && self.units[t].row == FRONT {
            for d in self.hittable(tside) {
                let turn = self.turn;
                let du = &mut self.units[d as usize];
                if du.def.passive == Passive::StrikeBack && du.counter_turn != turn {
                    du.counter_turn = turn;
                    let dmg = du.atk * du.def.value_or(0.0);
                    self.hit(d, ai, dmg, false, true);
                }
            }
        }
        match passive {
            Passive::BurnAndDouble => self.add_burn(ti, ai, None),
            Passive::PoisonAndMark => { self.add_poison(ti, ai); if !is_ability { self.add_mark(ti, ai); } }
            Passive::MarkAndHunt => self.add_mark(ti, ai),
            Passive::PoisonOnAttack if !is_ability => self.add_poison(ti, ai),
            Passive::ChillOnAttack => {
                self.add_chill(ti, ai);
                let mut slowest: Option<Id> = None;
                for a in self.alive_on(aside) { if a != ai && slowest.map_or(true, |s| self.speed_of(a) < self.speed_of(s)) { slowest = Some(a); } }
                if let Some(s) = slowest { self.add_haste(s, value, 2); }
            }
            Passive::MarkAfterChill => self.add_chill(ti, ai),
            Passive::LongBurnOnAttack if !is_ability => self.add_burn(ti, ai, Some(c.pyre_burn_ticks)),
            _ => {}
        }
        self.evo_after_hit(ai, ti, was_burning);
    }

    fn after_attack(&mut self, ui: Id, ti: Id, chilled_before: bool) {
        let u = &self.units[ui as usize];
        let def = u.def;
        let value = def.value_or(0.0);
        let side = u.side;
        let foes = self.hittable(other(side));
        let turns = if def.has_turns { Some(def.turns as i32) } else { None };
        let passive = if matches!(def.evo, Evo::HerbalistA | Evo::BrewerA) { Passive::None } else { def.passive };
        match passive {
            Passive::RegenOnAttack => { if let Some(a) = self.weakest(&self.alive_on(side)) { self.add_regen(a, ui, turns); } }
            Passive::RallyOnAttack => { if let Some(a) = self.best_attacker(&self.alive_on(side), Some(ui)) { self.add_rally(a, ui, turns); } }
            Passive::Pierce => {
                for &f in &foes {
                    if f != ti && self.units[f as usize].row == BACK {
                        let atk = self.units[ui as usize].atk;
                        self.hit(ui, f, atk * value, false, false);
                        break;
                    }
                }
            }
            Passive::StrongWhileShielded if self.units[ui as usize].shield > 0.0 => {
                if let Some(a) = self.weakest(&self.alive_on(side)) {
                    let amount = floor(self.units[a as usize].max_hp * def.team);
                    if amount > self.units[a as usize].shield { self.add_shield(a, amount, ui); }
                }
            }
            Passive::ChainLightning => {
                for &f in &foes {
                    if f != ti && self.units[f as usize].bad() > 0 {
                        let power = self.units[ui as usize].atk * (value + def.team * self.units[f as usize].bad() as f64);
                        self.hit(ui, f, power, false, false);
                    }
                }
            }
            Passive::CopyEffects => {
                if self.units[ti as usize].alive && self.units[ti as usize].bad() > 0 {
                    let mut to: Option<Id> = None;
                    for &f in &foes {
                        if f != ti && to.map_or(true, |x| self.units[f as usize].bad() < self.units[x as usize].bad()) { to = Some(f); }
                    }
                    if let Some(to) = to { self.copy_effects(ti, to, ui); }
                }
            }
            Passive::FrostStance if self.units[ui as usize].row == BACK => { for &f in &foes { self.add_chill(f, ui); } }
            _ => {}
        }
        self.evo_after_attack(ui, ti, chilled_before);
    }

    // ---- abilities -----------------------------------------------------------------------------

    fn use_ability(&mut self, ui: Id, index: usize) {
        let ab = self.units[ui as usize].def.abilities[index - 1];
        self.units[ui as usize].cds_mut()[index - 1] = ab.cooldown;
        let side = self.units[ui as usize].side as usize;
        if ab.id == Ab::Encore {
            if let Some(last) = self.last_ability[side] { self.run_ability(ui, last); }
            return;
        }
        let context = self.evo_before_ability(ui, ab.id);
        self.using_ability = Some(ab.id);
        self.run_ability(ui, ab);
        self.using_ability = None;
        self.evo_after_ability(ui, ab.id, context);
        if !self.units[ui as usize].def.conductor { self.last_ability[side] = Some(ab); }
    }

    fn run_ability(&mut self, ui: Id, ab: Ability) {
        let c = self.c;
        let side = self.units[ui as usize].side;
        let fs = other(side);
        let power = self.units[ui as usize].atk * ab.value_or(0.0);
        macro_rules! hit_all { ($after:expr) => {{
            for f in self.hittable(fs) { self.hit(ui, f, power, true, false); $after(self, f); }
        }}; }
        match ab.id {
            Ab::Volley | Ab::RiftTear => hit_all!(|_: &mut Self, _| {}),
            Ab::Protect => { if let Some(t) = self.weakest(&self.alive_on(side)) { let s = floor(self.units[t as usize].max_hp * c.protect); self.add_shield(t, s, ui); } }
            Ab::Taunt | Ab::EnGarde => { self.units[ui as usize].taunt = c.taunt_turns + self.extra_turns; }
            Ab::Bulwark => { let s = floor(self.units[ui as usize].max_hp * c.bulwark); self.add_shield(ui, s, ui); }
            Ab::Flare => { for f in self.hittable(fs) { self.add_burn(f, ui, Some(c.flare_ticks)); } }
            Ab::Detonate => {
                let mut target: Option<Id> = None;
                for f in self.hittable(fs) {
                    if target.map_or(true, |t| self.total_burn(f) > self.total_burn(t)) { target = Some(f); }
                }
                if let Some(t) = target {
                    let total = self.total_burn(t);
                    self.clear_dots(t, BURN);
                    self.hit(ui, t, total.max(power), true, false);
                }
            }
            Ab::RibbonDance | Ab::VoidStep => { if let Some(t) = self.least_health(&self.hittable(fs)) { self.hit(ui, t, power, true, false); } }
            Ab::Swarm | Ab::ToxicCloud => hit_all!(|b: &mut Self, f| b.add_poison(f, ui)),
            Ab::IceHook | Ab::GlacierCut => {
                if let Some(t) = self.pick_target(fs, Some(ui)) { self.hit(ui, t, power, true, false); self.add_chill(t, ui); }
            }
            Ab::FreshBread => {
                for a in self.alive_on(side) {
                    let h = floor(self.units[a as usize].max_hp * ab.value_or(0.0));
                    self.heal(a, h, ui);
                    self.add_regen(a, ui, None);
                }
            }
            Ab::GreatBell => {
                for a in self.alive_on(side) {
                    let count = self.units[a as usize].bad();
                    if count > 0 { self.cleanse(a); self.evo_on_cleanse(ui, a, count); }
                }
                hit_all!(|_: &mut Self, _| {});
            }
            Ab::Charge | Ab::Smash => {
                let mut front: List = self.hittable(fs).into_iter().filter(|&f| self.units[f as usize].row == FRONT).collect();
                if front.is_empty() { front = if ab.id == Ab::Charge { self.pick_target(fs, Some(ui)).into_iter().collect() } else { self.hittable(fs) }; }
                for f in front { self.hit(ui, f, power, true, false); }
            }
            Ab::StaticField => hit_all!(|b: &mut Self, f| b.add_mark(f, ui)),
            Ab::Thunderclap => {
                for f in self.hittable(fs) {
                    let p = if self.units[f as usize].bad() > 0 { power * 2.0 } else { power };
                    self.hit(ui, f, p, true, false);
                }
            }
            Ab::Flurry => {
                let t = self.pick_target(fs, Some(ui));
                for _ in 0..3 { if let Some(t) = t { self.hit(ui, t, power, true, false); } }
            }
            Ab::PullStrings => {
                let l = self.hittable(fs);
                if let Some(puppet) = self.highest_attack(&l, None) {
                    let p = self.units[puppet as usize].atk * ab.value_or(1.0);
                    if let Some(&victim) = l.iter().find(|&&f| f != puppet) { self.hit(puppet, victim, p, true, false); }
                }
            }
            Ab::Tangle => {
                let foes = self.hittable(fs);
                if let Some(from) = self.most_effects(&foes) {
                    for &f in &foes { if f != from { self.copy_effects(from, f, ui); } }
                }
            }
            Ab::LineUp | Ab::LongShot => {
                if let Some(t) = self.least_health(&self.hittable(fs)) {
                    self.hit(ui, t, power, true, false);
                    if ab.id == Ab::LineUp { self.add_mark(t, ui); }
                }
            }
            Ab::TimeBreak => {
                self.units[ui as usize].shield = 0.0;
                for f in self.hittable(fs) { let p = self.units[ui as usize].atk * ab.value_or(1.0); self.hit(ui, f, p, true, false); }
            }
            Ab::WarmLight | Ab::Mend => {
                if let Some(t) = self.weakest(&self.alive_on(side)) { let h = floor(self.units[t as usize].max_hp * ab.value_or(0.0)); self.heal(t, h, ui); }
            }
            Ab::Fireflies => {
                for a in self.alive_on(side) { let h = floor(self.units[a as usize].max_hp * ab.value_or(0.0)); self.heal(a, h, ui); }
            }
            Ab::Catalyst => {
                let mut dealt = 0.0;
                for f in self.hittable(fs) {
                    let total = self.total_poison(f);
                    if total > 0.0 {
                        self.clear_dots(f, POISON);
                        let before = self.units[f as usize].hp;
                        self.apply_damage(f, total, ui, Kind::Ability);
                        dealt += 0.0f64.max(before - self.units[f as usize].hp);
                    }
                }
                let team = self.alive_on(side);
                for &a in &team { self.heal(a, floor(dealt * ab.value_or(0.0) / team.len() as f64), ui); }
            }
            Ab::IceArmor => { let s = floor(self.units[ui as usize].max_hp * ab.value_or(0.0)); self.add_shield(ui, s, ui); }
            Ab::Crescendo => { for a in self.alive_on(side) { self.add_rally(a, ui, None); } }
            Ab::Unravel => {
                if let Some(t) = self.pick_target(fs, Some(ui)) {
                    self.hit(ui, t, power, true, false);
                    self.add_burn(t, ui, None);
                    self.add_poison(t, ui);
                    self.add_chill(t, ui);
                }
            }
            Ab::SlowTime | Ab::FlurryShake => hit_all!(|b: &mut Self, f| b.add_chill(f, ui)),
            Ab::FastForward => { if let Some(a) = self.best_attacker(&self.alive_on(side), Some(ui)) { self.queue.insert(0, a); } }
            Ab::Rewind => {
                for a in self.alive_on(side) { if a != ui { for cd in self.units[a as usize].cds_mut() { *cd = 0; } } }
            }
            Ab::Snowglobe => {
                if let Some(t) = self.highest_attack(&self.hittable(fs), None) {
                    if self.units[t as usize].def.boss { self.add_chill(t, ui); } else { self.trap(t, ui, c.globe_turns + self.extra_turns); }
                }
            }
            Ab::Keepsake => {
                if let Some(a) = self.weakest(&self.hittable(side)) {
                    let h = floor(self.units[a as usize].max_hp * ab.value_or(0.0));
                    self.heal(a, h, ui);
                    self.trap(a, ui, c.keepsake_turns);
                }
            }
            Ab::Encore => {} // handled in use_ability; an Encore of an Encore never happens (it is never remembered)
            x => self.evo_run_ability(ui, ab, x),
        }
    }

    // ---- turn flow -----------------------------------------------------------------------------

    fn build_round(&mut self) {
        let mut list = self.alive_on(P);
        list.extend(self.alive_on(E));
        self.round += 1;
        if self.round > 1 { self.tie_first = other(self.tie_first); }
        let tie = self.tie_first;
        luau_sort(&mut list, &mut |a, b| self.speed_order(a, b, tie));
        self.queue.clear();
        self.queue.extend_from_slice(&list);
        for &k in &list {
            let ku = &self.units[k as usize];
            if ku.def.passive == Passive::UndoDefeat && self.all_rarities[ku.side as usize] && ku.def.has_turns
                && (self.round as f64) % ku.def.turns == 0.0 {
                for &u in &list { if self.units[u as usize].side == ku.side { self.queue.push(u); } }
            }
        }
    }

    /// Starts the next unit's turn. Returns whether it can act.
    pub fn start_turn(&mut self) -> bool {
        let first = !self.started;
        let can = self.begin_turn();
        if first {
            for o in 0..self.units.len() {
                let u = &self.units[o];
                let d = u.def;
                if !u.alive || u.trapped > 0 || !matches!(d.trigger, Trigger::StartHasteTeam | Trigger::StartShieldTeam) { continue; }
                for a in self.alive_on(u.side) {
                    if d.trigger == Trigger::StartHasteTeam { self.add_haste(a, d.trigger_value, d.trigger_turns); }
                    else { let s = floor(self.units[a as usize].max_hp * d.trigger_value); self.add_shield(a, s, o as Id); }
                }
            }
        }
        self.run_triggers();
        can && self.units[self.current.unwrap() as usize].alive
    }

    /// Lamplighter: an enemy whose hit broke a Shield of hers is Burned.
    fn run_triggers(&mut self) {
        if self.broken.is_empty() { return; }
        for (t, by) in std::mem::take(&mut self.broken) {
            let Some(g) = self.units[t as usize].shield_src else { continue };
            let gu = &self.units[g as usize];
            if gu.def.trigger == Trigger::BreakBurnTarget && gu.alive && gu.trapped <= 0 { let n = gu.def.trigger_turns; self.add_burn(by, g, Some(n)); }
        }
    }

    fn begin_turn(&mut self) -> bool {
        let id = loop {
            if self.queue.is_empty() { self.build_round(); }
            let id = self.queue.remove(0);
            if self.units[id as usize].alive { break id; }
        };
        let i = id as usize;
        self.current = Some(id);
        self.turn += 1;
        self.units[i].turns += 1;
        self.units[i].acted_round = self.round;
        if !self.started {
            self.started = true;
            for o in 0..self.units.len() {
                let owner = &self.units[o];
                let (p, oside, turns) = (owner.def.passive, owner.side, if owner.def.has_turns { Some(owner.def.turns as i32) } else { None });
                if matches!(p, Passive::RallyFrontAtStart | Passive::RallyTeamAtStart | Passive::RegenTeamAtStart) {
                    for a in self.alive_on(oside) {
                        if p == Passive::RegenTeamAtStart { self.add_regen(a, o as Id, turns); }
                        else if p == Passive::RallyTeamAtStart || self.units[a as usize].row == FRONT { self.add_rally(a, o as Id, turns); }
                    }
                }
                if self.units[o].alive && p == Passive::FrontShieldAtStart {
                    for a in self.alive_on(oside) {
                        if self.units[a as usize].row == FRONT { let s = floor(self.units[a as usize].max_hp * self.units[o].def.value_or(self.c.front_shield)); self.add_shield(a, s, o as Id); }
                    }
                }
                if self.units[o].alive { self.evo_battle_start(o as Id); }
            }
        }
        self.check_rules();
        if self.units[i].trapped > 0 {
            self.units[i].skipped_last = true;
            self.units[i].trapped -= 1;
            if self.units[i].trapped == 0 { self.units[i].trap_src = None; }
            self.check_rules();
            return false;
        }
        {
            let u = &mut self.units[i];
            if u.taunt > 0 { u.taunt -= 1; }
            for cd in u.cds_mut() { if *cd > 0 { *cd -= 1; } }
        }
        if let Some((ticks, src)) = self.units[i].regen {
            let h = floor(self.units[i].max_hp * self.c.regen_ratio);
            self.heal(id, h, src);
            // `regen.ticks -= 1` changes the Regen that was there before the heal
            let left = ticks - 1;
            if left <= 0 {
                self.units[i].regen = None;
                if let Some(b) = self.first_with(self.units[i].side, Passive::RegenTeamAtStart) { self.add_rally(id, b, Some(1)); }
            } else { self.units[i].regen = Some((left, src)); }
        }
        // Burns, then Poisons. Ticks go down in place and the list is trimmed at the end, as in the Lua
        // (which fills a separate `remaining` list): a unit that falls mid-way still holds its whole list.
        for kind in [BURN, POISON] {
            let k = kind as usize;
            if self.units[i].n[k] == 0 { self.units[i].gen[k] += 1; continue; } // `u[list] = remaining` is a new table
            let gen = self.units[i].gen[k];
            let at: SmallVec<[u32; 32]> = self.dots.iter().enumerate().filter(|(_, d)| d.owner == id && d.kind == kind).map(|(j, _)| j as u32).collect();
            let mut replaced = false;
            for &j in &at {
                let dot = self.dots[j as usize];
                let before = self.units[i].hp;
                self.apply_damage(id, dot.dmg(), dot.src, if kind == BURN { Kind::Burn } else { Kind::Poison });
                let lost = before - self.units[i].hp;
                if kind == POISON && lost > 0.0 {
                    let side = other(self.units[i].side);
                    if let Some(k) = self.first_with(side, Passive::PoisonHeals) {
                        let a = self.least_health(&self.alive_on(side)).unwrap();
                        let h = floor(lost * self.units[k as usize].def.value_or(0.0));
                        self.heal(a, h, k);
                    }
                }
                if !self.units[i].alive { return false; }
                if self.units[i].gen[k] != gen { replaced = true; break; } // rescued, which cleared its bad effects
                self.dots[j as usize].ticks -= 1;
            }
            if replaced {
                self.clear_dots(id, kind);
            } else {
                // Only the entries walked above are kept (none can be added to its own list meanwhile).
                debug_assert_eq!(at.len(), self.units[i].n[k] as usize);
                let mut removed = 0;
                self.dots.retain(|d| { let gone = d.owner == id && d.kind == kind && d.ticks <= 0; removed += gone as u16; !gone });
                self.units[i].n[k] -= removed;
                self.units[i].gen[k] += 1;
            }
        }
        if self.units[i].chill > 0 {
            self.units[i].chill -= 1;
            if self.units[i].chill == 0 {
                if let Some(f) = self.first_with(other(self.units[i].side), Passive::MarkAfterChill) { self.add_mark(id, f); }
            }
        }
        {
            let u = &mut self.units[i];
            if u.frozen { u.frozen = false; u.skipped_last = true; return false; }
            u.skipped_last = false;
        }
        self.evo_turn_start(id);
        let def = self.units[i].def;
        if def.passive == Passive::CleanseOnTurn {
            if let Some(a) = self.most_effects(&self.alive_on(self.units[i].side)) {
                let count = self.units[a as usize].bad();
                self.cleanse(a);
                self.evo_on_cleanse(id, a, count);
                self.add_rally(a, id, Some(1));
            }
        }
        if def.passive == Passive::ShieldEvery3 && self.units[i].turns % 3 == 0 {
            self.add_shield(id, self.c.boss_shield, id);
        } else if def.passive == Passive::WindUp && self.units[i].turns % 3 == 0 {
            let s = floor(self.units[i].max_hp * def.value_or(0.0));
            self.add_shield(id, s, id);
        }
        self.check_rules();
        true
    }

    #[inline] pub fn smart_applies(&self, ui: Id) -> bool { self.smart_auto && (self.units[ui as usize].side == P || self.pvp.is_some()) }

    /// choice: ability index, 0 for a basic attack, None for the auto rule.
    pub fn resolve_action(&mut self, choice: Option<usize>) {
        let Some(ui) = self.current else { return };
        if !self.units[ui as usize].alive { return; }
        let ready = self.ready_abilities(ui);
        let mut pick = choice;
        if pick != Some(0) && !pick.map_or(false, |p| ready.contains(&p)) {
            pick = Some(ready.first().copied().unwrap_or(0));
        }
        self.resolve_pick(ui, pick.unwrap());
    }

    /// resolveAction once the choice is known to be valid (0 or a ready ability), as Smart Auto's options are.
    pub fn resolve_pick(&mut self, ui: Id, pick: usize) {
        if pick > 0 {
            self.use_ability(ui, pick);
        } else if let Some(t) = self.pick_target(other(self.units[ui as usize].side), Some(ui)) {
            let chilled_before = self.units[t as usize].chill > 0;
            self.hit(ui, t, self.units[ui as usize].atk, false, false);
            if self.units[ui as usize].alive { self.after_attack(ui, t, chilled_before); }
        }
        self.run_triggers();
        self.check_rules();
    }

    /// SmartAuto.conditionMet
    pub fn condition_met(&self, ui: Id, id: Ab) -> bool {
        let Some(&(_, cond)) = self.d.auto_use.iter().find(|(a, _)| *a == id) else { return false };
        let side = self.units[ui as usize].side;
        let foes = other(side);
        match cond {
            Cond::Scored => false,
            Cond::AllyLow { row, below } => self.alive_on(side).iter().any(|&a| { let u = &self.units[a as usize]; a != ui && (row == 0 || u.row == row) && u.hp / u.max_hp < below }),
            Cond::EnemyCount(n) => self.count_alive(foes) >= n,
            Cond::EnemiesWith(with, n) => self.alive_on(foes).iter().filter(|&&f| {
                let u = &self.units[f as usize];
                match with {
                    With::Burn => u.burning(), With::Poison => u.poisoned(), With::Mark => u.marked, With::Chill => u.chill > 0,
                    With::Shield => u.shield > 0.0, With::Rally => u.rally > 0, With::Regen => u.regen.is_some(),
                    With::Debuff => u.burning() || u.poisoned() || u.marked || u.chill > 0, With::Buff => u.buffs() > 0,
                }
            }).count() >= n,
            Cond::EnemyActsNext(n) => {
                if self.count_alive(foes) < n { return false; }
                let free: List = self.hittable(foes).into_iter().filter(|&f| !self.units[f as usize].frozen).collect();
                let Some(strongest) = self.highest_attack(&free, None) else { return false };
                let mut left = self.units.len() * 2 + 2; // BattleEngine.upcoming
                for &q in &self.queue {
                    if left == 0 { return false; }
                    if !self.units[q as usize].alive { continue; }
                    if q == ui { return false; }
                    if q == strongest { return true; }
                    left -= 1;
                }
                let tie = if self.round > 0 { other(self.tie_first) } else { self.tie_first };
                let mut next = self.alive_on(P);
                next.extend(self.alive_on(E));
                luau_sort(&mut next, &mut |a, b| self.speed_order(a, b, tie));
                for q in next { // both are in it, so one round is enough to tell
                    if left == 0 || q == ui { return false; }
                    if q == strongest { return true; }
                    left -= 1;
                }
                false
            }
        }
    }

    pub fn health_share(&self, side: u8) -> f64 {
        let (mut hp, mut max) = (0.0, 0.0);
        for u in &self.units { if u.side == side { max += u.max_hp; if u.alive { hp += u.hp; } } }
        if max > 0.0 { hp / max } else { 0.0 }
    }

    pub fn end_turn(&mut self) -> Option<Outcome> {
        if let Some(c) = self.current { let u = &mut self.units[c as usize]; if u.rally > 0 { u.rally -= 1; } if u.haste > 0 { u.haste -= 1; } }
        if let Some(pvp) = self.pvp {
            let (pa, ea) = (self.count_alive(P) > 0, self.count_alive(E) > 0);
            self.result = if !pa && !ea { Some(Outcome::Draw) } else if !ea { Some(Outcome::Win) } else if !pa { Some(Outcome::Lose) }
            else if self.round > self.round_limit {
                if pvp.limit_draw { Some(Outcome::Draw) } else {
                    let (p, e) = (self.health_share(P), self.health_share(E));
                    Some(if p > e { Outcome::Win } else if e > p { Outcome::Lose } else { Outcome::Draw })
                }
            } else { None };
        } else if self.count_alive(E) == 0 { self.result = Some(Outcome::Win); }
        else if self.count_alive(P) == 0 { self.result = Some(Outcome::Lose); }
        else if self.round > self.round_limit { self.result = Some(Outcome::Lose); }
        self.result
    }
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Effect2 { Burn, Poison, Regen, Rally }

// ---- Evolutions.luau hooks ---------------------------------------------------------------------
impl<'a> Battle<'a> {
    fn behind(&self, t: Id) -> Option<Id> {
        let tu = &self.units[t as usize];
        if tu.row == BACK { return None; }
        let mut first = None;
        for u in self.hittable(tu.side) {
            let uu = &self.units[u as usize];
            if u != t && uu.row == BACK {
                if uu.slot == tu.slot { return Some(u); }
                if first.is_none() { first = Some(u); }
            }
        }
        first
    }
    fn next_to(&self, t: Id) -> Option<Id> {
        let tu = &self.units[t as usize];
        let (mut best, mut best_gap) = (None, f64::INFINITY);
        for u in self.hittable(tu.side) {
            if u != t {
                let uu = &self.units[u as usize];
                let gap = if uu.row == tu.row { (uu.slot - tu.slot).abs() as f64 } else { 10.0 + uu.slot as f64 };
                if gap < best_gap { best = Some(u); best_gap = gap; }
            }
        }
        best
    }

    fn evo_damage_reduction(&mut self, t: Id, base: f64, kind: Kind) -> f64 {
        let c = self.c;
        let mut ratio = base;
        let tu = &self.units[t as usize];
        if base > 0.0 {
            if tu.evo() == Evo::GuardA { ratio = c.bodyguard_self; }
            else if tu.evo() == Evo::GuardB { ratio = if tu.shield > 0.0 { c.hold_line_shielded } else { c.hold_line }; }
        }
        if tu.row == BACK && self.any_bodyguard {
            for a in self.alive_on(tu.side) {
                if self.units[a as usize].evo() == Evo::GuardA && self.behind(a) == Some(t) {
                    ratio = ratio.max(c.bodyguard_behind);
                    break;
                }
            }
        }
        let round = self.round;
        let tu = &mut self.units[t as usize];
        if tu.evo() == Evo::AcrobatB && (kind == Kind::Attack || kind == Kind::Ability) && tu.tumble_round != Some(round) {
            tu.tumble_round = Some(round);
            ratio = 1.0 - (1.0 - ratio) * (1.0 - c.tumble);
        }
        ratio
    }

    fn evo_redirect(&self, t: Id, amount: f64, kind: Kind) -> (Id, f64) {
        if kind != Kind::Attack && kind != Kind::Ability { return (t, amount); }
        if !self.any_bastion { return (t, amount); } // nobody has used Last Bastion this battle
        for a in self.alive_on(self.units[t as usize].side) {
            let au = &self.units[a as usize];
            if a != t && au.bastion_end.unwrap_or(0) > au.turns && au.trapped <= 0 {
                return (a, floor(amount * self.c.bastion_share));
            }
        }
        (t, amount)
    }

    fn evo_on_lethal(&mut self, t: Id) -> bool {
        let u = &self.units[t as usize];
        if u.evo() == Evo::PyreB && !u.phoenix_used {
            let u = &mut self.units[t as usize];
            u.phoenix_used = true;
            u.hp = 1.0f64.max(floor(u.max_hp * self.c.phoenix));
            self.cleanse(t);
            for f in self.hittable(other(self.units[t as usize].side)) { self.add_burn(f, t, Some(self.c.flare_ticks)); }
            return true;
        }
        false
    }

    fn evo_after_damaged(&mut self, t: Id) {
        let u = &self.units[t as usize];
        if u.evo() == Evo::BrawlerA && !u.second_wind && u.hp < u.max_hp * self.c.second_wind_at {
            self.units[t as usize].second_wind = true;
            let h = floor(self.units[t as usize].max_hp * self.c.second_wind_heal);
            self.heal(t, h, t);
        }
    }

    fn evo_extra_ticks(&self, src: Option<Id>, effect: Effect2) -> i32 {
        let Some(s) = src else { return 0 };
        let evo = self.units[s as usize].evo();
        match (effect, evo) {
            (Effect2::Burn, Evo::StokerA) => 1,
            (Effect2::Poison, Evo::TrackerB) => 1,
            (Effect2::Poison, Evo::BeekeeperA) if self.using_ability == Some(Ab::Swarm) => 1,
            (Effect2::Regen, Evo::HerbalistA) => 1,
            (Effect2::Rally, Evo::BrewerB) => 1,
            _ => 0,
        }
    }

    fn evo_mark_bonus(&self, t: Id) -> f64 {
        let u = &self.units[t as usize];
        if u.marked { if let Some(s) = u.mark_src { if self.units[s as usize].evo() == Evo::TrackerA { return self.c.hunters_eye; } } }
        self.c.mark_bonus
    }

    fn evo_hit_mult(&mut self, a: Id, t: Id, counter: bool) -> f64 {
        let c = self.c;
        let (au, tu) = (&self.units[a as usize], &self.units[t as usize]);
        let mut mult = 1.0;
        if au.evo() == Evo::SkaterA && tu.chill > 0 { mult *= 1.0 + c.black_ice; }
        let mut combo = false;
        if au.evo() == Evo::IceFisherA && self.using_ability == Some(Ab::IceHook) && tu.chill > 0 { mult *= 1.0 + c.big_catch; combo = true; }
        if tu.frozen && tu.deep_freeze == Some(tu.turns) { mult *= 1.0 + c.deep_freeze; }
        if counter && au.evo() == Evo::DuelistA && au.riposte_end.unwrap_or(0) > au.turns {
            let value = au.def.value_or(0.5);
            mult *= c.riposte_value / value;
        }
        if combo { self.combos += 1; }
        mult
    }

    fn evo_on_kill(&mut self, a: Id) {
        let u = &mut self.units[a as usize];
        if u.evo() == Evo::AcrobatA {
            for (i, ab) in u.def.abilities.iter().enumerate() {
                if ab.id == Ab::RibbonDance && u.cds[i] > 0 { u.cds_mut()[i] -= 1; }
            }
        }
    }

    fn evo_after_hit(&mut self, a: Id, t: Id, was_burning: bool) {
        let evo = self.units[a as usize].evo();
        if evo == Evo::None || !self.units[t as usize].alive { return; }
        match evo {
            Evo::StokerB => { if was_burning { if let Some(n) = self.next_to(t) { self.add_burn(n, a, None); } } }
            Evo::SkaterB => { if let Some(b) = self.behind(t) { self.add_chill(b, a); } }
            Evo::FalconerB => { if let Some(n) = self.next_to(t) { self.add_mark(n, a); } }
            _ => {}
        }
    }

    fn evo_after_attack(&mut self, ui: Id, ti: Id, chilled_before: bool) {
        let u = &self.units[ui as usize];
        let side = u.side;
        match u.evo() {
            Evo::HerbalistA => {
                if let Some(a) = self.weakest(&self.alive_on(side)) {
                    if self.units[a as usize].hp < self.units[a as usize].max_hp { self.add_regen(a, ui, None); }
                }
            }
            Evo::HerbalistB | Evo::BeekeeperB => { if self.units[ti as usize].alive { self.add_poison(ti, ui); } }
            Evo::BrewerA => {
                let mut list: List = self.alive_on(side).into_iter().filter(|&a| a != ui).collect();
                luau_sort(&mut list, &mut |x, y| self.units[x as usize].atk > self.units[y as usize].atk);
                for k in 0..list.len().min(2) { self.add_rally(list[k], ui, None); }
            }
            Evo::MasonB => {
                if self.units[ui as usize].shield > 0.0 {
                    if let Some(b) = self.behind(ti) { let p = self.units[ui as usize].atk * self.c.mortar; self.hit(ui, b, p, false, false); }
                }
            }
            Evo::LancerB => { if self.units[ti as usize].alive && self.units[ti as usize].row == FRONT { self.add_mark(ti, ui); } }
            Evo::IceFisherB => {
                let t = &mut self.units[ti as usize];
                if chilled_before && t.alive && !t.frozen && !t.skipped_last && t.def.passive != Passive::WindUp { t.frozen = true; }
                if t.alive && t.frozen { t.deep_freeze = Some(t.turns); }
            }
            _ => {}
        }
    }

    fn evo_on_cleanse(&mut self, ui: Id, ally: Id, count: i32) {
        match self.units[ui as usize].evo() {
            Evo::BellringerA => {
                for _ in 0..count {
                    let foes = self.hittable(other(self.units[ui as usize].side));
                    if foes.is_empty() { break; }
                    let t = self.least_health(&foes).unwrap();
                    let p = self.units[ui as usize].atk * self.c.toll;
                    self.hit(ui, t, p, true, false);
                }
            }
            Evo::BellringerB => {
                let a = &self.units[ally as usize];
                let s = a.shield.max(floor(a.max_hp * self.c.sanctuary));
                self.add_shield(ally, s, ui);
            }
            _ => {}
        }
    }

    fn evo_battle_start(&mut self, ui: Id) {
        if self.units[ui as usize].evo() == Evo::MasonA {
            let s = floor(self.units[ui as usize].max_hp * self.c.cornerstone);
            self.add_shield(ui, s, ui);
        }
    }

    fn evo_turn_start(&mut self, ui: Id) {
        let u = &self.units[ui as usize];
        if u.evo() == Evo::DrummerB && u.turns % self.c.encore_beat == 0 {
            for a in self.alive_on(u.side) { if self.units[a as usize].row == FRONT { self.add_rally(a, ui, None); } }
        }
    }

    fn evo_before_ability(&self, ui: Id, id: Ab) -> Option<List> {
        if self.units[ui as usize].evo() == Evo::BakerA && id == Ab::FreshBread {
            return Some(self.alive_on(self.units[ui as usize].side).into_iter().filter(|&a| self.units[a as usize].hp >= self.units[a as usize].max_hp).collect());
        }
        None
    }

    fn evo_after_ability(&mut self, ui: Id, id: Ab, context: Option<List>) {
        if let Some(full) = context {
            if self.units[ui as usize].evo() == Evo::BakerA && id == Ab::FreshBread {
                for a in full {
                    let au = &self.units[a as usize];
                    let s = au.shield.max(floor(au.max_hp * self.c.second_batch));
                    self.add_shield(a, s, ui);
                }
            }
        }
    }

    fn evo_blocked(&self, ui: Id, id: Ab) -> bool {
        let side = self.units[ui as usize].side;
        let foes = self.hittable(other(side));
        let u = |i: Id| &self.units[i as usize];
        match id {
            Ab::EvoRicochet => !foes.iter().any(|&f| u(f).marked),
            Ab::EvoWildfire => foes.len() < 2 || !foes.iter().any(|&f| u(f).burning()),
            Ab::EvoTransmute => !foes.iter().any(|&f| u(f).burning()),
            Ab::EvoPermafrost => !foes.iter().any(|&f| u(f).chill > 0),
            Ab::EvoOvercharge => !foes.iter().any(|&f| u(f).bad() > 0),
            Ab::EvoCutStrings => !foes.iter().any(|&f| u(f).buffs() > 0),
            Ab::EvoElixir => !self.alive_on(side).iter().any(|&a| u(a).bad() > 0 || u(a).hp < u(a).max_hp),
            Ab::EvoEmberGlow => match self.weakest(&self.alive_on(side)) { None => true, Some(a) => u(a).hp >= u(a).max_hp },
            Ab::EvoParadox | Ab::EvoFortissimo => self.count_alive(side) < 2,
            Ab::EvoOverture => !self.alive_on(side).iter().any(|&a| a != ui && u(a).cds().iter().any(|&l| l > 0)),
            Ab::EvoCollector => {
                let globes = self.alive_on(other(side)).iter().filter(|&&f| u(f).trapped > 0 && u(f).trap_src == Some(ui)).count();
                let free = foes.iter().filter(|&&f| !u(f).def.boss).count();
                globes != 1 || free == 0
            }
            Ab::EvoConvergence => !self.alive_on(other(side)).iter().any(|&f| u(f).bad() > 0),
            Ab::EvoRallytheRanks => !self.alive_on(side).iter().any(|&a| u(a).row == FRONT),
            Ab::EvoLastBastion => self.count_alive(side) < 2,
            Ab::EvoMarionette => !foes.iter().any(|&f| !u(f).frozen && !u(f).skipped_last && u(f).def.passive != Passive::WindUp),
            _ => foes.is_empty(),
        }
    }

    fn evo_run_ability(&mut self, ui: Id, ab: Ability, id: Ab) {
        let c = self.c;
        let side = self.units[ui as usize].side;
        let fs = other(side);
        let power = self.units[ui as usize].atk * ab.value_or(0.0);
        match id {
            Ab::EvoRallytheRanks => {
                for a in self.alive_on(side) {
                    if self.units[a as usize].row == FRONT {
                        let au = &self.units[a as usize];
                        let s = au.shield.max(floor(au.max_hp * c.rally_ranks));
                        self.add_shield(a, s, ui);
                        self.add_rally(a, ui, None);
                    }
                }
            }
            Ab::EvoLastBastion => { let u = &mut self.units[ui as usize]; u.bastion_end = Some(u.turns + 1 + self.extra_turns); self.any_bastion = true; }
            Ab::EvoOvercharge => {
                let (mut target, mut most) = (None, 0);
                for f in self.hittable(fs) { let b = self.units[f as usize].bad(); if b > most { target = Some(f); most = b; } }
                if let Some(t) = target { self.hit(ui, t, power * most as f64, true, false); }
            }
            Ab::EvoStormFront => { for f in self.hittable(fs) { self.add_mark(f, ui); self.add_chill(f, ui); } }
            Ab::EvoRiposteStance => { let u = &mut self.units[ui as usize]; u.riposte_end = Some(u.turns + c.riposte_turns + self.extra_turns); }
            Ab::EvoLunge => {
                let mut target = None;
                for f in self.hittable(fs) { if self.units[f as usize].row == BACK { target = Some(f); break; } }
                let target = target.or_else(|| self.pick_target(fs, Some(ui)));
                if let Some(t) = target { self.hit(ui, t, power, true, false); }
            }
            Ab::EvoMarionette => {
                let mut best: Option<Id> = None;
                for f in self.hittable(fs) {
                    let fu = &self.units[f as usize];
                    if !fu.frozen && !fu.skipped_last && fu.def.passive != Passive::WindUp && best.map_or(true, |b| fu.atk > self.units[b as usize].atk) { best = Some(f); }
                }
                if let Some(b) = best { self.units[b as usize].frozen = true; }
            }
            Ab::EvoCutStrings => {
                let mut best: Option<Id> = None;
                for f in self.hittable(fs) {
                    let n = self.units[f as usize].buffs();
                    if n > 0 && best.map_or(true, |b| n > self.units[b as usize].buffs()) { best = Some(f); }
                }
                if let Some(b) = best { let u = &mut self.units[b as usize]; if u.shield > 0.0 { u.shield = 0.0; } u.rally = 0; u.regen = None; }
            }
            Ab::EvoRicochet => { for f in self.hittable(fs) { if self.units[f as usize].marked { self.hit(ui, f, power, true, false); } } }
            Ab::EvoExecution => {
                if let Some(t) = self.least_health(&self.hittable(fs)) {
                    self.no_rescue = Some(t);
                    self.hit(ui, t, power, true, false);
                    self.no_rescue = None;
                }
            }
            Ab::EvoLighthouse => {
                for a in self.alive_on(side) { let au = &self.units[a as usize]; let s = au.shield.max(floor(au.max_hp * c.lighthouse)); self.add_shield(a, s, ui); }
            }
            Ab::EvoEmberGlow => {
                if let Some(a) = self.weakest(&self.alive_on(side)) {
                    let h = floor(self.units[a as usize].max_hp * c.ember_glow);
                    self.heal(a, h, ui);
                    self.add_rally(a, ui, None);
                }
            }
            Ab::EvoWildfire => {
                let (mut from, mut most) = (None, 0.0);
                for f in self.hittable(fs) { let t = self.total_burn(f); if t > most { from = Some(f); most = t; } }
                if let Some(from) = from {
                    for f in self.hittable(fs) {
                        if f != from && !self.immune(f, Effect::Burn) { self.copy_dots(from, BURN, f, BURN, false); }
                    }
                }
            }
            Ab::EvoTransmute => {
                for f in self.hittable(fs) {
                    if self.units[f as usize].burning() && !self.immune(f, Effect::Poison) {
                        self.copy_dots(f, BURN, f, POISON, false);
                        self.clear_dots(f, BURN);
                    }
                }
            }
            Ab::EvoElixir => {
                for a in self.alive_on(side) {
                    if self.units[a as usize].bad() > 0 { self.cleanse(a); }
                    let h = floor(self.units[a as usize].max_hp * c.elixir);
                    self.heal(a, h, ui);
                }
            }
            Ab::EvoAvalanche => {
                let mut front: List = self.hittable(fs).into_iter().filter(|&f| self.units[f as usize].row == FRONT).collect();
                if front.is_empty() { front = self.hittable(fs); }
                for f in front { self.hit(ui, f, power, true, false); self.add_chill(f, ui); }
            }
            Ab::EvoPermafrost => { for f in self.hittable(fs) { if self.units[f as usize].chill > 0 { self.units[f as usize].chill += c.permafrost; } } }
            Ab::EvoFortissimo => {
                if let Some(a) = self.highest_attack(&self.alive_on(side), Some(ui)) {
                    self.add_rally(a, ui, Some(c.fortissimo_turns));
                    let au = &self.units[a as usize];
                    let s = au.shield.max(floor(au.max_hp * c.fortissimo_shield));
                    self.add_shield(a, s, ui);
                }
            }
            Ab::EvoOverture => {
                for a in self.alive_on(side) { if a != ui { for cd in self.units[a as usize].cds_mut() { if *cd > 0 { *cd -= 1; } } } }
            }
            Ab::EvoConvergence => {
                let mut count = 0;
                for f in self.alive_on(fs) { count += self.units[f as usize].bad(); }
                if count > 0 { for f in self.hittable(fs) { self.hit(ui, f, power * count as f64, true, false); } }
            }
            Ab::EvoRiftAnchor => {
                if let Some(t) = self.pick_target(fs, Some(ui)) { self.add_burn(t, ui, None); self.add_poison(t, ui); self.add_chill(t, ui); self.add_mark(t, ui); }
            }
            Ab::EvoParadox => {
                let mut list: List = self.hittable(side).into_iter().filter(|&a| a != ui && !self.units[a as usize].frozen).collect();
                luau_sort(&mut list, &mut |x, y| self.units[x as usize].atk > self.units[y as usize].atk);
                for k in (0..list.len()).rev() { self.queue.insert(0, list[k]); }
            }
            Ab::EvoHourglass => {
                for f in self.hittable(fs) {
                    if self.units[f as usize].def.boss { self.add_chill(f, ui); } else { for cd in self.units[f as usize].cds_mut() { *cd += c.hourglass; } }
                }
            }
            Ab::EvoBlizzardGlobe => {
                for f in self.hittable(fs) { self.add_chill(f, ui); if self.units[f as usize].chill > 0 { self.units[f as usize].chill += c.blizzard_extra; } }
            }
            Ab::EvoCollector => {
                let mut first = None;
                for f in self.alive_on(fs) { let fu = &self.units[f as usize]; if fu.trapped > 0 && fu.trap_src == Some(ui) { first = Some(f); } }
                let list: List = self.hittable(fs).into_iter().filter(|&f| !self.units[f as usize].def.boss).collect();
                if let Some(t) = self.highest_attack(&list, None) {
                    let turns = match first { Some(f) => self.units[f as usize].trapped, None => c.globe_turns };
                    self.trap(t, ui, turns);
                }
            }
            _ => unreachable!("ability {:?} has no rule", id),
        }
    }
}
