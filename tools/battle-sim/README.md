# battle-sim: Riftfall's fight rules in Rust

A fast copy of the game's combat code for balance testing. It plays fights **exactly** like
`src/shared/Combat` (BattleEngine, Evolutions, SmartAuto), turn for turn and number for number, about
400 times faster than running the Luau in Lune.

It reads every number from the game files, so a change to HeroData, EnemyData, Effects, Evolutions or
SmartAuto weights only needs a fresh export, not a code change. A change to the *rules* (BattleEngine,
Evolutions, SmartAuto code) needs the same change here; `check.py` tells you when the two disagree.

## What it covers

Everything the game's fight code does, including:
- every hero passive and ability, all 58 evolution paths, Snowglobe traps, Taunt, Bodyguard, Bastion
- Smart Auto (tries every move on a copy of the battle and scores it with the real weights), old Auto
- campaign, Tower floor rules (all 18), boss fights, Duo Tower (two owners, partner evolutions),
  Echo Duels PvP end rules (sudden death, round-30 health check, draws), mixed enemy groups
- TeamPower (`tests/lune/TeamPower.luau`): the same strength numbers as `tests/lune/teams`

Gabr's `tools/balance/fast.c` is a different tool with a different goal: its EXACT mode has no
evolutions, Tower rules or Duo, and its QUICK mode is an estimate (it agreed with the game on 443 of
1,957 teams in our test). This one has no quick mode; every answer is the game's answer.

## Setup

1. Install Rust: https://rustup.rs (one installer, then `cargo` works).
2. Lune 0.11.2 is already pinned in `rokit.toml` (`rokit install`).
3. From the repo root:

```
lune run tests/lune/sim_export tools/battle-sim/data.json
cd tools/battle-sim
cargo build --release
```

The program is `tools/battle-sim/target/release/battle-sim` (`.exe` on Windows). Run the export again
whenever hero or enemy data changes. `data.json`, `target/` and `out/` are not committed.

## Commands

```
battle-sim teams  DATA TEAMS.txt OUT.txt [THREADS] [CHANGES.json] [evo=A|B]
battle-sim serve  DATA TEAMS.txt [THREADS]
battle-sim trace  DATA SPECS.json OUT.txt
battle-sim fights DATA SPECS.json [THREADS]
battle-sim bench  DATA [SECONDS]
```

- **teams**: TeamPower strength of each team, one line per team, the same format as
  `lune run tests/lune/teams` (`front,front|back,back,back camp pvp boss`). `TEAMS.txt` holds one
  `front|back` line per team (`lune run tests/lune/export COUNT SEED` writes one in `tools/balance/`).
  `CHANGES.json` is the same `{ "HeroData.Pyre.atk": 120, ... }` map that `TeamPower.set` takes.
  `evo=A` or `evo=B` evolves every hero on both sides.
- **serve**: works like `fast.exe`: send commands on stdin.
  `ref M S M S M S` sets the reference averages and spreads; `eval [KEY VALUE ...]` prints fast.c's
  report line; `dump FILE [KEY VALUE ...]` writes per-team strengths. Add `evo=A` or `evo=B` to evolve
  everyone. Results are cached, so changing one hero only replays the fights that hero is in.
- **trace / fights**: play fights described in a specs file (`lune run tests/lune/sim_trace gen`).
- **bench**: fights per second on one thread.

Keys for changes: `HeroData.<Id>.hp|atk|spd`, `HeroData.<Id>.passive.value|team|turns|ambushValue`,
`HeroData.<Id>.abilities.<N>.value|cooldown`, `Effects.<KEY>`, `Tuning.<KEY>`, `Evolutions.<KEY>`,
`SmartAuto.<weight>`.

## Proof it matches the game

```
python tools/battle-sim/check.py [FIGHTS] [SEED] [teams N]
```

It exports fresh data, makes random fights of every kind (campaign, Tower with random rules, bosses,
Duo, PvP, evolved and unevolved heroes, Smart and old Auto), plays them in the real Luau engine and in
Rust, and compares the full state of every unit after every turn: health, shields, attack, speed, every
effect, cooldowns, traps. Numbers are compared as exact 64-bit floats, not rounded. `teams N` also
compares N TeamPower results. Prints PASS or FAIL.

Results (2026-12-18, main 2f2590d and again after merging 06c3877): 22,900 random fights (seeds 1, 2, 3,
4, 9) identical on every turn; 240 TeamPower teams (26,880 fights) identical; 1,957 teams identical to
fast.c's EXACT mode.

## Speed

On a 4-core cloud container, 2,000 teams x 112 TeamPower fights (224,000 fights, Smart Auto on):

| | time | fights/s |
|---|---|---|
| Lune (game code, 4 processes) | ~11 min (from 200 teams in 68 s) | ~330 |
| **battle-sim** (`-C target-cpu=native`) | 1.4 s | ~164,000 |
| fast.c EXACT (no evolutions, Tower rules or Duo) | 1.2 s | ~190,000 |
| fast.c QUICK (an estimate) | 0.6 s | ~400,000 |

One thread: ~33,600 fights/s. Speed-ups that kept it exact: each TeamPower pairing is built once and rescaled for every search step
(`Battle::rescale_side`), Smart Auto plays its last option on the battle itself and skips zero score terms, living units kept as a bitmask per side (no
list scans), Smart Auto reuses its two spare battles and score buffers instead of copying or clearing
them, and skips re-checking a move it already knows is allowed. `serve` and the app reuse earlier
results, so trying a change to one hero only replays the fights that hero is in.

## Desktop app (Windows)

`riftfall-sim` is a window app on top of the same engine. Tabs: **Hero balance** (every hero's strength
over 2,000 random teams, sortable), **Best teams** (the best random teams, plus a hill-climbing search that
keeps making the single hero swap or row swap that helps most; must-include / leave-out filters; rank by
overall, campaign, PvP or bosses; every number an exact measurement), **Timed run** (fresh random teams on
every core for as many minutes as you pick, with live charts: hero strength over time, hero strength now with
95% margins, fights per second, and how strong the teams are; plus a live table split by campaign / PvP / bosses,
Mythic pairs and the strongest teams so far; `cargo test --features app --bin riftfall-sim` checks its running
totals give the same numbers as the Hero balance report), **Auto balance** (experimental: nudges each hero's attack and health, at most ±30%, until heroes line up by
rarity, Mythic > Legendary > Epic > Rare > Common with small gaps; team units such as Timekeeper are judged by
their best 3% of teams so being weak alone is fine; by default it keeps going until Stop, with fresh random teams every round and small tweaks judged on the
average of recent rounds; a Keep column leaves chosen heroes exactly as they are (Timekeeper by default);
suggestions only, nothing changes in the game; a Timed run
can switch to it by itself once no hero's number moves more than 0.05% in 30 seconds), **Explorer** (experimental: runs nonstop, tweaking every hero's attack, health, passive and ability numbers,
and keeps every set of up to 6 changes that makes a hero the strongest by 0.3% or more; on Stop the results are
grouped per hero, smallest changes first, and can be saved as a text file; fights a tweak can't affect are reused,
about 3x fewer fights per tweak), **Try changes** (change any hero, effect, tuning or Smart Auto number
and see every hero before and after), **Team tester** (one team vs the same opponents, and how many random
teams it beats), **Watch a fight** (one fight turn by turn with health bars and effects), **Updates**.
Evolution (none, all A, all B) applies to every tab.

Every time it opens it updates itself (`src/bin/riftfall-sim/update.rs`):
1. `git fetch` + reset its own clone to GitHub `main` (in `%LOCALAPPDATA%\RiftfallSim\repo`, never
   anyone's working folder),
2. if `tools/battle-sim` changed since it was built, runs `cargo build` and restarts as the new version,
3. re-exports `data.json` from the game code with Lune (downloads Lune 0.11.2 once if needed) and picks
   the random teams again when HeroData changed,
4. plays 150 random fights in the game code and in Rust and shows "Matches the game" or what differs.

Install (needs git with access to the repo, and Rust):

```
git clone https://github.com/mewiify/riftfall.git %LOCALAPPDATA%\RiftfallSim\repo
cd %LOCALAPPDATA%\RiftfallSim\repo\tools\battle-sim
set RUSTFLAGS=-C target-cpu=native
cargo build --release --features app --bin riftfall-sim
mkdir %LOCALAPPDATA%\RiftfallSim\app
copy target\release\riftfall-sim.exe %LOCALAPPDATA%\RiftfallSim\app\RiftfallSim.exe
git -C %LOCALAPPDATA%\RiftfallSim\repo rev-parse HEAD:tools/battle-sim > %LOCALAPPDATA%\RiftfallSim\built_tree.txt
```

Then make a desktop shortcut to `%LOCALAPPDATA%\RiftfallSim\app\RiftfallSim.exe`. A different repo URL can
go in `%LOCALAPPDATA%\RiftfallSim\repo_url.txt`. It also runs on Linux (`~/.local/share/RiftfallSim`).

## How the code is laid out

- `src/data.rs`: reads `data.json` (made by `tests/lune/sim_export.luau`), change keys
- `src/engine.rs`: BattleEngine + Evolutions hooks
- `src/smart.rs`: SmartAuto
- `src/power.rs`: TeamPower, `teams`, `serve` (Evaluator with result cache), `bench`
- `src/trace.rs`: the per-turn trace used for the exactness proof
- `src/bin/riftfall-sim/`: the desktop app (`main.rs` screens, `update.rs` self-update)
- `src/spec.rs`, `src/main.rs`: specs files and the command line

Exactness details that matter when you port a rule change: Lua loops over a fresh list snapshot
(`aliveOn`, `hittable`); `table.sort` is Luau's own algorithm (ported in `luau_sort`, so ties land the
same way); Burn/Poison ticks are decremented in place and the list is trimmed after the loop; Smart Auto
adds the score terms in Luau's key order (exported as `weightOrder`).
