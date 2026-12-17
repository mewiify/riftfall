---
type: decision
id: D-128
status: approved
date: 2026-12-17
tags: [decision, progression, economy]
---
# D-128 AFK Rewards

## ✅ Decision (Earl, 2026-12-17)
Earl approved Gabr's AFK rewards change (PR 21, "allow rewards change"). It replaces the old offline rewards.
- Rewards build up for **up to 12 hours**. The old limit was 8.
- The timer runs in menus and offline, and **pauses during battles**.
- A new player's **first 12 hours of saved time pay 5 times the gold**. XP is not boosted.

## How it works (Gabr's numbers in PR 21)
- The game acts as if the player keeps winning their best-paying campaign stage. Each AFK win takes 1.5 times as long as the player's own clear and pays 3% of that stage's gold and XP.
- A new clear only replaces the saved stage if it pays better, so progress never lowers the pay.
- Until a clear time is known, it assumes 100 seconds.

## Status
On main since 2026-12-17 (commit 3a1bcfb). Server side only. Saving across real servers is not tested yet.

## Consequences
- Updates the "light, capped" offline layer in [[D-016 Core Loop and Check-ins]]. It should still stay secondary to playing.
- The draft convenience pass sold a 12-hour limit, which is now free. The pass has no AFK perk instead ([[D-135 Launch Shop]]).
- The blueprint's 8-hour figures for offline gold and XP are out of date. Automatic summoning's 8 hours is a separate draft and is not changed by this.

Code: `Afk.luau`, `Config.luau`, `PlayerData.luau`, `HubService.server.luau`, `BattleService.server.luau`.
