---
type: decision
id: D-177
status: approved
date: 2026-12-19
tags: [decision, campaign, economy]
---
# D-177 Steeper Levels and Harder Chapters 4-5

## ✅ Decision (Gabr, 2026-12-19; Earl confirmed the same day)
Every 10 levels costs a lot more gold, and chapters 4-5 are a little harder:
- Levels 10-19 cost 2x the old gold, levels 20-29 cost 3x (`Config.LevelGoldTiers`).
- Chapter 4 enemies are 3% stronger, chapter 5 enemies 6% (`CHAPTER_HARDER` in `Campaign.luau`).

Earl answered "keep" when asked about [PR 213](https://github.com/mewiify/riftfall/pull/213) (2026-12-19, 23:02 UTC). It replaces [[D-158 Campaign Length Unchanged]], since D-158 kept level costs flat after level 10.

## Why
A launch playtest sim with all open PRs merged (2026-12-19) found heavy players clearing all 50 stages in about
50 minutes of play on day 1, not the 3 days D-158 expected. Gold for levels was the limit, not gems: unlocking the
Tower or weekly goals later changed almost nothing.

## Sim results (28 days, 8 players per play style, all open PRs merged)
| Play style | Before | After |
|---|---|---|
| Heavy (3 x 20 min a day) | day 1, about 50 min | day 3.5 (median), days 1-4 |
| Light (30 min a day) | day 2 | day 7 (median) |
| Casual (random team, 30 min) | about day 6.5 | about day 20; 1 of 8 still on stage 5-9 at day 28 |

Heavy players still reach Winter floor 59 and Tower 150 by day 28.

## Options Gabr turned down
- Small jump (1.5x / 2.5x) with chapters 4-5 at 5% / 10% harder: more random-team players got stuck on stage 5-9.
- Big jump with chapters 4-5 at 5% / 10% harder: light players took until day 8.

## Consequences
- More gold goes into levels, so the paid gold boosts in [[D-176 Paid Gold Boosts]] speed up the campaign more.
- Done after merging (PR 227): the nightly baseline and `StagePower.luau` (recommended power on the defeat screen) were refreshed with
  `--update-baseline` and `lune run tests/lune/stage_power`.
