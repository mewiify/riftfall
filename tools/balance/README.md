# Fast battle simulator

`fast.c` is the fight rules (`BattleEngine.luau`) and Smart Auto (`SmartAuto.luau`) rewritten in C, for balance tests.
It plays Auto battles only: heroes use Smart Auto, enemies use the old Auto. It gives the same results as the game code
(`check.py` proves it) and plays about 50,000 fights a second per CPU thread, about 1,000 times faster than Lune.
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
