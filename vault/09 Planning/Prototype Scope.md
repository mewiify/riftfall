---
type: design
status: approved
stage: 9
updated: 2026-12-14
---
# Prototype Scope

✅ Approved. Building started 2026-12-14 ([[D-078 Planning Complete, Build Go-ahead]]).

## ✅ Approved ([[D-074 Prototype Size]])
- Combat test first; if it works, grow into the core loop slice.
- Placeholder art plus one real chibi hero.

## ✅ Combat test contents ([[D-075 Combat Test Contents]])
1. **Heroes (6):** 3 Common starters with no abilities whose passives combo; 3 rarer heroes with 1, 2, and 3 abilities. Approved: [[Prototype Hero Drafts]] ([[D-076 Prototype Heroes]]).
2. **Effects:** only 3 of the planned 6-8 shared effects.
3. **Enemies:** 4 fights of rising difficulty, the last a mini-boss.
4. **Real chibi hero:** the 3-ability hero (most animation to test).
5. **Tested on:** PC and phone.

## ✅ "Done" criteria ([[D-077 Combat Test Done Criteria]])
1. All 4 fights play start to finish on PC and phone without errors.
2. Turn order, abilities with cooldowns, manual and auto all work.
3. All three combo chains trigger and are readable in battle.
4. The mini-boss is hard on auto but winnable with good manual timing.
5. A first-time tester can explain Burn, Shield, and Mark after one fight without being told.
6. Pyre's chibi animates smoothly (idle, attack, ability, hit).
7. Earl plays it and judges it fun. Pass: move to the core loop slice. Fail: fix and retest.

## Build log
- **2026-12-14:** Combat test built and playable in Studio. Code: `Desktop/Auto Battler/Riftfall Game`, GitHub `mewiify/riftfall`, synced with Rojo 7.7.1.
  - Safety limit counted in **rounds** (60), so it stays far beyond normal fights ([[D-015 Fight Safety Limit]]).
  - First balance pass (simulated): fights 1-3 win on auto; the mini-boss loses on auto and is won by a player who times abilities (Bulwark before Smash, Detonate after stacking Burns). Random tapping wins about 4% of the time.
  - 2x speed added; floating numbers no longer overlap.
  - ✅ Earl judged it good ([[D-079 Combat Test Feels Good]]). Not yet checked: first-time tester, Pyre chibi art, phone on a real device.
- **2026-12-14:** Core loop slice built (Earl chose to start it before the chibi art; he will switch to the Fable model to make the art). Saving (ProfileStore), 10 campaign stages, summoning with odds and pity, levels/stars/refund, team builder with auto-fill, offline rewards. Placeholder rules not yet approved by Earl: gems only on first clear; Summon/Campaign/Rewards buttons on the right column; first 10-summon guarantees an Epic; starter player gets 1000 gems.
