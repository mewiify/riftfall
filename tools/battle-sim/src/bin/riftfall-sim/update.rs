//! What the app does every time it opens: bring its own copy of the game up to date with GitHub main,
//! rebuild itself if the fight rules changed, refresh the hero data, and check the Rust copy still plays
//! exactly like the game.
//!
//! Everything lives in one folder (Windows: %LOCALAPPDATA%\RiftfallSim):
//!   repo\            the app's own clone of the game (never Earl's Desktop folder)
//!   app\             the installed program (the desktop shortcut points here)
//!   data.json        hero/enemy/rule numbers exported from the game code
//!   teams.txt        the random teams the balance table measures
//!   built_tree.txt   which version of tools/battle-sim the installed program was built from
//!   tools\lune.exe   Lune, downloaded once if it isn't installed
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::{Arc, Mutex};

pub const LUNE_VERSION: &str = "0.11.2";
pub const TEAMS: usize = 2000;
pub const TEAM_SEED: u32 = 7;

#[derive(Clone)]
pub struct Paths { pub root: PathBuf, pub repo: PathBuf, pub data: PathBuf, pub teams: PathBuf, pub url: String }
impl Paths {
    pub fn find() -> Paths {
        let base = std::env::var_os("LOCALAPPDATA").map(PathBuf::from)
            .or_else(|| std::env::var_os("HOME").map(|h| PathBuf::from(h).join(".local").join("share")))
            .unwrap_or_else(|| PathBuf::from("."));
        let root = std::env::var_os("RIFTFALL_SIM_HOME").map(PathBuf::from).unwrap_or_else(|| base.join("RiftfallSim"));
        let url = std::fs::read_to_string(root.join("repo_url.txt")).ok().map(|s| s.trim().to_string())
            .filter(|s| !s.is_empty()).unwrap_or_else(|| "https://github.com/mewiify/riftfall.git".into());
        Paths { repo: root.join("repo"), data: root.join("data.json"), teams: root.join("teams.txt"), root, url }
    }
}

#[derive(Clone, PartialEq)]
pub enum Phase { Working, Ready, Failed, Restarting }

#[derive(Clone)]
pub struct Status {
    pub phase: Phase,
    pub log: Vec<String>,
    pub step: String,
    pub commit: String,      // short hash + subject of the game version in use
    pub new_commits: usize,  // how many arrived this time
    pub check: Option<Result<usize, String>>, // exactness check: Ok(fights matched) or what differed
    pub checking: bool,
}
pub type Shared = Arc<Mutex<Status>>;

pub fn new_status() -> Shared {
    Arc::new(Mutex::new(Status { phase: Phase::Working, log: Vec::new(), step: "Starting".into(), commit: String::new(), new_commits: 0, check: None, checking: false }))
}

fn say(st: &Shared, ctx: &eframe::egui::Context, step: &str) {
    let mut s = st.lock().unwrap();
    s.step = step.to_string();
    s.log.push(step.to_string());
    drop(s);
    ctx.request_repaint();
}

fn quiet(cmd: &mut Command) -> &mut Command {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        cmd.creation_flags(0x0800_0000); // CREATE_NO_WINDOW: no console flashing up
    }
    cmd.stdin(Stdio::null())
}

/// Runs a command; Ok(stdout) or Err(what went wrong, with the end of its output).
pub fn run(cmd: &mut Command) -> Result<String, String> {
    let out = quiet(cmd).output().map_err(|e| format!("{:?}: {e}", cmd.get_program()))?;
    if out.status.success() {
        Ok(String::from_utf8_lossy(&out.stdout).into_owned())
    } else {
        let mut msg = String::from_utf8_lossy(&out.stderr).into_owned();
        msg += &String::from_utf8_lossy(&out.stdout);
        let tail: String = msg.lines().rev().take(6).collect::<Vec<_>>().into_iter().rev().collect::<Vec<_>>().join("\n");
        Err(format!("{:?} failed: {tail}", cmd.get_program()))
    }
}

fn git(repo: &Path) -> Command { let mut c = Command::new("git"); c.arg("-C").arg(repo); c }
fn head(repo: &Path) -> String { run(git(repo).args(["rev-parse", "HEAD"])).unwrap_or_default().trim().to_string() }
fn tree(repo: &Path, path: &str) -> String { run(git(repo).args(["rev-parse", &format!("HEAD:{path}")])).unwrap_or_default().trim().to_string() }

fn exe_name(name: &str) -> String { if cfg!(windows) { format!("{name}.exe") } else { name.to_string() } }

/// Lune: on PATH, from Rokit, or downloaded once into the app folder.
pub fn lune(p: &Paths) -> Result<PathBuf, String> {
    if run(Command::new("lune").arg("--version")).is_ok() { return Ok(PathBuf::from("lune")); }
    if let Some(home) = std::env::var_os("USERPROFILE").or_else(|| std::env::var_os("HOME")) {
        let rokit = PathBuf::from(home).join(".rokit").join("bin").join(exe_name("lune"));
        if rokit.exists() && run(Command::new(&rokit).arg("--version")).is_ok() { return Ok(rokit); }
    }
    let tools = p.root.join("tools");
    let mine = tools.join(exe_name("lune"));
    if mine.exists() { return Ok(mine); }
    std::fs::create_dir_all(&tools).map_err(|e| e.to_string())?;
    let target = if cfg!(windows) { "windows-x86_64" } else { "linux-x86_64" };
    let url = format!("https://github.com/lune-org/lune/releases/download/v{LUNE_VERSION}/lune-{LUNE_VERSION}-{target}.zip");
    let zip = tools.join("lune.zip");
    run(Command::new("curl").args(["-L", "-f", "-s", "-o"]).arg(&zip).arg(&url))?;
    if cfg!(windows) {
        run(Command::new("tar").arg("-xf").arg(&zip).arg("-C").arg(&tools))?; // Windows 10+ tar reads zips
    } else {
        run(Command::new("unzip").arg("-o").arg(&zip).arg("-d").arg(&tools))?;
    }
    let _ = std::fs::remove_file(&zip);
    if mine.exists() { Ok(mine) } else { Err("Lune download did not contain lune".into()) }
}

/// The whole update, run on a background thread when the app opens.
pub fn update(p: Paths, st: Shared, ctx: eframe::egui::Context) {
    let fail = |msg: String| {
        let mut s = st.lock().unwrap();
        s.log.push(msg.clone());
        s.step = msg;
        s.phase = Phase::Failed;
        drop(s);
        ctx.request_repaint();
    };
    let _ = std::fs::create_dir_all(&p.root);

    // 1. Latest game files from GitHub main
    let before = head(&p.repo);
    if !p.repo.join(".git").exists() {
        say(&st, &ctx, "Downloading the game from GitHub (first run)...");
        if let Err(e) = run(Command::new("git").args(["clone", "--branch", "main"]).arg(&p.url).arg(&p.repo)) {
            return fail(format!("Could not download the game: {e}"));
        }
    } else {
        say(&st, &ctx, "Getting the latest game files from GitHub...");
        match run(git(&p.repo).args(["fetch", "origin", "main"])) {
            Ok(_) => {
                // The app's own clone: always exactly main, whatever happened to it before.
                if let Err(e) = run(git(&p.repo).args(["reset", "--hard", "origin/main"])) { return fail(format!("Could not update the game files: {e}")); }
            }
            Err(e) => say(&st, &ctx, &format!("Offline? Using the game files from last time ({})", e.lines().next().unwrap_or(""))),
        }
    }
    let now = head(&p.repo);
    let new_commits = if before.is_empty() || before == now { 0 } else {
        run(git(&p.repo).args(["rev-list", "--count", &format!("{before}..{now}")])).ok().and_then(|s| s.trim().parse().ok()).unwrap_or(0)
    };
    let subject = run(git(&p.repo).args(["log", "-1", "--format=%h %s (%cr)"])).unwrap_or_default().trim().to_string();
    {
        let mut s = st.lock().unwrap();
        s.commit = subject.clone();
        s.new_commits = new_commits;
    }
    say(&st, &ctx, &if new_commits > 0 { format!("Game updated: {new_commits} new change(s). Now at {subject}") } else { format!("Game files up to date: {subject}") });

    // 2. Rebuild this program if the simulator code changed
    let sim_tree = tree(&p.repo, "tools/battle-sim");
    let built = std::fs::read_to_string(p.root.join("built_tree.txt")).unwrap_or_default().trim().to_string();
    if !sim_tree.is_empty() && sim_tree != built && std::env::var_os("RIFTFALL_SIM_NO_REBUILD").is_none() {
        say(&st, &ctx, "The simulator code changed: rebuilding the app (a minute or two)...");
        match rebuild(&p, &sim_tree) {
            Ok(true) => {
                st.lock().unwrap().phase = Phase::Restarting;
                say(&st, &ctx, "Rebuilt. Restarting...");
                return;
            }
            Ok(false) => say(&st, &ctx, "Rebuilt (running from the build folder, so it takes effect next time)."),
            Err(e) => say(&st, &ctx, &format!("Could not rebuild ({e}). Using the current version; results may be out of date.")),
        }
    }

    // 3. Fresh numbers from the game code
    let lune = match lune(&p) { Ok(l) => l, Err(e) => return fail(format!("Lune is needed to read the game files: {e}")) };
    say(&st, &ctx, "Reading hero, enemy and rule numbers from the game files...");
    if let Err(e) = run(Command::new(&lune).current_dir(&p.repo).args(["run", "tests/lune/sim_export"]).arg(&p.data)) {
        return fail(format!("Could not read the game data: {e}"));
    }
    let stamp = p.root.join("teams_for.txt");
    let heroes_key = tree(&p.repo, "src/shared/Combat/HeroData.luau");
    if !p.teams.exists() || std::fs::read_to_string(&stamp).unwrap_or_default().trim() != heroes_key {
        say(&st, &ctx, "Picking random teams for the balance table...");
        // tests/lune/export picks the same random teams as Gabr's fast.exe uses (TeamPower.random)
        let made = run(Command::new(&lune).current_dir(&p.repo).args(["run", "tests/lune/export", &TEAMS.to_string(), &TEAM_SEED.to_string()]))
            .and_then(|_| std::fs::copy(p.repo.join("tools").join("balance").join("teams.txt"), &p.teams).map_err(|e| e.to_string()));
        match made {
            Ok(_) => { let _ = std::fs::write(&stamp, &heroes_key); }
            Err(e) => return fail(format!("Could not pick teams: {e}")),
        }
    }
    {
        let mut s = st.lock().unwrap();
        s.phase = Phase::Ready;
        s.step = "Ready".into();
        s.log.push("Ready.".into());
    }
    ctx.request_repaint();
}

/// cargo build in the app's clone, then put the new program in place of this one. Ok(true) = a new
/// copy was started and this one should close.
fn rebuild(p: &Paths, sim_tree: &str) -> Result<bool, String> {
    let sim = p.repo.join("tools").join("battle-sim");
    let mut cmd = Command::new("cargo");
    cmd.current_dir(&sim).args(["build", "--release", "--features", "app", "--bin", "riftfall-sim"]);
    if std::env::var_os("RUSTFLAGS").is_none() { cmd.env("RUSTFLAGS", "-C target-cpu=native"); } // this PC only, so use all of its CPU
    run(&mut cmd).map_err(|e| if e.contains("program not found") || e.contains("cannot find") { "Rust (cargo) isn't installed".to_string() } else { e })?;
    let built = sim.join("target").join("release").join(exe_name("riftfall-sim"));
    let me = std::env::current_exe().map_err(|e| e.to_string())?;
    let _ = std::fs::write(p.root.join("built_tree.txt"), sim_tree);
    if me.canonicalize().ok() == built.canonicalize().ok() { return Ok(false); }
    // Windows lets a running program be renamed but not overwritten.
    let old = me.with_extension("old");
    let _ = std::fs::remove_file(&old);
    std::fs::rename(&me, &old).map_err(|e| e.to_string())?;
    if let Err(e) = std::fs::copy(&built, &me) { let _ = std::fs::rename(&old, &me); return Err(e.to_string()); }
    Command::new(&me).spawn().map_err(|e| e.to_string())?;
    Ok(true)
}

/// Removes the program left behind by the last self-update.
pub fn tidy() {
    if let Ok(me) = std::env::current_exe() { let _ = std::fs::remove_file(me.with_extension("old")); }
}

/// Plays random fights in the real game code (Lune) and in Rust and compares every turn.
pub fn exactness_check(p: Paths, st: Shared, ctx: eframe::egui::Context, fights: usize) {
    st.lock().unwrap().checking = true;
    ctx.request_repaint();
    let result = (|| -> Result<usize, String> {
        let lune = lune(&p)?;
        let dir = p.root.join("check");
        std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
        let seed = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs() % 100000).unwrap_or(1);
        let specs = dir.join("specs.json");
        run(Command::new(&lune).current_dir(&p.repo).args(["run", "tests/lune/sim_trace", "gen", &fights.to_string(), &seed.to_string()]).arg(&specs))?;
        let shares = std::thread::available_parallelism().map_or(4, |n| n.get()).clamp(1, 8);
        let outs: Vec<PathBuf> = (0..shares).map(|i| dir.join(format!("lua{i}.txt"))).collect();
        let results: Vec<Result<String, String>> = std::thread::scope(|s| {
            let hs: Vec<_> = outs.iter().enumerate().map(|(i, o)| {
                let (lune, specs, repo) = (&lune, &specs, &p.repo);
                s.spawn(move || run(Command::new(lune).current_dir(repo).args(["run", "tests/lune/sim_trace", "trace"]).arg(specs).arg(o).arg(i.to_string()).arg(shares.to_string())))
            }).collect();
            hs.into_iter().map(|h| h.join().unwrap()).collect()
        });
        for r in results { r?; }
        let d = battle_sim::data::Data::load(&p.data.to_string_lossy());
        let v: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(&specs).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
        let list: Vec<battle_sim::spec::Spec> = v.as_array().ok_or("specs")?.iter().map(battle_sim::spec::parse).collect();
        let mut rust = std::collections::HashMap::new();
        for s in &list {
            let t = battle_sim::trace::trace(&d, s);
            let (first, rest) = t.split_once('\n').unwrap_or((&t, ""));
            rust.insert(first.trim().to_string(), rest.to_string());
        }
        let mut lua = std::collections::HashMap::new();
        for o in &outs {
            let text = std::fs::read_to_string(o).map_err(|e| e.to_string())?;
            let mut cur: Option<String> = None;
            for line in text.lines() {
                if line.starts_with("F ") { cur = Some(line.trim().to_string()); lua.insert(line.trim().to_string(), String::new()); }
                else if let Some(c) = &cur { let e = lua.get_mut(c).unwrap(); if !e.is_empty() { e.push('\n'); } e.push_str(line); }
            }
        }
        let mut bad = Vec::new();
        for (k, v) in &lua { if rust.get(k).map(|r| r.trim_end()) != Some(v.trim_end()) { bad.push(k.clone()); } }
        if lua.len() != list.len() { return Err(format!("the game code played {} of {} fights", lua.len(), list.len())); }
        if bad.is_empty() { Ok(lua.len()) } else { bad.sort(); Err(format!("{} of {} fights play differently ({}). The fight rules changed in the game and the Rust copy needs the same change.", bad.len(), lua.len(), bad[0].trim_start_matches("F "))) }
    })();
    let mut s = st.lock().unwrap();
    s.checking = false;
    s.log.push(match &result { Ok(n) => format!("Exactness check: {n} random fights played the same in the game code and here."), Err(e) => format!("Exactness check FAILED: {e}") });
    s.check = Some(result);
    drop(s);
    ctx.request_repaint();
}
