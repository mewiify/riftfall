# Nightly tests

Automated checks for the whole game's rules. They need no Studio, and nobody has to read the numbers to know
whether something broke: the run ends in **PASS**, **PASS with warnings** or **FAIL**.

```
lune run tests/nightly/run                 # quick, about 1 minute: use before merging
lune run tests/nightly/run full            # the overnight run, about 5 minutes
lune run tests/nightly/run quick content   # only some suites: data engine content economy days regression existing
lune run tests/nightly/run full --update-baseline   # accept today's numbers as the new normal
```

Run from the repo folder (Lune comes with `rokit install`). Results: `tests/nightly/out/report.md` (for people)
and `report.json` (for tools). Exit code 1 means at least one FAIL.

GitHub runs the full set every night at 07:00 UTC on `main` (`.github/workflows/nightly.yml`) and the quick set
on pull requests that change these tests. The report is on the run's summary page and in the `nightly-report`
artifact. A red run = a FAIL.

## What the results mean

- **FAIL**: something is broken. A crash, an impossible state (health above max, negative cooldowns, NaN),
  a fight that never ends, content even a maxed team cannot beat, the tutorial lost, an unfair Echo Duel,
  bad data (a passive or ability id the fight code never uses, a missing enemy, odds that don't add to 100%).
- **WARN**: a number moved away from `baseline.json`. Expected after an approved balance change. Read the
  list, make sure every change was meant, then run with `--update-baseline` and commit `baseline.json`.
  Unexpected changes are the useful ones: a change to one hero that moved fights it isn't in.
- **metric**: a measured number. All of them are in the report, and the next run compares against them.

Baselines are saved separately for quick and full runs. Everything uses fixed seeds, so the same code always
gives the same numbers.

## Suites (`suites/`)

| Suite | What it checks |
|---|---|
| data | Heroes, enemies, campaign, Tower/Duo/Winter floors, weekly challenges, tutorial, Codex combos, shop, dailies, expeditions are well formed and point at things that exist |
| engine | Thousands of random fights in every mode with random and nonsense choices: state stays sane after every turn, fights end, same inputs give the same fight, snapshots can be sent, end rules, Echo Duels mirror fairness |
| content | A maxed team beats every stage, the first Tower/Duo floors, every weekly challenge and the Clock Boss; the tutorial is always won; the difficulty curve per stage; how far maxed and level-15 teams climb each tower |
| economy | AFK pay rules, level costs and refunds, one-time gem sources, and whole new-player careers (auto, casual and look-ahead players) through the campaign: replays, walls, quit points, pulls |
| days | Day by day: a typical player (3 sessions of 20 minutes a day, offline rewards capped at 12 hours, daily tasks, login calendar, summons) with the real reward tables; a table of the day each chapter and the whole campaign is cleared. A report: it only fails if the simulation breaks. Assumptions are at the top of `suites/days.luau` |
| regression | Golden fights replayed exactly, and a hero win-rate table, to catch changes that reach further than meant |
| existing | `tests/lune/rules`, the rule tests that also run on every pull request |

## Adding checks

A suite returns `{ run = function(t) ... end }` and is loaded like game code (so `game`, `script`, `Random` and
`require(Shared.X)` work). It gets:

- `t.check(ok, name, detail)` a rule that must hold (FAIL if not)
- `t.warn(name, detail)` something odd, not broken
- `t.metric(key, value, tolerance, label, hidden)` a number compared with the baseline
- `t.note(markdown)` a table or line for the report
- `t.n(quick, full)` loop sizes, `t.parallel(suite, jobs)` to spread slow work over CPU cores (see economy)
- `t.load(path)`, `t.fs`, `t.serde`, `t.exec` for Lune's own libraries

Add the suite's name to `SUITES` in `run.luau`. These tests read game code but never change it.
