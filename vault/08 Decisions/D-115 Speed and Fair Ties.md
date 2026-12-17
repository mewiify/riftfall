---
type: decision
id: D-115
status: approved
date: 2026-12-15
tags: [decision, combat, speed]
---
# D-115 Speed and Fair Ties

## ✅ Decision (Earl, 2026-12-15)
Earl chose "1 and a bit of 4 in passives" from five options in the Mechanics thread.

- **Speed only sets the order inside a round.** Every hero still acts once per round. Faster heroes do not get extra turns.
- **Speed ties are fair.** A coin flip decides which side wins equal-speed ties in round 1, then the two sides take turns each round, so neither side always goes first.
- **A few heroes get passives that reward acting first.** For example, dealing more damage when the hero acts before its target.

## Still open
- Nothing. The heroes were chosen in [[D-116 First-Strike Passives]].

## Why
Mechanics simulated about 150,000 fights with the game's combat code:
- 20% more speed on one hero is worth about the same as 9% more attack.
- Equal speeds always went to the player's side, which won about 80% of mirror matches. That would make Duo Tower and PvP unfair.

## Status on 2026-12-16
In the game code: merged into main on GitHub (PR 1, commit 705a791 with D-116). The Campaign thread is pulling it into the Riftfall Game folder for Studio. A single flip for the whole fight still let one side win 73% of mirror matches in simulation; taking turns each round brings it to 49.6%. Campaign results change in 0.4% of fights. Tested in simulation, not yet in Studio. Full numbers: [[Speed Test 2026-12-16]].

Builds on [[D-013 Fight Timing]] and keeps [[D-023 Flex Heroes and No Speed Buffs]]. See [[Combat]].
