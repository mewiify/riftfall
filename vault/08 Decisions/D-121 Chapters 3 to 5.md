---
type: decision
id: D-121
status: approved
date: 2026-12-15
tags: [decision, campaign]
---
# D-121 Chapters 3 to 5

## Decision (approved by Earl)
- The campaign runs up to stage 5-10, and that is where it ends for the playtest version.

## Claude's placeholders (not approved, tune in playtests)
- The 30 new stages use only enemies that were already in the game. No new enemies, rules or mechanics.
- First clears pay 350 gems, the same as every other stage. Gold, XP and Rift Cores keep rising slowly.
- The Mess Boss ends each chapter again, with different helpers.
- After 5-10 the Campaign screen says "More chapters coming soon". Cleared stages can be replayed.

| Stage | Front row | Back row | Strength |
|---|---|---|---|
| 3-1 | Brute, Brute | Spitter, Slinger | x3.65 |
| 3-2 | Grunt, Grunt | Slinger, Slinger, Mender | x4.1 |
| 3-3 | Lurker, Brute | Spitter, Spitter | x4.1 |
| 3-4 | Shieldbearer, Grunt | Slinger, Slinger, Spitter | x3.8 |
| 3-5 | Brute, Brute | Slinger, Mender, Mender | x3.75 |
| 3-6 | Lurker, Lurker | Spitter, Slinger | x4.6 |
| 3-7 | Shieldbearer, Shieldbearer | Spitter, Slinger, Slinger | x4.1 |
| 3-8 | Lurker, Shieldbearer | Spitter, Spitter, Slinger | x4.3 |
| 3-9 | Brute, Brute | Spitter, Slinger, Mender | x4.1 |
| 3-10 Boss | Mess Boss, Lurker | Spitter, Slinger | x2.45 |
| 4-1 | Shieldbearer, Brute | Slinger, Slinger, Slinger | x4.2 |
| 4-2 | Lurker, Grunt | Spitter, Slinger, Mender | x5.2 |
| 4-3 | Grunt, Grunt | Spitter, Spitter, Slinger | x4.9 |
| 4-4 | Lurker, Brute | Slinger, Slinger, Mender | x4.8 |
| 4-5 | Shieldbearer, Brute | Spitter, Spitter, Spitter | x4.5 |
| 4-6 | Lurker, Lurker | Slinger, Slinger, Mender | x5.2 |
| 4-7 | Shieldbearer, Shieldbearer | Spitter, Slinger, Mender | x5.4 |
| 4-8 | Brute, Brute | Spitter, Spitter, Mender | x4.9 |
| 4-9 | Lurker, Shieldbearer | Slinger, Slinger, Mender | x5.7 |
| 4-10 Boss | Mess Boss, Brute | Slinger, Slinger, Mender | x2.6 |
| 5-1 | Lurker, Brute | Spitter, Slinger, Slinger | x5.2 |
| 5-2 | Shieldbearer, Grunt | Spitter, Spitter, Mender | x5.9 |
| 5-3 | Brute, Brute | Spitter, Slinger, Slinger | x5.1 |
| 5-4 | Lurker, Lurker | Spitter, Spitter, Slinger | x5.8 |
| 5-5 | Shieldbearer, Brute | Slinger, Mender, Mender | x5.9 |
| 5-6 | Lurker, Brute | Spitter, Spitter, Mender | x6 |
| 5-7 | Shieldbearer, Shieldbearer | Slinger, Slinger, Slinger | x5.95 |
| 5-8 | Lurker, Shieldbearer | Spitter, Spitter, Mender | x6.6 |
| 5-9 | Lurker, Lurker | Spitter, Slinger, Mender | x6.5 |
| 5-10 Boss | Mess Boss, Brute | Spitter, Slinger, Slinger | x3.2 |

Strength multiplies an enemy's base health and attack. The Mess Boss starts far stronger than the others, so its stages use lower numbers.

## Balance test (simulated, 2026-12-15)
120 new accounts played on auto with their own summons and gold, using the current combat rules (D-115, D-116) and the real pity rules. They earned nothing from the Tower, Boss Challenge or offline rewards.

| Arriving at | Typical team level | Most accounts |
|---|---|---|
| 3-1 | 13 | 11 to 17 |
| 4-1 | 19 | 16 to 21 |
| 5-1 | 24 | 21 to 29 |
| 5-10 | 28 | 24 to 30 |

- 118 of 120 finished. The typical account replayed 48 stages over the whole campaign.
- Most new stages are won on the first try by 76% to 96% of accounts.
- Walls (share that won first try): 3-7 (62%), 3-9 (62%), 3-10 (46%), 4-7 (60%), 4-10 (60%), 5-10 (58%). The slower quarter needed 2 to 5 replays at these.
- At 5-10, 30 of 120 auto-filled teams could not win even at level 30. 28 of them won by changing to other heroes they owned. The last 2 found no winning team in 150 tries.

## Studio check (2026-12-15)
Played with a maxed test team: 3-5, 4-8, 5-7 and 5-10 at PC size, and 3-8, 4-5, 5-5 and 5-10 at phone size (iPhone 17 Pro). All were won. The stage picker was checked at phone size, and the end note and its pop-up at both sizes.

## Campaign story (2026-12-17)
Earl chose "Full story now": stage names, boss names, lines before and after stages with the hero-or-Guard rule, a bell mark at chapter ends, and the 5-10 Tomorrow reveal.

- Built in [PR 44](https://github.com/mewiify/riftfall/pull/44), merged into main on 2026-12-17 as `f78990e`.
- A scene plays the first time a player enters a stage and the first time they clear it. Every scene has Skip. Nothing plays in the tutorial, Tower or Boss Challenge.
- Checked in Studio: the merged game at PC size. iPhone size was checked with Expeditions and Settings in, but not since the results screen, menu animations and team builder.
- Not in the game: six spoken tutorial lines, and art for Morrow, the boy, The Memory and the goggle.
- Seen scenes are not saved, so the opening of an unbeaten stage plays again after rejoining.
- Some boss lines mention powers the fights do not have (Icebreaker, Assembly Line, First Mistake).

Code: `src/shared/Progression/Story.luau` (lines) and `src/client/StoryScene.luau` (scene player).

## Worth knowing
- The level cap is still 30, and typical teams reach 28 by the end. Harder stages after this need a higher cap. The [[Game Blueprint]] proposes 50, which is not approved.

Code: `Riftfall Game/src/shared/Progression/Campaign.luau`, on main since 2026-12-16. See [[D-105 Chapter 2 and New Enemies]] and [[Game Modes]].
