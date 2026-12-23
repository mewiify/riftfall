---
type: decision
id: D-102
status: approved
date: 2026-12-15
tags: [decision, modes, tower]
---
# D-102 Tower

## Decision (approved by Earl)
- The Modes button opens the Tower. Boss Challenges and Duo Tower show as coming later.
- One floor at a time, with the best floor saved. No top floor, no limit on tries, and losing costs nothing.
- Everyone gets the same floors.
- It opens after clearing campaign stage 1-5.
- The Tower has its own saved team and shows the enemies first ([[D-064 Team Builder]]). No auto-fill ([[D-065 Hero Card, Auto-fill, Starter Heroes]]).
- Enemies get a little stronger each floor. Every 5th floor adds a rule shown before the fight. Every 10th floor is a boss.
- Each floor pays once: gold on every floor, plus Rift Cores and gems on every 5th.
- **Heroes heal fully between floors and can be reused as often as you like.**
- **No Timekeeper shards in the Tower.** Earl will decide where they come from later.

## Claude's placeholders (not approved, tune in playtests)
- Rules, in order: enemies start with a 25% Shield; your heroes start with Chill; healing is halved; enemies start with Rally; enemies are 20% faster. Boss floors have a rule too.
- Enemy strength starts at 1.1 and grows 0.06 per floor. Boss floors use 55% of that.
- Gold is 150 + 20 per floor. Rule floors add 150 gems and 1 Core. Boss floors add 300 gems and 3 Cores.

## Balance test (simulated, 2026-12-15)
- 60 new accounts with 27 summons, 5 team slots and 1,200 gold, spending only Tower rewards: half stopped by floor 29, the lowest at 19 and the highest at 90.
- The longest winning fight in that test was 18 rounds.

Update: 13 more rules were added in [[D-112 Tower Floor Rules]], with a new balance test.

Code: `Riftfall Game/src/shared/Progression/Tower.luau`, commit bd162d1. See [[Game Modes]].


> Update 2026-12-23: the Tower gets auto-fill too. See [[D-179 Auto-fill Everywhere and Weekly Combo Goal]].
