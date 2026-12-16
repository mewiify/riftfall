---
type: decision
id: D-112
status: approved
date: 2026-12-15
tags: [decision, modes, tower]
---
# D-112 Tower Floor Rules

Earl approved all 13 new floor rules ("I like them all"). They add to the 5 in [[D-102 Tower]], which stay as they were.

## Rules, in the order they appear
Every 5th floor has a rule. Floors 5 to 25 keep the first five.

| Floor | Rule | What it does |
|---|---|---|
| 30 | Thorns | Enemies deal 20% of hit damage back to the attacker |
| 35 | Enrage | Enemies below half health deal 50% more damage |
| 40 | Rift Surge | Every effect lasts 1 turn longer, for both sides |
| 45 | Last Stand | The last enemy standing has double attack |
| 50 | Regrowth | Enemies start with Regen |
| 55 | Guarded back row | The enemy back row starts with a 50% Shield |
| 60 | Flipped | Enemies attack your back row first |
| 65 | Locked abilities | Your heroes' abilities start on cooldown |
| 70 | Exposed | Your back row starts Marked |
| 75 | Humble floor | Only Common and Rare heroes can fight |
| 80 | Short fuse | Win within 20 rounds or you lose |
| 85 | Burn-proof, Poison-proof or Chill-proof | Enemies cannot be given that effect. It changes each time the rule appears |
| 90 | Sealed slot | Only 4 heroes can fight (never before floor 50) |

From floor 95 the list of 18 starts over from the first rule. From floor 60, boss floors have two rules: 60 is Flipped + Shielded, 70 Exposed + Cold start, 80 Short fuse + Weak healing, 90 Sealed slot + Fired up.

## How Claude read the details (not separately approved)
- Thorns counts the health an enemy loses to attacks and abilities, not Burn or Poison ticks. It applies no effects, does not use up Mark, never bounces back and never defeats a hero. Shields and Guard's passive still reduce it.
- Rift Surge also makes Taunt last one turn longer. Mark has no turn count, so it does not change.
- Flipped changes single-target attacks. Taunt still draws them, and the Mess Boss's Smash still hits the front row.
- "Big Shield" is 50% of max health. "Within 20 turns" counts rounds, like the normal 60-round limit.
- The rule is called Locked abilities because "Cold start" is already the name of the Chill rule on floor 10.
- Rules that never share a boss floor: Humble and Sealed, Weak healing and Regrowth, Shielded and Guarded back row, Enrage and Last Stand, Flipped and Exposed.
- A saved team that breaks Humble or Sealed stays saved, but cannot start. Heroes can be taken out one at a time; only adding one that breaks the rule is refused.

## Balance test (simulated, 2026-12-15)
Four groups of 60 new accounts, same method as in [[D-102 Tower]]. Rewards and enemy strength were not changed.

| | Old rules | New rules |
|---|---|---|
| Half of accounts stop by floor | 29 in all four groups | 40, 40, 40 and 49 |
| Highest floor | 73 to 84 | 73 to 84 |
| Cleared floor 30 or more | 23 to 29 of 60 | 37 to 41 of 60 |

Floor 30 is easier because its boss now has Thorns instead of Swift. Only a few accounts got past floor 70, so the later rules have little balance data.

Code: `Riftfall Game/src/shared/Progression/Tower.luau` and `src/shared/Combat/BattleEngine.luau`. See [[Game Modes]].
