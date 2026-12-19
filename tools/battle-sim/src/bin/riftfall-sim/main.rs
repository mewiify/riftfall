//! Riftfall Battle Sim: the desktop app. Opens, brings itself up to date with the game on GitHub (see
//! update.rs), then measures heroes and teams with the exact Rust copy of the fight rules.
#![cfg_attr(windows, windows_subsystem = "windows")]
mod balance;
mod explore;
mod live;
mod search;
mod update;

use battle_sim::data::Data;
use battle_sim::engine::{Layout, Outcome, P};
use battle_sim::power::{self, Evaluator, Foe, Group, Report, Setup};
use battle_sim::smart;
use eframe::egui::{self, Color32, RichText};
use egui_extras::{Column, TableBuilder};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Instant;
use update::{Paths, Phase, Shared};

fn main() -> eframe::Result {
    update::tidy();
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default().with_title("Riftfall Battle Sim").with_inner_size([1180.0, 780.0]).with_min_inner_size([820.0, 520.0]),
        ..Default::default()
    };
    eframe::run_native("Riftfall Battle Sim", options, Box::new(|cc| Ok(Box::new(App::new(cc)))))
}

// ---- background jobs --------------------------------------------------------------------------

enum Output {
    Balance { report: Report, evo: Evo },
    Compare { before: Report, after: Report, evo: Evo, changes: Vec<(String, f64)> },
    Team { s: [f64; 3], score: f64, beats: Option<f64>, evo: Evo },
    Fight(FightLog),
    Best { random: Vec<search::Found>, found: Vec<search::Found>, evo: Evo, rank: search::RankBy, measured: usize, secs: f64 },
}

struct Job {
    label: String,
    done: Arc<AtomicUsize>,
    total: usize,
    started: Instant,
    out: Arc<Mutex<Option<(Output, f64)>>>, // result and fights per second
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Evo { None, A, B }
impl Evo {
    fn arg(self) -> Option<String> { match self { Evo::None => None, Evo::A => Some("A".into()), Evo::B => Some("B".into()) } }
    fn label(self) -> &'static str { match self { Evo::None => "Not evolved", Evo::A => "Everyone on path A", Evo::B => "Everyone on path B" } }
}

// ---- one fight, turn by turn ------------------------------------------------------------------

#[derive(Clone)]
struct UnitView { name: String, side: u8, hp: f64, max: f64, shield: f64, alive: bool, tags: Vec<&'static str> }
struct TurnView { turn: i32, round: i32, actor: String, action: String, units: Vec<UnitView> }
struct FightLog { title: String, result: String, turns: Vec<TurnView> }

fn snapshot(b: &battle_sim::engine::Battle) -> Vec<UnitView> {
    b.units.iter().map(|u| {
        let mut tags = Vec::new();
        if u.shield > 0.0 { tags.push("Shield"); }
        if u.burning() { tags.push("Burn"); }
        if u.poisoned() { tags.push("Poison"); }
        if u.marked { tags.push("Mark"); }
        if u.chill > 0 { tags.push("Chill"); }
        if u.frozen { tags.push("Frozen"); }
        if u.rally > 0 { tags.push("Rally"); }
        if u.regen.is_some() { tags.push("Regen"); }
        if u.trapped > 0 { tags.push("Trapped"); }
        if u.taunt > 0 { tags.push("Taunt"); }
        UnitView { name: u.def.name.clone(), side: u.side, hp: u.hp, max: u.max_hp, shield: u.shield, alive: u.alive, tags }
    }).collect()
}

fn play_fight(d: &Data, evo: Evo, team: &Layout, foe: &Foe, scale: f64, title: String) -> FightLog {
    let s = Setup::new(d, evo.arg());
    let mut b = power::foe_battle(d, &s, team, foe, scale);
    let mut sc = smart::Scratch::new(&b);
    let mut turns = vec![TurnView { turn: 0, round: 0, actor: String::new(), action: "Start".into(), units: snapshot(&b) }];
    let result = loop {
        let can = b.start_turn();
        let actor = b.current.map(|i| {
            let u = &b.units[i as usize];
            format!("{} {}", if u.side == P { "Your" } else { "Enemy" }, u.def.name)
        }).unwrap_or_default();
        let mut action = if can { "attacks".to_string() } else { "can't act (frozen, trapped or a damage-over-time took it out)".to_string() };
        if can {
            let ui = b.current.unwrap();
            let choice = if b.smart_applies(ui) { smart::play(&mut b, &mut sc) } else { b.resolve_action(None); None };
            if let Some(c) = choice { if c > 0 { action = format!("uses {:?}", b.units[ui as usize].def.abilities[c - 1].id); } }
        }
        let r = b.end_turn();
        turns.push(TurnView { turn: b.turn, round: b.round, actor, action, units: snapshot(&b) });
        if let Some(r) = r { break r; }
        if turns.len() > 5000 { break Outcome::Draw; }
    };
    let result = match result { Outcome::Win => "Your team wins", Outcome::Lose => "Your team loses", Outcome::Draw => "Draw" }.to_string();
    FightLog { title, result: format!("{result} after {} turns", b.turn), turns }
}

// ---- the app ----------------------------------------------------------------------------------

#[derive(PartialEq, Clone, Copy)]
enum Tab { Balance, Best, Live, Auto, Explore, Changes, Team, Fight, Updates }

#[derive(Clone, PartialEq)]
pub struct Change { pub scope: String, pub target: String, pub field: String, pub value: f64 }

struct App {
    paths: Paths,
    status: Shared,
    loaded: bool,
    data: Option<Arc<Data>>,
    eval: Option<Arc<Mutex<Evaluator>>>,
    heroes: Vec<String>,
    foes: Vec<(String, usize)>,
    tab: Tab,
    evo: Evo,
    job: Option<Job>,
    balance: Option<(Report, Evo)>,
    sort: (usize, bool),
    compare: Option<(Report, Report, Evo, Vec<(String, f64)>)>,
    changes: Vec<Change>,
    team: [String; 5],
    team_result: Option<([f64; 3], f64, Option<f64>, Evo)>,
    foe_pick: usize,
    scale: f64,
    fight: Option<FightLog>,
    fight_turn: usize,
    threads: usize,
    best_must: Vec<String>,
    best_never: Vec<String>,
    best_rank: search::RankBy,
    best: Option<(Vec<search::Found>, Vec<search::Found>, Evo, search::RankBy, usize, f64)>,
    stop: Arc<AtomicUsize>,
    live: Option<live::Run>,
    live_minutes: f64,
    live_sort: (usize, bool),
    live_ends: bool,
    live_then_balance: bool,
    live_settled: Option<f64>,
    bal_settings: balance::Settings,
    bal_picks: Option<Vec<bool>>,
    bal: Option<(Arc<Mutex<balance::State>>, Evo)>,
    bal_stop: Arc<std::sync::atomic::AtomicBool>,
    ex: Option<Arc<Mutex<explore::State>>>,
    ex_stop: Arc<std::sync::atomic::AtomicBool>,
    ex_teams: usize,
    ex_saved: Option<String>,
    ex_scout: bool,
}

impl App {
    fn new(cc: &eframe::CreationContext) -> App {
        // Always dark, whatever the Windows theme is
        cc.egui_ctx.set_theme(egui::ThemePreference::Dark);
        let mut style = (*cc.egui_ctx.global_style()).clone();
        style.spacing.item_spacing = egui::vec2(8.0, 6.0);
        cc.egui_ctx.set_global_style(style);
        let paths = Paths::find();
        let status = update::new_status();
        let (p, s, ctx) = (paths.clone(), status.clone(), cc.egui_ctx.clone());
        std::thread::spawn(move || update::update(p, s, ctx));
        App {
            paths, status, loaded: false, data: None, eval: None, heroes: Vec::new(), foes: Vec::new(), tab: Tab::Balance,
            evo: Evo::None, job: None, balance: None, sort: (2, true), compare: None, changes: Vec::new(),
            team: ["Guard".into(), "Warden".into(), "Tracker".into(), "Pyre".into(), "Stoker".into()], team_result: None,
            foe_pick: 0, scale: 1.0, fight: None, fight_turn: 0,
            threads: std::thread::available_parallelism().map_or(4, |n| n.get()),
            best_must: Vec::new(), best_never: Vec::new(), best_rank: search::RankBy::Overall, best: None, stop: Arc::new(AtomicUsize::new(0)),
            live: None, live_minutes: 5.0, live_sort: (2, true), live_ends: false, live_then_balance: true, live_settled: None,
            bal_settings: balance::Settings::default(), bal_picks: None, bal: None, bal_stop: Arc::new(std::sync::atomic::AtomicBool::new(false)),
            ex: None, ex_stop: Arc::new(std::sync::atomic::AtomicBool::new(false)), ex_teams: 2000, ex_saved: None, ex_scout: false,
        }
    }

    fn load(&mut self, ctx: &egui::Context) {
        let d = Data::load(&self.paths.data.to_string_lossy());
        let teams = power::read_teams(&self.paths.teams.to_string_lossy());
        let mut heroes: Vec<String> = d.heroes.keys().cloned().collect();
        heroes.sort();
        let mut counts = [0usize; 3];
        self.foes = power::foes(&d).iter().enumerate().map(|(i, f)| {
            counts[f.group as usize] += 1;
            let names: Vec<String> = f.team.rows.iter().flatten().cloned().collect();
            let g = match f.group { Group::Camp => "Campaign", Group::Pvp => "PvP", Group::Boss => "Boss" };
            (format!("{g} {}: {}", counts[f.group as usize], names.join(", ")), i)
        }).collect();
        self.heroes = heroes;
        self.eval = Some(Arc::new(Mutex::new(Evaluator::new(d.clone(), teams, self.threads))));
        self.data = Some(Arc::new(d));
        self.loaded = true;
        // Check the Rust copy against the game code in the background (a few seconds)
        let (p, s, c) = (self.paths.clone(), self.status.clone(), ctx.clone());
        std::thread::spawn(move || update::exactness_check(p, s, c, 150));
        self.start_balance(ctx);
    }

    fn start<F: FnOnce(&AtomicUsize) -> Output + Send + 'static>(&mut self, ctx: &egui::Context, label: &str, total_fights: usize, f: F) {
        if self.job.is_some() || self.live.as_ref().is_some_and(|r| r.running()) { return; }
        let done = Arc::new(AtomicUsize::new(0));
        let out = Arc::new(Mutex::new(None));
        let (d2, o2, c2) = (done.clone(), out.clone(), ctx.clone());
        std::thread::spawn(move || {
            let t = Instant::now();
            let r = f(&d2);
            let rate = d2.load(Ordering::Relaxed) as f64 / t.elapsed().as_secs_f64().max(1e-6);
            *o2.lock().unwrap() = Some((r, rate));
            c2.request_repaint();
        });
        self.job = Some(Job { label: label.into(), done, total: total_fights, started: Instant::now(), out });
    }

    fn fights_per_team(&self) -> usize {
        let d = self.data.as_ref().unwrap();
        d.team_power.foes.len() * d.team_power.steps as usize
    }

    fn start_balance(&mut self, ctx: &egui::Context) {
        let Some(ev) = self.eval.clone() else { return };
        let evo = self.evo;
        let per = self.fights_per_team();
        let n = ev.lock().unwrap().list.len();
        self.start(ctx, "Measuring every hero", n * per, move |done| {
            let counter = AtomicUsize::new(0);
            let mut guard = ev.lock().unwrap();
            let e: &mut Evaluator = &mut guard;
            let st = std::thread::scope(|s| {
                let h = s.spawn(|| e.strengths(&[], evo.arg(), Some(&counter)));
                while !h.is_finished() { done.store(counter.load(Ordering::Relaxed) * per, Ordering::Relaxed); std::thread::sleep(std::time::Duration::from_millis(50)); }
                h.join().unwrap()
            });
            done.store(st.len() * per, Ordering::Relaxed);
            let r = RAW;
            Output::Balance { report: power::report(&e.base, &e.list, &st, &r), evo }
        });
    }

    fn change_list(&self) -> Vec<(String, f64)> {
        self.changes.iter().map(|c| (key_of(c), c.value)).collect()
    }

    fn start_compare(&mut self, ctx: &egui::Context) {
        let Some(ev) = self.eval.clone() else { return };
        let (evo, changes, per) = (self.evo, self.change_list(), self.fights_per_team());
        let n = ev.lock().unwrap().list.len();
        self.start(ctx, "Trying your changes", 2 * n * per, move |done| {
            let counter = AtomicUsize::new(0);
            let mut guard = ev.lock().unwrap();
            let e: &mut Evaluator = &mut guard;
            let (before, after) = std::thread::scope(|s| {
                let h = s.spawn(|| {
                    let b = e.strengths(&[], evo.arg(), Some(&counter));
                    let a = e.strengths(&changes, evo.arg(), Some(&counter));
                    (b, a)
                });
                while !h.is_finished() { done.store(counter.load(Ordering::Relaxed) * per, Ordering::Relaxed); std::thread::sleep(std::time::Duration::from_millis(50)); }
                h.join().unwrap()
            });
            let r = RAW;
            let d2 = e.data_with(&changes);
            Output::Compare { before: power::report(&e.base, &e.list, &before, &r), after: power::report(&d2, &e.list, &after, &r), evo, changes }
        });
    }

    fn start_best(&mut self, ctx: &egui::Context) {
        let (Some(d), Some(ev)) = (self.data.clone(), self.eval.clone()) else { return };
        let (evo, threads) = (self.evo, self.threads);
        let f = search::Filters { must: self.best_must.clone(), never: self.best_never.clone(), rank: self.best_rank };
        let pool = self.heroes.clone();
        self.stop.store(0, Ordering::Relaxed);
        let stop = self.stop.clone();
        self.start(ctx, "Searching for the best teams", 0, move |done| {
            let t0 = Instant::now();
            // 1. the random teams (results are reused from the balance table when it ran with this evolution)
            let (list, st) = { let mut e = ev.lock().unwrap(); let st = e.strengths(&[], evo.arg(), None); (e.list.clone(), st) };
            let mut random: Vec<search::Found> = list.iter().zip(&st).filter(|(t, _)| f.allows(t))
                .map(|(t, s)| search::Found { team: search::members(t), s: *s, score: f.rank.score(s) }).collect();
            random.sort_by(|a, b| b.score.partial_cmp(&a.score).unwrap_or(std::cmp::Ordering::Equal));
            random.truncate(25);
            // 2. climb from the 12 best random teams (made to fit the filters)
            let mut order: Vec<usize> = (0..list.len()).collect();
            order.sort_by(|&a, &b| f.rank.score(&st[b]).partial_cmp(&f.rank.score(&st[a])).unwrap_or(std::cmp::Ordering::Equal));
            let mut starts: Vec<[String; 5]> = Vec::new();
            for i in order {
                if let Some(t) = search::repair(&search::members(&list[i]), &pool, &f) { if !starts.contains(&t) { starts.push(t); } }
                if starts.len() >= 12 { break; }
            }
            let mut m = search::Measurer::new(&d, evo.arg(), threads, done);
            for (t, s) in list.iter().zip(&st) { m.memo.insert(search::members(t), *s); }
            let found = search::search(&mut m, &pool, &f, starts, &stop);
            let measured = m.memo.len();
            Output::Best { random, found, evo, rank: f.rank, measured, secs: t0.elapsed().as_secs_f64() }
        });
    }

    fn team_layout(&self) -> Layout {
        Layout { rows: [self.team[..2].to_vec(), Vec::new(), self.team[2..].to_vec()] }
    }

    fn start_team(&mut self, ctx: &egui::Context) {
        let (Some(d), Some(ev)) = (self.data.clone(), self.eval.clone()) else { return };
        let (evo, team, per) = (self.evo, self.team_layout(), self.fights_per_team());
        self.start(ctx, "Measuring your team", per, move |done| {
            let s = Setup::new(&d, evo.arg());
            let foes = power::foes(&d);
            let st = power::strength(&d, &s, &team, &foes, &mut None);
            done.store(per, Ordering::Relaxed);
            // Compare with the random teams (their results are cached after the balance table ran)
            let mut e = ev.lock().unwrap();
            let all = e.strengths(&[], evo.arg(), None);
            let w = [0.4, 0.4, 0.2];
            let score = |x: &[f64; 3]| (0..3).map(|g| w[g] * x[g]).sum::<f64>();
            let mine = score(&st);
            let avg = all.iter().map(|x| score(x)).sum::<f64>() / all.len().max(1) as f64;
            let beats = all.iter().filter(|x| score(x) < mine).count() as f64 / all.len().max(1) as f64;
            Output::Team { s: st, score: mine - avg, beats: Some(beats), evo }
        });
    }

    fn start_fight(&mut self, ctx: &egui::Context) {
        let Some(d) = self.data.clone() else { return };
        let (evo, team, scale) = (self.evo, self.team_layout(), self.scale);
        let Some((label, fi)) = self.foes.get(self.foe_pick).cloned() else { return };
        self.start(ctx, "Playing the fight", 1, move |done| {
            let foes = power::foes(&d);
            let log = play_fight(&d, evo, &team, &foes[fi], scale, format!("{} vs {label} (enemies x{scale:.2})", team.rows.iter().flatten().cloned().collect::<Vec<_>>().join(", ")));
            done.store(1, Ordering::Relaxed);
            Output::Fight(log)
        });
    }

    fn finish_job(&mut self) {
        let Some(job) = &self.job else { return };
        let Some((out, _rate)) = job.out.lock().unwrap().take() else { return };
        self.job = None;
        match out {
            Output::Balance { report, evo } => self.balance = Some((report, evo)),
            Output::Compare { before, after, evo, changes } => self.compare = Some((before, after, evo, changes)),
            Output::Team { s, score, beats, evo } => self.team_result = Some((s, score, beats, evo)),
            Output::Fight(log) => { self.fight_turn = log.turns.len().saturating_sub(1); self.fight = Some(log); }
            Output::Best { random, found, evo, rank, measured, secs } => self.best = Some((random, found, evo, rank, measured, secs)),
        }
    }
}

fn key_of(c: &Change) -> String {
    if c.scope == "HeroData" { format!("HeroData.{}.{}", c.target, c.field) } else { format!("{}.{}", c.scope, c.field) }
}

fn rarity_color(r: &str) -> Color32 {
    match r {
        "Common" => Color32::from_rgb(160, 160, 160),
        "Rare" => Color32::from_rgb(80, 150, 255),
        "Epic" => Color32::from_rgb(180, 100, 255),
        "Legendary" => Color32::from_rgb(255, 170, 40),
        "Mythic" => Color32::from_rgb(255, 80, 120),
        _ => Color32::GRAY,
    }
}

/// A bar centred on zero: green to the right (stronger), red to the left (weaker).
fn value_bar(ui: &mut egui::Ui, v: f64, range: f64) {
    let (rect, _) = ui.allocate_exact_size(egui::vec2(160.0, 14.0), egui::Sense::hover());
    let p = ui.painter();
    p.rect_filled(rect, 2.0, ui.visuals().extreme_bg_color);
    let mid = rect.center().x;
    let frac = (v / range.max(1e-9)).clamp(-1.0, 1.0) as f32;
    let x = mid + frac * rect.width() / 2.0;
    let bar = egui::Rect::from_min_max(egui::pos2(mid.min(x), rect.top() + 2.0), egui::pos2(mid.max(x), rect.bottom() - 2.0));
    p.rect_filled(bar, 1.0, if v >= 0.0 { Color32::from_rgb(70, 190, 110) } else { Color32::from_rgb(220, 80, 80) });
    p.line_segment([egui::pos2(mid, rect.top()), egui::pos2(mid, rect.bottom())], (1.0, ui.visuals().weak_text_color()));
}

/// Results are on a log scale (how much the enemies can be scaled up before the team loses);
/// shown as a percentage: +10% = beats enemies 10% stronger.
fn pct(v: f64) -> String { format!("{:+.1}%", (v.exp() - 1.0) * 100.0) }

/// Campaign, PvP and bosses added up 40/40/20 on their own scale (no averaging by spread), so a hero's
/// number reads directly as "% stronger enemies its teams beat".
const RAW: [f64; 6] = [0.0, 1.0, 0.0, 1.0, 0.0, 1.0];

impl eframe::App for App {
    fn ui(&mut self, ui: &mut egui::Ui, _frame: &mut eframe::Frame) {
        let ctx = ui.ctx().clone();
        let status = self.status.lock().unwrap().clone();
        if status.phase == Phase::Restarting { ctx.send_viewport_cmd(egui::ViewportCommand::Close); }
        if status.phase == Phase::Ready && !self.loaded { self.load(&ctx); }
        self.finish_job();
        self.check_settled(&ctx);
        if self.job.is_some() || status.checking { ctx.request_repaint_after(std::time::Duration::from_millis(100)); }

        egui::Panel::top("top").show(ui, |ui| {
            ui.add_space(6.0);
            ui.horizontal(|ui| {
                ui.heading(RichText::new("Riftfall Battle Sim").strong());
                ui.separator();
                match status.phase {
                    Phase::Working | Phase::Restarting => { ui.spinner(); ui.label(&status.step); }
                    Phase::Failed => { ui.colored_label(Color32::from_rgb(230, 90, 90), &status.step); }
                    Phase::Ready => {
                        ui.label(RichText::new(format!("Game: {}", short(&status.commit, 70))).weak()).on_hover_text(&status.commit);
                        if status.new_commits > 0 { ui.colored_label(Color32::from_rgb(90, 200, 120), format!("{} new", status.new_commits)); }
                    }
                }
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    match (&status.check, status.checking) {
                        (_, true) => { ui.label("Checking it matches the game..."); ui.spinner(); }
                        (Some(Ok(n)), _) => { ui.colored_label(Color32::from_rgb(90, 200, 120), format!("✔ Matches the game ({n} fights)")); }
                        (Some(Err(_)), _) => { if ui.add(egui::Button::new(RichText::new("✖ Differs from the game").color(Color32::from_rgb(230, 90, 90)))).clicked() { self.tab = Tab::Updates; } }
                        _ => {}
                    }
                });
            });
            ui.add_space(4.0);
            ui.horizontal(|ui| {
                for (t, name) in [(Tab::Balance, "Hero balance"), (Tab::Best, "Best teams"), (Tab::Live, "Timed run"), (Tab::Auto, "Auto balance"), (Tab::Explore, "Explorer"), (Tab::Changes, "Try changes"), (Tab::Team, "Team tester"), (Tab::Fight, "Watch a fight"), (Tab::Updates, "Updates")] {
                    ui.selectable_value(&mut self.tab, t, RichText::new(name).size(15.0));
                }
                ui.separator();
                ui.label("Evolution:");
                egui::ComboBox::from_id_salt("evo").selected_text(self.evo.label()).show_ui(ui, |ui| {
                    for e in [Evo::None, Evo::A, Evo::B] { ui.selectable_value(&mut self.evo, e, e.label()); }
                });
            });
            ui.add_space(4.0);
        });

        if let Some(job) = &self.job {
            let (label, done, total, secs) = (job.label.clone(), job.done.load(Ordering::Relaxed), job.total, job.started.elapsed().as_secs_f64());
            egui::Panel::bottom("job").show(ui, |ui| {
                ui.horizontal(|ui| {
                    ui.spinner();
                    ui.label(&label);
                    if total == 0 { ui.label(format!("{:.1}M fights played", done as f64 / 1e6)); }
                    else { ui.add(egui::ProgressBar::new(done as f32 / total.max(1) as f32).desired_width(300.0).show_percentage()); }
                    if secs > 0.3 && done > 0 { ui.label(RichText::new(format!("{:.0}k fights/s", done as f64 / secs / 1000.0)).weak()); }
                    if label.starts_with("Searching") && ui.button("Stop").clicked() { self.stop.store(1, Ordering::Relaxed); }
                });
            });
        }

        egui::CentralPanel::default().show(ui, |ui| {
            if !self.loaded && self.tab != Tab::Updates {
                ui.add_space(40.0);
                ui.vertical_centered(|ui| {
                    if status.phase == Phase::Failed {
                        ui.colored_label(Color32::from_rgb(230, 90, 90), RichText::new(&status.step).size(16.0));
                        ui.label("Open the Updates tab for details.");
                    } else {
                        ui.spinner();
                        ui.label(RichText::new(&status.step).size(16.0));
                    }
                });
                return;
            }
            match self.tab {
                Tab::Balance => self.balance_tab(ui, &ctx),
                Tab::Best => self.best_tab(ui, &ctx),
                Tab::Explore => { egui::ScrollArea::vertical().id_salt("explore_scroll").show(ui, |ui| self.explore_tab(ui, &ctx)); }
                Tab::Auto => { egui::ScrollArea::vertical().id_salt("auto_scroll").show(ui, |ui| self.auto_tab(ui, &ctx)); }
                Tab::Live => { egui::ScrollArea::vertical().id_salt("live_scroll").show(ui, |ui| self.live_tab(ui, &ctx)); }
                Tab::Changes => self.changes_tab(ui, &ctx),
                Tab::Team => self.team_tab(ui, &ctx),
                Tab::Fight => self.fight_tab(ui, &ctx),
                Tab::Updates => updates_tab(ui, &status, &self.paths),
            }
        });
    }
}

impl App {
    fn balance_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        ui.horizontal(|ui| {
            let n = self.eval.as_ref().map_or(0, |e| e.lock().map(|e| e.list.len()).unwrap_or(0));
            if ui.add_enabled(self.idle(), egui::Button::new("▶ Measure all heroes")).clicked() { self.start_balance(ctx); }
            ui.label(RichText::new(format!("{n} random teams x {} fights each, real rules and Smart Auto", self.fights_per_team())).weak());
        });
        let Some((r, evo)) = &self.balance else { return };
        if *evo != self.evo { ui.colored_label(Color32::from_rgb(230, 180, 60), format!("Showing: {}. Press Measure for the evolution picked above.", evo.label())); }
        ui.horizontal(|ui| {
            ui.label(format!("Average team beats campaign enemies x{:.2} as strong", r.camp.exp()));
            ui.separator();
            ui.label(format!("Best 2% of teams without Mythics that have a Legendary: {:.0}%", r.cores * 100.0));
        });
        ui.label(RichText::new("Strength = how much stronger the enemies can be, compared with an average team, for teams with this hero in them (campaign 40%, PvP 40%, bosses 20%). Best teams = the same for this hero's best 3% of teams. Top 2% = share of the strongest 2% of teams (without Timekeeper) that include the hero.").weak().small());
        ui.add_space(4.0);
        let mut rows: Vec<&power::HeroRow> = r.heroes.iter().collect();
        let (col, desc) = self.sort;
        rows.sort_by(|a, b| {
            let o = match col {
                0 => a.name.cmp(&b.name),
                1 => rarity_rank(&a.rarity).cmp(&rarity_rank(&b.rarity)).then(a.name.cmp(&b.name)),
                2 => a.value.partial_cmp(&b.value).unwrap_or(std::cmp::Ordering::Equal),
                3 => a.top.partial_cmp(&b.top).unwrap_or(std::cmp::Ordering::Equal),
                _ => a.share.partial_cmp(&b.share).unwrap_or(std::cmp::Ordering::Equal),
            };
            if desc { o.reverse() } else { o }
        });
        let range = rows.iter().map(|h| h.value.abs()).fold(0.0, f64::max);
        let mut new_sort = self.sort;
        let header = |ui: &mut egui::Ui, i: usize, name: &str, s: &mut (usize, bool)| {
            let arrow = if s.0 == i { if s.1 { " ⏷" } else { " ⏶" } } else { "" };
            if ui.button(RichText::new(format!("{name}{arrow}")).strong()).clicked() { *s = if s.0 == i { (i, !s.1) } else { (i, i >= 2) }; }
        };
        TableBuilder::new(ui).striped(true).column(Column::exact(130.0)).column(Column::exact(90.0)).column(Column::exact(250.0))
            .column(Column::exact(110.0)).column(Column::exact(90.0)).column(Column::remainder())
            .header(26.0, |mut h| {
                h.col(|ui| header(ui, 0, "Hero", &mut new_sort));
                h.col(|ui| header(ui, 1, "Rarity", &mut new_sort));
                h.col(|ui| header(ui, 2, "Strength", &mut new_sort));
                h.col(|ui| header(ui, 3, "Best teams", &mut new_sort));
                h.col(|ui| header(ui, 4, "Top 2%", &mut new_sort));
                h.col(|ui| { ui.label(RichText::new("Teams").strong()); });
            })
            .body(|body| {
                body.rows(22.0, rows.len(), |mut row| {
                    let h = rows[row.index()];
                    row.col(|ui| { ui.label(RichText::new(&h.name).strong()); });
                    row.col(|ui| { ui.colored_label(rarity_color(&h.rarity), &h.rarity); });
                    row.col(|ui| { ui.horizontal(|ui| { value_bar(ui, h.value, range); ui.label(pct(h.value)); }); });
                    row.col(|ui| { ui.label(if h.top.is_finite() { pct(h.top - r.mu) } else { "-".into() }); });
                    row.col(|ui| { ui.label(format!("{:.0}%", h.share * 100.0)); });
                    row.col(|ui| { ui.label(RichText::new(h.teams.to_string()).weak()); });
                });
            });
        self.sort = new_sort;
        if !r.pairs.is_empty() {
            ui.add_space(6.0);
            ui.label(RichText::new("Mythic pairs (extra strength when both are in the same team):").strong());
            ui.horizontal_wrapped(|ui| { for (a, b, v) in &r.pairs { ui.label(format!("{a} + {b}: {}", pct(*v))); ui.separator(); } });
        }
    }

    fn best_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        ui.label("Finds the strongest teams of 5. It starts from the best random teams and keeps making the single change that helps most (swap a hero for any other, or swap a front and a back hero) until nothing helps. Every number is a full, exact measurement.");
        ui.horizontal(|ui| {
            ui.label("Rank by:");
            egui::ComboBox::from_id_salt("rank").width(280.0).selected_text(self.best_rank.label()).show_ui(ui, |ui| {
                for r in [search::RankBy::Overall, search::RankBy::Campaign, search::RankBy::Pvp, search::RankBy::Boss] { ui.selectable_value(&mut self.best_rank, r, r.label()); }
            });
        });
        let heroes = self.heroes.clone();
        for (label, which) in [("Must include:", 0), ("Leave out:", 1)] {
            ui.horizontal_wrapped(|ui| {
                ui.label(label);
                let list = if which == 0 { &mut self.best_must } else { &mut self.best_never };
                let mut remove = None;
                for (i, h) in list.iter().enumerate() { if ui.small_button(format!("{h} ✖")).clicked() { remove = Some(i); } }
                if let Some(i) = remove { list.remove(i); }
                let mut pick = String::new();
                egui::ComboBox::from_id_salt(("pick", which)).width(140.0).selected_text("+ add hero").show_ui(ui, |ui| {
                    for h in &heroes { if !list.contains(h) { ui.selectable_value(&mut pick, h.clone(), h); } }
                });
                if !pick.is_empty() && !(which == 0 && list.len() >= 5) { list.push(pick); }
            });
        }
        ui.horizontal(|ui| {
            if ui.add_enabled(self.idle(), egui::Button::new("▶ Find best teams")).clicked() { self.start_best(ctx); }
            ui.label(RichText::new(self.evo.label()).weak());
        });
        let Some((random, found, evo, rank, measured, secs)) = &self.best else { return };
        ui.separator();
        ui.label(RichText::new(format!("{} · ranked by {} · {measured} teams measured in {secs:.1}s", evo.label(), rank.label())).weak());
        let mut use_team: Option<[String; 5]> = None;
        let mut table = |ui: &mut egui::Ui, id: &str, rows: &Vec<search::Found>| {
            ui.push_id(id, |ui| {
                TableBuilder::new(ui).striped(true).column(Column::exact(30.0)).column(Column::exact(200.0)).column(Column::exact(300.0))
                    .column(Column::exact(80.0)).column(Column::exact(80.0)).column(Column::exact(80.0)).column(Column::exact(80.0)).column(Column::remainder())
                    .vscroll(false)
                    .header(24.0, |mut h| {
                        for n in ["#", "Front", "Back", "Overall", "Campaign", "PvP", "Bosses", ""] { h.col(|ui| { ui.label(RichText::new(n).strong()); }); }
                    })
                    .body(|body| {
                        body.rows(22.0, rows.len(), |mut row| {
                            let i = row.index();
                            let x = &rows[i];
                            row.col(|ui| { ui.label((i + 1).to_string()); });
                            row.col(|ui| { ui.label(RichText::new(x.team[..2].join(", ")).strong()); });
                            row.col(|ui| { ui.label(RichText::new(x.team[2..].join(", ")).strong()); });
                            row.col(|ui| { ui.label(RichText::new(format!("x{:.2}", (0.4 * x.s[0] + 0.4 * x.s[1] + 0.2 * x.s[2]).exp())).color(Color32::from_rgb(90, 200, 120))); });
                            row.col(|ui| { ui.label(format!("x{:.2}", x.s[0].exp())); });
                            row.col(|ui| { ui.label(format!("x{:.2}", x.s[1].exp())); });
                            row.col(|ui| { ui.label(format!("x{:.2}", x.s[2].exp())); });
                            row.col(|ui| { if ui.small_button("Use").on_hover_text("Put this team in Team tester and Watch a fight").clicked() { use_team = Some(x.team.clone()); } });
                        });
                    });
            });
        };
        ui.label(RichText::new("x numbers = how much stronger the enemies can be before the team loses (overall = 40/40/20 mix).").weak().small());
        egui::ScrollArea::vertical().auto_shrink([false, false]).show(ui, |ui| {
            ui.label(RichText::new("Best teams found by the search").strong().size(15.0));
            table(ui, "found", found);
            ui.add_space(8.0);
            ui.label(RichText::new("Best of the random teams (for comparison)").strong());
            table(ui, "random", random);
        });
        if let Some(t) = use_team { self.team = t; self.tab = Tab::Team; }
    }

    fn changes_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        let Some(d) = self.data.clone() else { return };
        ui.label("Change any numbers, then press Try. Every hero is measured before and after, on the same random teams. Nothing here changes the game.");
        ui.add_space(4.0);
        let mut remove = None;
        for (i, c) in self.changes.iter_mut().enumerate() {
            ui.horizontal(|ui| {
                egui::ComboBox::from_id_salt(("scope", i)).width(110.0).selected_text(scope_label(&c.scope)).show_ui(ui, |ui| {
                    for s in ["HeroData", "Effects", "Tuning", "Evolutions", "SmartAuto"] {
                        if ui.selectable_value(&mut c.scope, s.to_string(), scope_label(s)).clicked() { c.field.clear(); }
                    }
                });
                if c.scope == "HeroData" {
                    egui::ComboBox::from_id_salt(("hero", i)).width(130.0).selected_text(&c.target).show_ui(ui, |ui| {
                        for h in &self.heroes { if ui.selectable_value(&mut c.target, h.clone(), h).clicked() { c.field.clear(); } }
                    });
                }
                let fields = fields_for(&d, c);
                if !fields.iter().any(|f| f.0 == c.field) {
                    if let Some(f) = fields.first() { c.field = f.0.clone(); c.value = f.2; }
                }
                let current = fields.iter().find(|f| f.0 == c.field).cloned();
                egui::ComboBox::from_id_salt(("field", i)).width(230.0).selected_text(current.as_ref().map_or(String::new(), |f| f.1.clone())).show_ui(ui, |ui| {
                    for f in &fields { if ui.selectable_label(c.field == f.0, &f.1).clicked() { c.field = f.0.clone(); c.value = f.2; } }
                });
                if let Some(f) = &current { ui.label(RichText::new(format!("now {}", trim(f.2))).weak()); }
                ui.label("→");
                let sp = drag_speed(c.value);
                ui.add(egui::DragValue::new(&mut c.value).speed(sp));
                if ui.small_button("✖").clicked() { remove = Some(i); }
            });
        }
        if let Some(i) = remove { self.changes.remove(i); }
        ui.horizontal(|ui| {
            if ui.button("+ Add a change").clicked() {
                let target = self.changes.last().map_or_else(|| self.heroes.first().cloned().unwrap_or_default(), |c| c.target.clone());
                self.changes.push(Change { scope: "HeroData".into(), target, field: String::new(), value: 0.0 });
            }
            if ui.add_enabled(self.idle() && !self.changes.is_empty(), egui::Button::new("▶ Try")).clicked() { self.start_compare(ctx); }
        });
        let Some((before, after, evo, changes)) = &self.compare else { return };
        ui.separator();
        ui.label(RichText::new(format!("Result for: {}  ({})", changes.iter().map(|(k, v)| format!("{k} = {}", trim(*v))).collect::<Vec<_>>().join(", "), evo.label())).strong());
        ui.label(format!("Average team beats campaign enemies x{:.2} → x{:.2} as strong", before.camp.exp(), after.camp.exp()));
        let mut rows: Vec<(&power::HeroRow, &power::HeroRow)> = before.heroes.iter().zip(&after.heroes).collect();
        rows.sort_by(|a, b| (b.1.value - b.0.value).abs().partial_cmp(&(a.1.value - a.0.value).abs()).unwrap_or(std::cmp::Ordering::Equal));
        let range = rows.iter().map(|(_, a)| a.value.abs()).fold(0.0, f64::max);
        TableBuilder::new(ui).striped(true).column(Column::exact(130.0)).column(Column::exact(90.0)).column(Column::exact(90.0))
            .column(Column::exact(250.0)).column(Column::exact(90.0)).column(Column::remainder())
            .header(24.0, |mut h| {
                for n in ["Hero", "Rarity", "Before", "After", "Change", "Top 2% before → after"] { h.col(|ui| { ui.label(RichText::new(n).strong()); }); }
            })
            .body(|body| {
                body.rows(22.0, rows.len(), |mut row| {
                    let (b, a) = rows[row.index()];
                    let delta = a.value - b.value;
                    row.col(|ui| { ui.label(RichText::new(&b.name).strong()); });
                    row.col(|ui| { ui.colored_label(rarity_color(&b.rarity), &b.rarity); });
                    row.col(|ui| { ui.label(pct(b.value)); });
                    row.col(|ui| { ui.horizontal(|ui| { value_bar(ui, a.value, range); ui.label(pct(a.value)); }); });
                    row.col(|ui| {
                        let c = if delta.abs() < 0.0005 { ui.visuals().weak_text_color() } else if delta > 0.0 { Color32::from_rgb(90, 200, 120) } else { Color32::from_rgb(230, 90, 90) };
                        ui.colored_label(c, pct(delta));
                    });
                    row.col(|ui| { ui.label(format!("{:.0}% → {:.0}%", b.share * 100.0, a.share * 100.0)); });
                });
            });
    }

    fn team_picker(&mut self, ui: &mut egui::Ui) {
        ui.horizontal(|ui| {
            for (i, slot) in self.team.iter_mut().enumerate() {
                if i == 0 { ui.label(RichText::new("Front:").strong()); }
                if i == 2 { ui.separator(); ui.label(RichText::new("Back:").strong()); }
                egui::ComboBox::from_id_salt(("slot", i)).width(120.0).selected_text(slot.as_str()).show_ui(ui, |ui| {
                    for h in &self.heroes { ui.selectable_value(slot, h.clone(), h); }
                });
            }
        });
    }

    fn team_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        ui.label("Pick a team of 5 and measure it against the same opponents the balance table uses.");
        self.team_picker(ui);
        let dup = { let mut t = self.team.to_vec(); t.sort(); t.dedup(); t.len() < 5 };
        ui.horizontal(|ui| {
            if ui.add_enabled(self.idle() && !dup, egui::Button::new("▶ Measure team")).clicked() { self.start_team(ctx); }
            if dup { ui.colored_label(Color32::from_rgb(230, 180, 60), "Each hero can only be in the team once."); }
        });
        if let Some((s, score, beats, evo)) = &self.team_result {
            ui.separator();
            ui.label(RichText::new(evo.label()).weak());
            egui::Grid::new("team").num_columns(2).spacing([24.0, 6.0]).show(ui, |ui| {
                ui.label("Campaign (how much tougher enemies it can beat)"); ui.label(RichText::new(format!("x{:.2}", s[0].exp())).strong()); ui.end_row();
                ui.label("PvP (how much stronger the PvP panel can be)"); ui.label(RichText::new(format!("x{:.2}", s[1].exp())).strong()); ui.end_row();
                ui.label("Bosses (how much stronger the bosses can be)"); ui.label(RichText::new(format!("x{:.2}", s[2].exp())).strong()); ui.end_row();
                ui.label("Overall, compared with an average random team"); ui.label(RichText::new(pct(*score)).strong()); ui.end_row();
                if let Some(b) = beats { ui.label("Stronger than"); ui.label(RichText::new(format!("{:.1}% of random teams", b * 100.0)).strong()); ui.end_row(); }
            });
        }
    }

    fn fight_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        ui.label("Play one fight with your team (from Team tester) and watch every turn.");
        self.team_picker(ui);
        ui.horizontal(|ui| {
            ui.label("Against:");
            let sel = self.foes.get(self.foe_pick).map_or(String::new(), |f| f.0.clone());
            egui::ComboBox::from_id_salt("foe").width(420.0).selected_text(sel).show_ui(ui, |ui| {
                for (i, (name, _)) in self.foes.iter().enumerate() { ui.selectable_value(&mut self.foe_pick, i, name); }
            });
            ui.label("Enemy strength x");
            ui.add(egui::DragValue::new(&mut self.scale).speed(0.01).range(0.05..=50.0));
            if ui.add_enabled(self.idle(), egui::Button::new("▶ Fight")).clicked() { self.start_fight(ctx); }
        });
        let Some(log) = &self.fight else { return };
        ui.separator();
        ui.label(RichText::new(&log.title).strong());
        ui.label(RichText::new(&log.result).size(16.0).color(if log.result.contains("wins") { Color32::from_rgb(90, 200, 120) } else { Color32::from_rgb(230, 90, 90) }));
        let last = log.turns.len() - 1;
        ui.horizontal(|ui| {
            if ui.button("⏮").clicked() { self.fight_turn = 0; }
            if ui.button("◀").clicked() { self.fight_turn = self.fight_turn.saturating_sub(1); }
            ui.add(egui::Slider::new(&mut self.fight_turn, 0..=last).text("turn"));
            if ui.button("▶").clicked() { self.fight_turn = (self.fight_turn + 1).min(last); }
            if ui.button("⏭").clicked() { self.fight_turn = last; }
        });
        let t = &log.turns[self.fight_turn.min(last)];
        ui.label(RichText::new(if t.turn == 0 { "Start of the fight".to_string() } else { format!("Round {}, turn {}: {} {}", t.round, t.turn, t.actor, t.action) }).size(15.0));
        ui.columns(2, |cols| {
            for (ci, side) in [(0usize, P), (1, battle_sim::engine::E)] {
                let ui = &mut cols[ci];
                ui.label(RichText::new(if side == P { "Your team" } else { "Enemies" }).strong());
                for u in t.units.iter().filter(|u| u.side == side) {
                    ui.horizontal(|ui| {
                        ui.add_sized([110.0, 18.0], egui::Label::new(if u.alive { RichText::new(&u.name) } else { RichText::new(&u.name).strikethrough().weak() }));
                        let f = (u.hp / u.max.max(1.0)).clamp(0.0, 1.0) as f32;
                        ui.add(egui::ProgressBar::new(f).desired_width(150.0).fill(if f > 0.5 { Color32::from_rgb(70, 170, 90) } else if f > 0.25 { Color32::from_rgb(210, 170, 50) } else { Color32::from_rgb(200, 70, 70) })
                            .text(format!("{:.0} / {:.0}", u.hp.max(0.0), u.max)));
                        if u.shield > 0.0 { ui.label(RichText::new(format!("+{:.0}", u.shield)).color(Color32::from_rgb(120, 180, 255))); }
                        for tag in &u.tags { if *tag != "Shield" { ui.label(RichText::new(*tag).small().color(tag_color(tag))); } }
                    });
                }
            }
        });
        ui.separator();
        egui::ScrollArea::vertical().auto_shrink([false, false]).show(ui, |ui| {
            for (i, t) in log.turns.iter().enumerate().skip(1) {
                let text = format!("R{} T{}  {} {}", t.round, t.turn, t.actor, t.action);
                if ui.selectable_label(i == self.fight_turn, text).clicked() { self.fight_turn = i; }
            }
        });
    }
}

fn updates_tab(ui: &mut egui::Ui, st: &update::Status, p: &Paths) {
    ui.label(RichText::new("Every time it opens, the app gets the newest game files from GitHub (main), rebuilds itself if the fight code changed, reads the hero numbers straight from the game code, and plays random fights in both the game code and here to check they match.").weak());
    ui.add_space(4.0);
    ui.label(format!("Game version: {}", st.commit));
    match &st.check {
        Some(Ok(n)) => { ui.colored_label(Color32::from_rgb(90, 200, 120), format!("✔ {n} random fights played exactly the same here as in the game code.")); }
        Some(Err(e)) => { ui.colored_label(Color32::from_rgb(230, 90, 90), format!("✖ {e}")); }
        None => {}
    }
    ui.label(RichText::new(format!("App folder: {}", p.root.display())).weak());
    ui.separator();
    egui::ScrollArea::vertical().auto_shrink([false, false]).show(ui, |ui| {
        for l in &st.log { ui.label(l); }
    });
}

fn tag_color(t: &str) -> Color32 {
    match t {
        "Burn" => Color32::from_rgb(255, 130, 50), "Poison" => Color32::from_rgb(120, 200, 70), "Mark" => Color32::from_rgb(230, 80, 80),
        "Chill" | "Frozen" => Color32::from_rgb(120, 200, 255), "Rally" => Color32::from_rgb(255, 200, 60), "Regen" => Color32::from_rgb(90, 220, 150),
        "Trapped" => Color32::from_rgb(200, 160, 255), _ => Color32::GRAY,
    }
}

fn rarity_rank(r: &str) -> u8 { match r { "Common" => 0, "Rare" => 1, "Epic" => 2, "Legendary" => 3, "Mythic" => 4, _ => 5 } }
fn scope_label(s: &str) -> &'static str {
    match s { "HeroData" => "Hero", "Effects" => "Effect", "Tuning" => "Fight tuning", "Evolutions" => "Evolution tuning", _ => "Smart Auto weight" }
}
fn trim(v: f64) -> String { let s = format!("{v:.4}"); s.trim_end_matches('0').trim_end_matches('.').to_string() }
fn drag_speed(v: f64) -> f64 { if v.abs() >= 50.0 { 1.0 } else if v.abs() >= 5.0 { 0.1 } else { 0.01 } }

/// (key part, label, current value) for each number a change can set.
pub fn fields_for(d: &Data, c: &Change) -> Vec<(String, String, f64)> {
    let map = |m: &std::collections::HashMap<String, f64>| {
        let mut v: Vec<(String, String, f64)> = m.iter().map(|(k, x)| (k.clone(), k.clone(), *x)).collect();
        v.sort_by(|a, b| a.0.cmp(&b.0));
        v
    };
    match c.scope.as_str() {
        "Effects" => map(&d.effects),
        "Tuning" => map(&d.tuning),
        "Evolutions" => map(&d.evo_tuning),
        "SmartAuto" => map(&d.raw_weights),
        _ => {
            let Some(&i) = d.heroes.get(&c.target) else { return Vec::new() };
            let x = &d.defs[i];
            let mut v = vec![("hp".into(), "Health".into(), x.hp), ("atk".into(), "Attack".into(), x.atk), ("spd".into(), "Speed".into(), x.spd)];
            if x.has_value { v.push(("passive.value".into(), format!("Passive {:?}: value", x.passive), x.value)); }
            if x.team != 0.0 { v.push(("passive.team".into(), format!("Passive {:?}: team bonus", x.passive), x.team)); }
            if x.has_turns { v.push(("passive.turns".into(), format!("Passive {:?}: turns", x.passive), x.turns)); }
            if x.ambush_value != 0.0 { v.push(("passive.ambushValue".into(), "First-strike bonus".into(), x.ambush_value)); }
            for (n, a) in x.abilities.iter().enumerate() {
                if a.has_value { v.push((format!("abilities.{}.value", n + 1), format!("{:?}: value", a.id), a.value)); }
                v.push((format!("abilities.{}.cooldown", n + 1), format!("{:?}: cooldown", a.id), a.cooldown as f64));
            }
            v
        }
    }
}

fn short(s: &str, n: usize) -> String { if s.chars().count() <= n { s.to_string() } else { s.chars().take(n).collect::<String>() + "..." } }

// ---- Timed run tab ----------------------------------------------------------------------------

impl App {
    fn idle(&self) -> bool {
        self.job.is_none() && !self.live.as_ref().is_some_and(|r| r.running()) && !self.ex.as_ref().is_some_and(|e| e.lock().unwrap().running)
    }

    fn live_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        use egui_plot::{Bar, BarChart, Line, Plot, PlotPoints};
        ui.label("Plays fresh random teams on every core for as long as you choose. Each team gets the same exact measurement as the Hero balance tab. The charts and the table update live, and the longer it runs, the smaller the margin of error.");
        let running = self.live.as_ref().is_some_and(|r| r.running());
        ui.horizontal(|ui| {
            ui.label("Run for");
            ui.add_enabled(!running, egui::DragValue::new(&mut self.live_minutes).range(0.1..=1440.0).speed(0.5).max_decimals(1).suffix(" min"));
            for m in [1.0, 5.0, 15.0, 30.0, 60.0] {
                if ui.add_enabled(!running, egui::Button::new(if m < 60.0 { format!("{m:.0} min") } else { "1 hour".into() })).clicked() { self.live_minutes = m; }
            }
            ui.separator();
            if running {
                if ui.button("■ Stop").clicked() { if let Some(r) = &self.live { r.stop.store(true, std::sync::atomic::Ordering::Relaxed); } }
            } else if ui.add_enabled(self.job.is_none() && self.data.is_some(), egui::Button::new("▶ Start")).clicked() {
                let d = self.data.clone().unwrap();
                self.live_settled = None;
                self.live = Some(live::Run::start(d, self.evo.arg(), self.evo.label().into(), std::time::Duration::from_secs_f64(self.live_minutes * 60.0), self.threads, ctx.clone()));
            }
            ui.label(RichText::new(format!("{} threads, evolution: {}", self.threads, self.evo.label())).weak());
        });
        ui.checkbox(&mut self.live_then_balance, "When the numbers stop changing, stop and switch to Auto balance (experimental)");
        if let Some(t) = self.live_settled { ui.colored_label(Color32::from_rgb(90, 200, 120), format!("The numbers stopped changing after {} (no hero moved more than 0.05% in the last 30 seconds).", clock(t))); }
        let Some(run) = &self.live else { return };
        if running { ctx.request_repaint_after(std::time::Duration::from_millis(250)); }
        let g = run.stats.lock().unwrap();
        let secs = run.started.elapsed().as_secs_f64();
        let ran = g.history.last().map_or(secs, |s| if running { secs } else { s.t });
        let left = (run.length.as_secs_f64() - secs).max(0.0);
        let rate = g.fights as f64 / ran.max(1e-6);
        let now_rate = g.history.last().map_or(0.0, |s| s.fps);
        let h = g.names.len();
        let worst = (0..h).map(|i| g.margin(i)).fold(0.0, f64::max);

        // ---- statistics strip
        ui.add_space(4.0);
        ui.horizontal_wrapped(|ui| {
            let stat = |ui: &mut egui::Ui, name: &str, v: String| { ui.vertical(|ui| { ui.label(RichText::new(name).weak().small()); ui.label(RichText::new(v).size(18.0).strong()); }); ui.separator(); };
            if running { ui.spinner(); stat(ui, "Time left", clock(left)); } else { stat(ui, "Finished after", clock(ran)); }
            stat(ui, "Teams measured", thousands(g.n));
            stat(ui, "Fights played", thousands(g.fights));
            stat(ui, "Fights per second", format!("{}  (avg {})", thousands(now_rate as u64), thousands(rate as u64)));
            stat(ui, "Average team vs campaign", format!("x{:.2}", (g.sum_g[0] / g.n.max(1) as f64).exp()));
            stat(ui, "Team spread (1 sd)", if g.n > 1 { format!("±{:.1}%", (g.spread().exp() - 1.0) * 100.0) } else { "-".into() });
            stat(ui, "Hero numbers accurate to", if worst.is_finite() && g.n > 0 { format!("±{:.1}%", (worst.exp() - 1.0) * 100.0) } else { "-".into() });
            if g.detail.from > 0 { stat(ui, "Legendaries in best 2% (no Mythics)", format!("{:.0}%", g.detail.cores * 100.0)); }
        });
        if run.evo_label != self.evo.label() { ui.colored_label(Color32::from_rgb(230, 180, 60), format!("This run uses: {}.", run.evo_label)); }
        if g.n == 0 { ui.label("Warming up..."); return; }

        // ---- charts (2 x 2)
        let w = (ui.available_width() - 12.0) / 2.0;
        let ch = 250.0;
        let colors: Vec<Color32> = (0..h).map(|i| hero_color(i, h)).collect();
        let mut order: Vec<usize> = (0..h).collect();
        order.sort_by(|&a, &b| g.value(b).partial_cmp(&g.value(a)).unwrap_or(std::cmp::Ordering::Equal));
        ui.horizontal(|ui| {
            ui.vertical(|ui| {
                ui.set_width(w);
                ui.horizontal(|ui| {
                    ui.label(RichText::new("Hero strength over time (%)").strong());
                    ui.checkbox(&mut self.live_ends, "Only the 5 strongest and 5 weakest");
                });
                Plot::new("live_lines").height(ch).x_axis_label("seconds")
                    .label_formatter(|hp| match hp {
                        egui_plot::HoverPosition::NearDataPoint { plot_name, position, .. } if !plot_name.is_empty() => Some(format!("{plot_name}\n{:.0} s: {:+.1}%", position.x, position.y)),
                        _ => None,
                    })
                    .show(ui, |pu| {
                        for (k, &i) in order.iter().enumerate() {
                            if self.live_ends && k >= 5 && k + 5 < order.len() { continue; }
                            let pts: PlotPoints = g.history.iter().map(|s| [s.t, ((s.values[i] as f64).exp() - 1.0) * 100.0]).collect();
                            pu.line(Line::new(g.names[i].clone(), pts).color(colors[i]).width(1.5));
                        }
                    });
            });
            ui.vertical(|ui| {
                ui.set_width(w);
                ui.label(RichText::new("Hero strength now, with 95% margin of error").strong());
                let bars: Vec<Bar> = order.iter().enumerate().map(|(k, &i)| {
                    Bar::new(k as f64, (g.value(i).exp() - 1.0) * 100.0).name(&g.names[i]).fill(colors[i]).width(0.7)
                }).collect();
                Plot::new("live_bars").height(ch).show_x(false).allow_drag(false).allow_zoom(false).allow_scroll(false)
                    .x_axis_formatter({ let names: Vec<String> = order.iter().map(|&i| g.names[i].clone()).collect(); move |m, _r| names.get(m.value.round() as usize).filter(|_| (m.value - m.value.round()).abs() < 1e-6).map(|n| short(n, 6)).unwrap_or_default() })
                    .show(ui, |pu| {
                        pu.bar_chart(BarChart::new("Strength", bars));
                        for (k, &i) in order.iter().enumerate() {
                            let (v, e) = (g.value(i), g.margin(i));
                            if !e.is_finite() { continue; }
                            let lo = ((v - e).exp() - 1.0) * 100.0;
                            let hi = ((v + e).exp() - 1.0) * 100.0;
                            pu.line(Line::new("", vec![[k as f64, lo], [k as f64, hi]]).color(Color32::from_gray(200)).width(1.5));
                        }
                    });
            });
        });
        ui.horizontal(|ui| {
            ui.vertical(|ui| {
                ui.set_width(w);
                ui.label(RichText::new("Speed (fights per second)").strong());
                Plot::new("live_speed").height(ch * 0.7).x_axis_label("seconds").include_y(0.0).show(ui, |pu| {
                    let pts: PlotPoints = g.history.iter().map(|s| [s.t, s.fps]).collect();
                    pu.line(Line::new("fights/s", pts).color(Color32::from_rgb(90, 170, 230)).width(2.0));
                });
            });
            ui.vertical(|ui| {
                ui.set_width(w);
                ui.label(RichText::new("How strong the random teams are (number of teams)").strong());
                let step = (live::HIST_HI - live::HIST_LO) / live::HIST_BINS as f64;
                let bars: Vec<Bar> = g.hist.iter().enumerate().filter(|(_, c)| **c > 0).map(|(b, &c)| {
                    let x = (live::HIST_LO + (b as f64 + 0.5) * step).exp();
                    Bar::new(x, c as f64).width(((live::HIST_LO + (b as f64 + 1.0) * step).exp() - (live::HIST_LO + b as f64 * step).exp()) * 0.95).fill(Color32::from_rgb(150, 120, 220))
                }).collect();
                Plot::new("live_hist").height(ch * 0.7).x_axis_label("enemies beaten, x as strong (campaign 40%, PvP 40%, bosses 20%)").allow_drag(false).allow_zoom(false).allow_scroll(false)
                    .show(ui, |pu| { pu.bar_chart(BarChart::new("Teams", bars)); pu.vline(egui_plot::VLine::new("Average team", g.mean().exp()).color(Color32::WHITE)); });
            });
        });

        // ---- table
        ui.add_space(6.0);
        let mut rows: Vec<usize> = (0..h).collect();
        let (col, desc) = self.live_sort;
        let det = &g.detail;
        let key = |i: usize| -> f64 { match col { 2 => g.value(i), 3 => g.value_g(i, 0), 4 => g.value_g(i, 1), 5 => g.value_g(i, 2), 6 => det.top.get(i).copied().unwrap_or(f64::NAN), 7 => det.share.get(i).copied().unwrap_or(0.0), _ => 0.0 } };
        rows.sort_by(|&a, &b| {
            let o = match col {
                0 => g.names[a].cmp(&g.names[b]),
                1 => rarity_rank(&g.rarity[a]).cmp(&rarity_rank(&g.rarity[b])).then(g.names[a].cmp(&g.names[b])),
                8 => g.cnt[a].cmp(&g.cnt[b]),
                _ => key(a).partial_cmp(&key(b)).unwrap_or(std::cmp::Ordering::Equal),
            };
            if desc { o.reverse() } else { o }
        });
        let range = (0..h).map(|i| g.value(i).abs()).fold(0.0, f64::max);
        let mut new_sort = self.live_sort;
        let header = |ui: &mut egui::Ui, i: usize, name: &str, s: &mut (usize, bool)| {
            let arrow = if s.0 == i { if s.1 { " ⏷" } else { " ⏶" } } else { "" };
            if ui.button(RichText::new(format!("{name}{arrow}")).strong()).clicked() { *s = if s.0 == i { (i, !s.1) } else { (i, i >= 2) }; }
        };
        let pc = |v: f64| if v.is_finite() { pct(v) } else { "-".into() };
        ui.push_id("live_table", |ui| {
            TableBuilder::new(ui).striped(true).column(Column::exact(120.0)).column(Column::exact(80.0)).column(Column::exact(260.0))
                .columns(Column::exact(85.0), 4).column(Column::exact(70.0)).column(Column::remainder()).vscroll(false)
                .header(26.0, |mut hr| {
                    for (i, n) in ["Hero", "Rarity", "Strength", "Campaign", "PvP", "Bosses", "Best teams", "Top 2%", "Teams"].iter().enumerate() {
                        hr.col(|ui| header(ui, i, n, &mut new_sort));
                    }
                })
                .body(|body| {
                    body.rows(22.0, rows.len(), |mut row| {
                        let i = rows[row.index()];
                        row.col(|ui| { ui.horizontal(|ui| { ui.label(RichText::new("■").color(colors[i])); ui.label(RichText::new(&g.names[i]).strong()); }); });
                        row.col(|ui| { ui.colored_label(rarity_color(&g.rarity[i]), &g.rarity[i]); });
                        row.col(|ui| { ui.horizontal(|ui| {
                            value_bar(ui, g.value(i), range);
                            ui.label(pct(g.value(i)));
                            let e = g.margin(i);
                            if e.is_finite() { ui.label(RichText::new(format!("±{:.1}", (e.exp() - 1.0) * 100.0)).weak().small()); }
                        }); });
                        for gi in 0..3 { row.col(|ui| { ui.label(pct(g.value_g(i, gi))); }); }
                        row.col(|ui| { ui.label(pc(det.top.get(i).copied().unwrap_or(f64::NAN))); });
                        row.col(|ui| { ui.label(det.share.get(i).map_or("-".into(), |s| format!("{:.0}%", s * 100.0))); });
                        row.col(|ui| { ui.label(RichText::new(thousands(g.cnt[i])).weak()); });
                    });
                });
        });
        self.live_sort = new_sort;
        ui.label(RichText::new("Strength: all teams with the hero (campaign 40%, PvP 40%, bosses 20%). Campaign / PvP / Bosses: the same for each kind of enemy. Best teams: the hero's best 3% of teams. Top 2%: share of the strongest 2% of teams (without Timekeeper) that include the hero. The last three update every few seconds.").weak().small());

        ui.add_space(6.0);
        let pairs = g.pairs();
        if !pairs.is_empty() {
            ui.horizontal_wrapped(|ui| {
                ui.label(RichText::new("Mythic pairs:").strong());
                for (a, b, v) in &pairs { ui.label(format!("{a} + {b}: {}", pct(*v))); ui.separator(); }
            });
        }
        ui.label(RichText::new("Strongest random teams so far").strong());
        let mut use_team = None;
        for (m, s, tot) in &g.best {
            ui.horizontal(|ui| {
                let names: Vec<&str> = m.iter().map(|&i| g.names[i as usize].as_str()).collect();
                ui.label(RichText::new(pct(tot - g.mean())).strong());
                ui.label(format!("Front: {}, {}   Back: {}, {}, {}", names[0], names[1], names[2], names[3], names[4]));
                ui.label(RichText::new(format!("campaign x{:.2}, PvP x{:.2}, bosses x{:.2}", s[0].exp(), s[1].exp(), s[2].exp())).weak());
                if ui.small_button("Test this team").clicked() { use_team = Some(std::array::from_fn(|k| names[k].to_string())); }
            });
        }
        drop(g);
        if let Some(t) = use_team { self.team = t; self.tab = Tab::Team; }
    }
}

fn clock(s: f64) -> String {
    let s = s.round() as u64;
    if s >= 3600 { format!("{}:{:02}:{:02}", s / 3600, s / 60 % 60, s % 60) } else { format!("{}:{:02}", s / 60, s % 60) }
}
fn thousands(n: u64) -> String {
    let s = n.to_string();
    let mut out = String::new();
    for (i, c) in s.chars().enumerate() { if i > 0 && (s.len() - i) % 3 == 0 { out.push(','); } out.push(c); }
    out
}
fn hero_color(i: usize, n: usize) -> Color32 {
    let h = i as f32 / n.max(1) as f32;
    let c = egui::ecolor::Hsva::new(h, 0.75, if i % 2 == 0 { 0.95 } else { 0.75 }, 1.0);
    c.into()
}

// ---- Auto balance tab (experimental) ----------------------------------------------------------

impl App {
    /// Timed run: once no hero's number has moved by more than 0.05% for 30 seconds, stop it (and start
    /// Auto balance when that box is ticked).
    fn check_settled(&mut self, ctx: &egui::Context) {
        let Some(run) = &self.live else { return };
        if !run.running() || self.live_settled.is_some() || run.stop.load(Ordering::Relaxed) { return; }
        let settled = {
            let g = run.stats.lock().unwrap();
            let Some(last) = g.history.last() else { return };
            if last.t < 45.0 || g.n < 3000 { return; }
            let Some(old) = g.history.iter().rev().find(|s| s.t <= last.t - 30.0) else { return };
            let moved = last.values.iter().zip(&old.values).fold(0.0f32, |m, (a, b)| m.max((a - b).abs()));
            if moved < 0.0005 { Some(last.t) } else { None }
        };
        if let Some(t) = settled {
            run.stop.store(true, Ordering::Relaxed);
            self.live_settled = Some(t);
            if self.live_then_balance && self.bal.as_ref().is_none_or(|(b, _)| b.lock().unwrap().done) {
                self.tab = Tab::Auto;
                self.start_auto(ctx);
            }
        }
    }

    fn start_auto(&mut self, ctx: &egui::Context) {
        let Some(d) = self.data.clone() else { return };
        self.bal_stop.store(false, Ordering::Relaxed);
        let mut s = self.bal_settings.clone();
        s.team_units = self.bal_picks.clone();
        let st = balance::start(d, self.evo.arg(), s, self.threads, self.bal_stop.clone(), ctx.clone());
        self.bal = Some((st, self.evo));
    }

    fn auto_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        use egui_plot::{HLine, Line, Plot, PlotPoints};
        ui.label(RichText::new("Experimental. Suggests new attack and health numbers so the heroes line up by rarity: Mythic strongest, then Legendary, Epic, Rare, Common. The gaps are small, so Commons and Rares stay useful. Nothing changes in the game; you get a list of numbers to try.").strong());
        ui.label(RichText::new("How it works: it measures every hero on a fixed set of random teams, then raises or lowers each hero's attack and health together, round after round, until every hero is within the tolerance of its target. Team units (weak alone but strong in the right team, like Timekeeper) are judged by their best 3% of teams instead of their average, so being weak alone is fine for them. Fights that no change touched are reused, so later rounds are quicker.").weak());
        let running = self.bal.as_ref().is_some_and(|(b, _)| !b.lock().unwrap().done);
        ui.add_space(4.0);
        ui.horizontal_wrapped(|ui| {
            ui.label("Target vs the middle (Epic):");
            for (i, name) in balance::RARITIES.iter().enumerate() {
                ui.label(RichText::new(*name).color(rarity_color(name)));
                ui.add_enabled(!running, egui::DragValue::new(&mut self.bal_settings.ladder[i]).range(-20.0..=20.0).speed(0.1).max_decimals(1).suffix("%"));
            }
        });
        ui.horizontal_wrapped(|ui| {
            ui.label("Close enough:");
            ui.add_enabled(!running, egui::DragValue::new(&mut self.bal_settings.tolerance).range(0.1..=3.0).speed(0.05).max_decimals(2).prefix("±").suffix("%"));
            ui.separator();
            ui.label("Teams:");
            ui.add_enabled(!running, egui::DragValue::new(&mut self.bal_settings.teams).range(500..=50000).speed(50.0));
            ui.separator();
            ui.add_enabled(!running, egui::Checkbox::new(&mut self.bal_settings.forever, "Keep going until I press Stop"));
            if !self.bal_settings.forever {
                ui.label("Rounds at most:");
                ui.add_enabled(!running, egui::DragValue::new(&mut self.bal_settings.max_rounds).range(1..=60));
            }
            ui.separator();
            ui.label("Largest stat change:");
            ui.add_enabled(!running, egui::DragValue::new(&mut self.bal_settings.max_change).range(5.0..=100.0).speed(1.0).max_decimals(0).prefix("±").suffix("%"));
            ui.separator();
            if running {
                if ui.button("■ Stop").clicked() { self.bal_stop.store(true, Ordering::Relaxed); }
            } else if ui.add_enabled(self.idle() && self.data.is_some(), egui::Button::new("▶ Start balancing")).clicked() { self.start_auto(ctx); }
            if !running && ui.button("Reset targets").clicked() { self.bal_settings = balance::Settings::default(); self.bal_picks = None; }
        });
        ui.label(RichText::new(format!("Kept as they are: {}. Change this with the Keep column.", if self.bal_settings.locked.is_empty() { "none".to_string() } else { self.bal_settings.locked.join(", ") })).weak().small());
        ui.label(RichText::new("Team units are found automatically (weak alone, on target in their best teams). Tick or untick them in the table, then press Start again to use your picks.").weak().small());
        let Some((st, evo)) = self.bal.clone() else { return };
        if running { ctx.request_repaint_after(std::time::Duration::from_millis(200)); }
        let g = st.lock().unwrap();
        ui.add_space(4.0);
        ui.horizontal(|ui| {
            if running { ui.spinner(); }
            ui.label(RichText::new(&g.phase).size(16.0).strong());
            if running {
                let f = g.fights.load(Ordering::Relaxed);
                ui.add(egui::ProgressBar::new(f as f32 / g.per_round.max(1) as f32).desired_width(220.0).show_percentage());
            }
            if evo != self.evo { ui.colored_label(Color32::from_rgb(230, 180, 60), format!("(measured with: {})", evo.label())); }
        });
        if g.heroes.is_empty() { return; }
        let p = |v: f64| (v.exp() - 1.0) * 100.0;
        let h = g.heroes.len();
        let colors: Vec<Color32> = (0..h).map(|i| hero_color(i, h)).collect();
        let w = (ui.available_width() - 12.0) / 2.0;
        let tol = (1.0 + self.bal_settings.tolerance / 100.0).ln();
        ui.horizontal(|ui| {
            ui.vertical(|ui| {
                ui.set_width(w);
                ui.label(RichText::new(if self.bal_settings.forever { "Distance from target, every hero, by round (%, averaged over recent rounds)" } else { "Distance from target, every hero, by round (%)" }).strong());
                Plot::new("bal_err").height(230.0).x_axis_label("round")
                    .label_formatter(|hp| match hp {
                        egui_plot::HoverPosition::NearDataPoint { plot_name, position, .. } if !plot_name.is_empty() => Some(format!("{plot_name}\nround {:.0}: {:+.1}%", position.x, position.y)),
                        _ => None,
                    })
                    .show(ui, |pu| {
                        for i in 0..h {
                            if g.heroes[i].locked { continue; }
                            let pts: PlotPoints = g.rounds.iter().enumerate().map(|(r, (e, _))| [(r + g.first_round) as f64, p(e[i])]).collect();
                            pu.line(Line::new(g.heroes[i].name.clone(), pts).color(colors[i]).width(1.5));
                        }
                        pu.hline(HLine::new("", p(tol)).color(Color32::from_gray(140)));
                        pu.hline(HLine::new("", p(-tol)).color(Color32::from_gray(140)));
                    });
            });
            ui.vertical(|ui| {
                ui.set_width(w);
                ui.label(RichText::new("Average strength by rarity: before and now (%)").strong());
                let by = |f: &dyn Fn(&balance::Hero) -> f64| -> Vec<f64> { (0..5).map(|r| {
                    let v: Vec<f64> = g.heroes.iter().filter(|x| x.rarity == r).map(f).collect();
                    if v.is_empty() { 0.0 } else { p(v.iter().sum::<f64>() / v.len() as f64) }
                }).collect() };
                let before = by(&|x| if x.team_unit { x.start_best - (x.target_best - x.target_alone) } else { x.start_alone });
                let now = by(&|x| if x.team_unit { x.best - (x.target_best - x.target_alone) } else { x.alone });
                let bars = |v: &[f64], off: f64, c: Color32| egui_plot::BarChart::new("", v.iter().enumerate().map(|(r, &y)| egui_plot::Bar::new(r as f64 + off, y).width(0.35).fill(c).name(balance::RARITIES[r])).collect());
                Plot::new("bal_rarity").height(230.0).allow_drag(false).allow_zoom(false).allow_scroll(false).show_x(false)
                    .x_axis_formatter(|m, _| balance::RARITIES.get(m.value.round() as usize).filter(|_| (m.value - m.value.round()).abs() < 1e-6).map(|s| s.to_string()).unwrap_or_default())
                    .show(ui, |pu| {
                        pu.bar_chart(bars(&before, -0.18, Color32::from_gray(110)).name("Before"));
                        pu.bar_chart(bars(&now, 0.18, Color32::from_rgb(90, 200, 120)).name("Now"));
                    });
                ui.label(RichText::new("Grey = before, green = now. Team units count with their best-teams number, shifted onto the same scale.").weak().small());
            });
        });

        // table
        let mut picks: Vec<bool> = match &self.bal_picks { Some(v) if v.len() == g.heroes.len() => v.clone(), _ => g.heroes.iter().map(|x| x.team_unit).collect() };
        let mut rows: Vec<usize> = (0..h).collect();
        rows.sort_by(|&a, &b| g.heroes[b].rarity.cmp(&g.heroes[a].rarity).then(g.heroes[b].alone.partial_cmp(&g.heroes[a].alone).unwrap_or(std::cmp::Ordering::Equal)));
        ui.add_space(6.0);
        ui.push_id("bal_table", |ui| {
            TableBuilder::new(ui).striped(true).vscroll(false)
                .column(Column::exact(130.0)).column(Column::exact(80.0)).column(Column::exact(45.0)).column(Column::exact(70.0))
                .columns(Column::exact(150.0), 2).column(Column::exact(65.0)).columns(Column::exact(105.0), 2).column(Column::exact(80.0)).column(Column::remainder())
                .header(26.0, |mut hr| {
                    for n in ["Hero", "Rarity", "Keep", "Team unit", "Alone: before → now", "Best teams: before → now", "Target", "Attack", "Health", "Top 2%", "Status"] {
                        hr.col(|ui| { ui.label(RichText::new(n).strong()); });
                    }
                })
                .body(|body| {
                    body.rows(22.0, rows.len(), |mut row| {
                        let i = rows[row.index()];
                        let x = &g.heroes[i];
                        let r = balance::RARITIES[x.rarity];
                        row.col(|ui| { ui.horizontal(|ui| { ui.label(RichText::new("■").color(colors[i])); ui.label(RichText::new(&x.name).strong()); }); });
                        row.col(|ui| { ui.colored_label(rarity_color(r), r); });
                        row.col(|ui| {
                            let mut keep = self.bal_settings.locked.contains(&x.name);
                            if ui.add_enabled(!running, egui::Checkbox::without_text(&mut keep)).on_hover_text("Keep this hero exactly as it is").changed() {
                                if keep { self.bal_settings.locked.push(x.name.clone()); } else { self.bal_settings.locked.retain(|n| n != &x.name); }
                            }
                        });
                        row.col(|ui| { ui.add_enabled(!running, egui::Checkbox::without_text(&mut picks[i])); });
                        let judged = |ui: &mut egui::Ui, t: String, on: bool| { ui.label(if on { RichText::new(t).strong() } else { RichText::new(t).weak() }); };
                        row.col(|ui| judged(ui, format!("{:+.1}% → {:+.1}%", p(x.start_alone), p(x.alone)), !x.team_unit));
                        row.col(|ui| judged(ui, format!("{:+.1}% → {:+.1}%", p(x.start_best), p(x.best)), x.team_unit));
                        row.col(|ui| { ui.label(format!("{:+.1}%", p(if x.team_unit { x.target_best } else { x.target_alone }))); });
                        let num = |ui: &mut egui::Ui, a: f64, b: f64| {
                            if a == b { ui.label(RichText::new(format!("{a:.0}")).weak()); }
                            else { ui.label(RichText::new(format!("{a:.0} → {b:.0}")).color(if b > a { Color32::from_rgb(90, 200, 120) } else { Color32::from_rgb(230, 110, 90) })); }
                        };
                        row.col(|ui| num(ui, x.atk, x.new_atk()));
                        row.col(|ui| num(ui, x.hp, x.new_hp()));
                        row.col(|ui| { ui.label(format!("{:.0}% → {:.0}%", x.start_share * 100.0, x.share * 100.0)); });
                        let e = x.avg_err;
                        row.col(|ui| {
                            if x.locked { ui.label(RichText::new("kept as it is").weak()); }
                            else if x.capped { ui.colored_label(Color32::from_rgb(230, 90, 90), format!("{:.1}% too {}: needs a kit change", p(e.abs()), if e > 0.0 { "strong" } else { "weak" })); }
                            else if e.abs() < tol { ui.colored_label(Color32::from_rgb(90, 200, 120), "✔ on target"); }
                            else if e > 0.0 { ui.colored_label(Color32::from_rgb(230, 150, 80), format!("{:.1}% too strong", p(e))); }
                            else { ui.colored_label(Color32::from_rgb(120, 170, 230), format!("{:.1}% too weak", -p(e))); }
                            if x.rarity <= 1 && x.share < 0.03 { ui.label(RichText::new("· rarely in top teams").weak().small()); }
                        });
                    });
                });
        });
        let changes = g.changes();
        let done = g.done;
        drop(g);
        let found: Vec<bool> = st.lock().unwrap().heroes.iter().map(|x| x.team_unit).collect();
        if !running && (self.bal_picks.is_some() || picks != found) { self.bal_picks = Some(picks); }
        ui.label(RichText::new("The table shows the best round. Bold = the number this hero is judged on. Red = still off target at the largest stat change allowed, so stats alone can't fix it. Top 2% = share of the strongest 2% of teams (without Timekeeper) that include the hero; Commons and Rares under 3% are marked.").weak().small());
        ui.add_space(6.0);
        if !changes.is_empty() {
            ui.horizontal(|ui| {
                if ui.button("Copy these numbers to Try changes").clicked() {
                    self.changes = changes.iter().map(|(k, v)| {
                        let parts: Vec<&str> = k.splitn(3, '.').collect();
                        Change { scope: "HeroData".into(), target: parts[1].into(), field: parts[2].into(), value: *v }
                    }).collect();
                    self.tab = Tab::Changes;
                }
                if ui.add_enabled(self.idle() && done, egui::Button::new("Check them in a timed run")).clicked() {
                    if let Some(ev) = &self.eval {
                        let d = ev.lock().unwrap().data_with(&changes);
                        self.live_settled = None;
                        self.live_then_balance = false;
                        self.live = Some(live::Run::start(Arc::new(d), evo.arg(), format!("{} + auto-balance numbers", evo.label()), std::time::Duration::from_secs_f64(self.live_minutes * 60.0), self.threads, ctx.clone()));
                        self.tab = Tab::Live;
                    }
                }
                ui.label(RichText::new(format!("{} numbers changed", changes.len())).weak());
            });
        }
    }
}

// ---- Explorer tab (experimental) --------------------------------------------------------------

impl App {
    fn explore_tab(&mut self, ui: &mut egui::Ui, ctx: &egui::Context) {
        ui.label(RichText::new("Experimental. Runs battles nonstop, tweaking every hero's attack, health, passive and ability numbers, and remembers every set of changes that makes a hero the strongest. Stop it whenever you like: the results are grouped by hero, with every different way that was found, smallest changes first. Nothing changes in the game.").strong());
        ui.label(RichText::new("Each tweak is measured exactly, on the same random teams every time. Fights a tweak can't affect (teams and enemies without the changed heroes) are reused instead of played again. \"The best\" = the highest strength of all heroes, at least 0.3% ahead of the next one.").weak());
        let running = self.ex.as_ref().is_some_and(|e| e.lock().unwrap().running);
        ui.horizontal(|ui| {
            ui.label("Teams:");
            ui.add_enabled(!running, egui::DragValue::new(&mut self.ex_teams).range(300..=20000).speed(50.0));
            ui.separator();
            ui.add_enabled(!running, egui::Checkbox::new(&mut self.ex_scout, "Fast scouting")).on_hover_text("Score each try on half the enemies with fewer steps first (not exact, about 2-3x more tries), and measure anything that looks like a win exactly before keeping it. Every way shown is exact.");
            ui.separator();
            if running {
                if ui.button("■ Stop and show the results").clicked() { self.ex_stop.store(true, Ordering::Relaxed); }
            } else if ui.add_enabled(self.idle() && self.data.is_some(), egui::Button::new("▶ Start exploring")).clicked() {
                self.ex_stop.store(false, Ordering::Relaxed);
                self.ex_saved = None;
                self.ex = Some(explore::start(self.data.clone().unwrap(), self.evo.arg(), self.ex_teams, self.ex_scout, self.threads, self.ex_stop.clone(), ctx.clone()));
            }
            ui.label(RichText::new(format!("{} threads, evolution: {}", self.threads, self.evo.label())).weak());
        });
        let Some(st) = self.ex.clone() else { return };
        if running { ctx.request_repaint_after(std::time::Duration::from_millis(300)); }
        let g = st.lock().unwrap();
        let p = |v: f64| (v.exp() - 1.0) * 100.0;
        let secs = g.started.elapsed().as_secs_f64();
        let h = g.names.len();
        let found = g.ways.iter().filter(|w| !w.is_empty()).count();
        let total: usize = g.ways.iter().map(|w| w.len()).sum();
        ui.add_space(4.0);
        ui.horizontal_wrapped(|ui| {
            let stat = |ui: &mut egui::Ui, name: &str, v: String| { ui.vertical(|ui| { ui.label(RichText::new(name).weak().small()); ui.label(RichText::new(v).size(18.0).strong()); }); ui.separator(); };
            if running { ui.spinner(); }
            stat(ui, if running { "Running for" } else { "Ran for" }, clock(secs));
            stat(ui, "Sets of changes tried", thousands(g.tried));
            stat(ui, "Fights played", thousands(g.fights));
            if g.tried > 0 {
                let full = g.fights_if_full as f64 * (g.tried + 1) as f64;
                stat(ui, "Fights reused (not replayed)", format!("{:.0}%  ({:.1}x faster)", (1.0 - g.fights as f64 / full) * 100.0, full / g.fights.max(1) as f64));
                stat(ui, "Tries per minute", format!("{:.0}", g.tried as f64 / secs.max(1e-6) * 60.0));
            }
            if g.scouting { stat(ui, "Re-checked exactly", thousands(g.checked)); }
            stat(ui, "Heroes made the best", format!("{found} of {h}"));
            stat(ui, "Ways found", thousands(total as u64));
        });
        ui.label(RichText::new(&g.phase).weak());
        if g.base.iter().all(|v| *v == 0.0) { return; }

        // progress: how close each hero has come to the top
        ui.add_space(4.0);
        ui.label(RichText::new("How close each hero has got to being the best (lead over the next hero; green = made the best)").strong());
        let mut order: Vec<usize> = (0..h).collect();
        order.sort_by(|&a, &b| g.base[b].partial_cmp(&g.base[a]).unwrap_or(std::cmp::Ordering::Equal));
        egui::Grid::new("ex_progress").num_columns(6).spacing([14.0, 2.0]).show(ui, |ui| {
            for (k, &i) in order.iter().enumerate() {
                let l = g.best_lead[i];
                let txt = if l.is_finite() { format!("{:+.1}%", p(l)) } else { "-".into() };
                ui.horizontal(|ui| {
                    ui.label(RichText::new(&g.names[i]).color(rarity_color(&g.rarity[i])));
                    if i == g.target && running { ui.label(RichText::new("◀").weak()); }
                });
                ui.label(if !g.ways[i].is_empty() { RichText::new(format!("{txt} ✔ {}", g.ways[i].len())).color(Color32::from_rgb(90, 200, 120)) } else { RichText::new(txt).weak() });
                if k % 3 == 2 { ui.end_row(); }
            }
        });

        // results, grouped by hero
        ui.add_space(8.0);
        ui.horizontal(|ui| {
            ui.heading("Results");
            if ui.button("Save as a text file").clicked() {
                let text = explore::report_text(&g);
                let dir = std::env::var_os("USERPROFILE").map(|h| std::path::PathBuf::from(h).join("Desktop")).filter(|p| p.exists()).unwrap_or_else(|| self.paths.root.clone());
                let path = dir.join(format!("Riftfall explorer {}.txt", chrono_stamp()));
                self.ex_saved = Some(match std::fs::write(&path, text) { Ok(_) => format!("Saved to {}", path.display()), Err(e) => format!("Couldn't save: {e}") });
            }
            if let Some(s) = &self.ex_saved { ui.label(RichText::new(s).weak()); }
        });
        let mut copy: Option<Vec<Change>> = None;
        let mut list: Vec<usize> = (0..h).collect();
        list.sort_by(|&a, &b| (g.ways[b].is_empty()).cmp(&g.ways[a].is_empty()).then(g.names[a].cmp(&g.names[b])));
        for t in list {
            let n = g.ways[t].len();
            let head = if n == 0 { format!("{} ({}): not made the best yet (now {:+.1}%)", g.names[t], g.rarity[t], p(g.base[t])) }
                else { format!("To make {} ({}) the best: {n} way{} (now {:+.1}%)", g.names[t], g.rarity[t], if n == 1 { "" } else { "s" }, p(g.base[t])) };
            egui::CollapsingHeader::new(RichText::new(head).color(if n == 0 { Color32::GRAY } else if g.rarity[t] == "Common" { Color32::WHITE } else { rarity_color(&g.rarity[t]) })).id_salt(("ex", t)).show(ui, |ui| {
                for (i, w) in g.ways[t].iter().enumerate() {
                    ui.horizontal(|ui| {
                        ui.label(RichText::new(format!("{}.", i + 1)).strong());
                        ui.label(format!("{} becomes {:+.1}%, {:.1}% ahead of {}", g.names[t], p(w.value), p(w.lead), g.names[w.runner_up]));
                        let side: Vec<String> = w.moved.iter().filter(|m| m.1.abs() > 0.002).map(|&(j, d)| format!("{} {:+.1}%", g.names[j], d * 100.0)).collect();
                        if !side.is_empty() { ui.label(RichText::new(format!("(also: {})", side.join(", "))).weak()); }
                        if ui.small_button("Copy to Try changes").clicked() {
                            copy = Some(w.changes.iter().map(|&(k, v)| {
                                let kn = &g.knobs[k];
                                let parts: Vec<&str> = kn.key.splitn(3, '.').collect();
                                Change { scope: "HeroData".into(), target: parts[1].into(), field: parts[2].into(), value: v }
                            }).collect());
                        }
                    });
                    for &(k, v) in &w.changes {
                        let kn = &g.knobs[k];
                        let up = (v > kn.base) != kn.key.ends_with("cooldown");
                        ui.horizontal(|ui| {
                            ui.add_space(24.0);
                            ui.label(RichText::new(&g.names[kn.hero]).strong());
                            ui.label(&kn.label);
                            ui.label(RichText::new(format!("{} → {}", explore::num(kn.base), explore::num(v))).color(if up { Color32::from_rgb(90, 200, 120) } else { Color32::from_rgb(230, 110, 90) }));
                        });
                    }
                    ui.add_space(3.0);
                }
            });
        }
        drop(g);
        if let Some(c) = copy { self.changes = c; self.tab = Tab::Changes; }
    }
}

fn chrono_stamp() -> String {
    let s = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |d| d.as_secs());
    format!("{}", s)
}
