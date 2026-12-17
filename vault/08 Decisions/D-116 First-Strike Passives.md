---
type: decision
id: D-116
status: approved
date: 2026-12-15
tags: [decision, combat, heroes, speed]
---
# D-116 First-Strike Passives

## ✅ Decision (Earl, 2026-12-15)
"I like all four as of now, but eventually all units will be reworked, add that to the checklist and planning."

Each line is added to the hero's current passive:

| Hero | Added line |
|---|---|
| Acrobat | If I act before my target this round, I deal 30% more damage. |
| Falconer | If I act before my target this round, it counts as Marked for my hit. |
| Skater | If I act before my target this round, my Chill lasts 1 turn longer. |
| Lancer | If my target has already acted this round, I deal 30% more damage. |

## Future plan: rework all units
Earl plans to rework every unit eventually, so these four lines are for now. When the rework happens and what changes are not decided. It is on the [[Build Checklist]] under later updates.

## Status on 2026-12-16
In the game code: merged into main on GitHub (PR 2, commit 705a791). Numbers are placeholders.

Simulated win rate of teams with the hero against teams without it (2,000 random pairs):

| Hero | Before | After |
|---|---|---|
| Acrobat | 42.7% | 51.8% |
| Falconer | 42.2% | 48.4% |
| Skater | 46.7% | 46.1% (line too small to matter) |
| Lancer | 48.0% | 54.6% |

Campaign difficulty is basically unchanged. Not yet tried in Studio.

Follows [[D-115 Speed and Fair Ties]].
