---
type: decision
id: D-105
status: approved
date: 2026-12-15
tags: [decision, campaign, enemies, interface]
---
# D-105 Chapter 2 and New Enemies

## Decision (approved by Earl)
- A second campaign chapter, stages 2-1 to 2-10, with new enemies that each have one simple idea: one heals, one Shields its allies, one Poisons, one hits the back row. They also join the Tower ([[D-102 Tower]]).
- An **Index** in the Units screen shows the unit card of every hero, owned or not.

## Claude's placeholders (not approved, tune in playtests)
| Enemy | Row | Health / Attack / Speed | What it does |
|---|---|---|---|
| Mender | Back | 650 / 120 / 102 | Every 2 turns, heals the weakest ally for 15% of their max health |
| Shieldbearer | Front | 1200 / 130 / 94 | Every 2 turns, gives the weakest ally a 15% Shield |
| Spitter | Back | 600 / 150 / 106 | Attacks Poison the target |
| Lurker | Front | 850 / 150 / 112 | Attacks skip the front row and hit the back row |

- Names are working labels. They are lettered circles until Earl approves art ([[Unit Art Workflow]]).
- 2-10 reuses the Mess Boss with a Shieldbearer, a Spitter and a Mender.
- In the Tower they appear from floor 11.

## Balance test (simulated, 2026-12-15)
40 new accounts played the whole campaign on auto. All finished. Typical team level was 7 at 2-1 and 15 at 2-10. The hardest stop was 2-10, with about 10 replays of earlier stages; it was eased slightly after that run. The Tower climb test still has half of new accounts stopping by floor 29.

Code: `Riftfall Game/src/shared/Combat/EnemyData.luau` and `src/shared/Progression/Campaign.luau`, commit 6724411. See [[Game Modes]].
