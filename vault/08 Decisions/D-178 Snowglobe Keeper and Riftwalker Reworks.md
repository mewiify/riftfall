---
type: decision
id: D-178
status: approved
date: 2026-12-20
tags: [decision, heroes, balance]
---
# D-178 Snowglobe Keeper and Riftwalker Reworks

## Decision (Gabr, 2026-12-20; Earl to see)
Gabr liked how both Mythics felt, but the balancer could only make them busted or terrible: each fed its own
passive (Flurry Shake filled Snowfall alone, Unravel stacked 3 debuffs for Rift Power), so they carried weak teams.
Both kits are rebuilt from smooth, capped effects, and the balancer set every number.

**Snowglobe Keeper, Winter Guardian** (Mythic Support, back row, winter event only). Replaces the kit in [[D-139 Snowglobe Keeper]].
- **Winter Hush** (passive): Chilled enemies deal 47% less damage. Replaces Snowfall's blizzard.
- **Snowglobe** (cooldown 5): globe the ally with the least health for 1 turn. They can't be hit and heal 28% of their max health. The globe now holds allies, never enemies.
- **Flurry Shake** (cooldown 3): hit every enemy for 73% of my attack and Chill them.
- **Snow Dome** (cooldown 4): give every ally a 23% Shield. Replaces Keepsake.
- Stats: 970 health, 150 attack, 123 speed.
- Evolutions: A, **Glass Shelf**: Snowglobe globes the two allies with the least health. B, **Thaw**: an ally leaving my globe gets Rally.

**Riftwalker, Rift Weaver** (Mythic DPS, either row). Same art and clips ([[D-147 Riftwalker v2]]).
- **Rift Power** (passive): 20% more damage for every debuff across the enemy team, up to 12 debuffs.
- **Unravel** (cooldown 4): hit an enemy for 26% of my attack, then Burn, Poison and Chill it.
- **Rift Tear** (cooldown 3): hit every enemy for 64% of my attack. Every enemy with no debuff copies one debuff from the enemy with the most.
- **Void Step** (cooldown 3): hit the enemy with the most debuffs for 85% of my attack, plus 48% more for each debuff on it (up to 3), then remove those debuffs.
- Stats: 900 health, 190 attack, 100 speed.
- Evolutions: A, **Convergence** uses the same 12-debuff cap. B, **Rift Anchor** is unchanged.

## Result (fast simulator, exact mode, Mythic targets from `tools/balance/search.py`)
| Hero | Random teammates (0.85 +-0.12) | Best teams (2.03 +-0.08) | Share of best teams (x2.87, half to double) | Weak-team carry (below 0.35) |
|---|---|---|---|---|
| Riftwalker | 0.74 | 2.09 | x2.99 | 0.32 |
| Snowglobe Keeper | 0.76 | 1.97 | x4.66 | 0.28 |

## Consequences
- The art and ability icons for Snowglobe Keeper should show the globe holding an ally, not an enemy.
- Hero ids, ability ids and evolution path keys are unchanged, so no save data changes.
