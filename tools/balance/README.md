# Fast battle simulator

`fast.c` is the fight rules (`BattleEngine.luau`) and Smart Auto (`SmartAuto.luau`) rewritten in C, for balance tests.
It is Riftfall's only battle simulator: the Rust copy (`tools/battle-sim`) was removed on 2026-12-20. It does not play
evolutions, Tower floor rules, Duo or the Echo Duels end rules yet; test those in the game code (Lune) until it does.
It plays Auto battles only: heroes use Smart Auto, enemies use the old Auto. Two modes:

- **Quick** (default): works out each option's result from the rules instead of playing it on a copy of the battle.
  It picks the same move as the game's Smart Auto about 98-99% of the time and moves the balance results very little.
  About 180,000 fights a second per CPU thread.
- **Exact** (`EXACT=1`): plays the real Smart Auto and gives exactly the same results as the game code. `check.py`
  proves it and uses this mode. About 85,000 fights a second per CPU thread. Use it to confirm a final decision.
Windows only.

## Set up once

```powershell
pip install ziglang
python -m ziglang cc -O3 -march=native -o tools/balance/fast.exe tools/balance/fast.c
```

## Every time the game code changes

Run these from the repo root. The first writes `data.txt` (heroes, enemies, rule numbers, opponents) and
`teams.txt` (20,000 random teams; `lune run tests/lune/export 5000 7` gives 5,000 teams from seed 7).
The second plays 140 teams in both the game code and `fast.exe` and must say `0 different`.

```powershell
lune run tests/lune/export
python tools/balance/check.py
```

If it says different, the C copy is missing a rule change: update `fast.c` to match the Lua.

## Use

`fast.exe DATA TEAMS THREADS`, then one command per line:

- `dump FILE [KEY VALUE ...]` writes one line per team: `team camp pvp boss`, the same numbers as `tests/lune/teams`.
- `eval [KEY VALUE ...]` prints one summary line (campaign average, then per hero: value with random teammates,
  value in its best teams, share of the best teams).

KEY VALUE pairs try a number without changing the game, for example `HeroData.Pyre.hp 820`,
`HeroData.Lancer.abilities.1.value 1.4`, `HeroData.Baker.passive.value 0.2` or `Effects.BURN_RATIO 0.05`.

```powershell
"dump tools/balance/out.txt HeroData.Pyre.hp 820" | tools/balance/fast.exe tools/balance/data.txt tools/balance/teams.txt 8
```

Results it saw before are reused, so asking again with one hero changed only replays fights with that hero.

`TABLE=FILE` also keeps every result in a file (1 GB, `TABLE_MB` changes the size of a new one), so no fight is played twice, even after a
restart or when several simulators run at once. The answers stay the same. Rebuilding `fast.exe` from changed code starts fresh by itself.
`OLD=1` ignores `TABLE`. `FOUGHT=1` prints how many fights were really played. Windows only.

For exact mode in PowerShell: `$env:EXACT = '1'` before running, `Remove-Item Env:EXACT` after.

## Balance every hero overnight

`search.py` changes hero numbers (health, attack, speed, ability and passive values, turns, cooldowns) until every hero
is inside its rarity's target band. It never changes how anything works.

```powershell
lune run tests/lune/export
python tools/balance/search.py 9      # at most 9 hours; stops by itself when every hero is inside, or nothing helps anymore
python tools/balance/apply.py         # writes the result into src/ and checks that every number reads back
```

- **Score:** campaign and bosses 70%, PvP 30%, over every possible team, so nothing is random. Targets are each rarity's average today.
  Bands, limits per role and the Mythic "no solo carry" line are at the top of the file.
- **Learning:** it measures once what every number does, then corrects that after every try. A change that made things
  worse is never tried again in that direction for the same problem.
- **Each change** is found in Quick mode and kept only if Exact mode agrees.
- **Files:** `RESULTS.txt` (report) and `search.json` (state) are written after every round. Stop it any time, or make a file
  `tools/balance/STOP`; the next run carries on. Delete `search.json` to start over.

## Auto fill's team list

Auto fill (`Rules.autoFill`) picks the best team in `src/shared/Progression/TestedTeams.luau` whose 5 heroes the
player owns, with a bonus for their levels and stars, and falls back to the old power-based fill otherwise. Remake
that list after balance changes, from a dump of the current game:

```powershell
lune run tests/lune/export
$env:EXACT = '1'; "dump tools/balance/out.txt" | tools/balance/fast.exe tools/balance/data.txt tools/balance/teams.txt 8; Remove-Item Env:EXACT
lune run tests/lune/tested_teams tools/balance/out.txt
lune run tests/lune/autofill_check 300 1
```

`tested_teams` scores each team as 0.7 campaign + 0.3 boss (pass `camp=`, `boss=`, `pvp=` to change it) and keeps a
few thousand. `autofill_check` plays the new and old picks on random rosters with the real fight code.

