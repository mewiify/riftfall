---
type: decision
id: D-107
status: approved
date: 2026-12-15
tags: [decision, modes, boss, shards]
---
# D-107 Boss Challenge and Timekeeper Shards

## Decision (approved by Earl)
- The Boss Challenge is very hard and is where Timekeeper shards drop.
- Each win has a **0.1% chance** of one shard. It is never guaranteed.
- **5 shards** are needed.
- **No daily limit.**
- **Auto replay** fights the boss again after every win, so players can farm it constantly.
- Players farming on auto replay should not be disconnected for being idle.

## How it works now (Claude's choices, not approved)
- Opens after campaign stage 2-10. It has its own saved team and no auto-fill. Losing costs nothing.
- The Clock Boss (placeholder name, no art) raises a Shield every 3rd turn. If the Shield is not broken before its next turn, Time Break hits every hero. It cannot be frozen.
- Stats: 35,000 health, 900 attack, 103 speed, 7% Shield, Time Break 250%.
- Every win pays 200 Gold and 50 XP. The first win also pays 1,000 Gems and 10 Cores.
- Five shards unlock Timekeeper by themselves. After that, every five give a copy. Timekeeper cannot be summoned, even in Studio.
- Replay turns Auto on, and stops on a loss, End Battle or when switched off.
- Idle players: Roblox disconnects after 20 minutes without input and has no setting to turn that off. After about 13 to 15 idle minutes on Replay, the game moves the player to a fresh server between fights and carries on.

## Tests (2026-12-15)
- 40 simulated five-hero teams after about 80 summons. Auto wins: 1 of 40 at level 25, 16 of 40 at level 30. Choosing moves: at least 27 of 40 at level 30.
- One measured team took 45 seconds per win at 2x speed, pause included. On average that is about 13 hours per shard and 63 hours for five.
- Not tested: the real server move. The place is not published, so it has nowhere to go yet. Picking the farming up on arrival was tested with a stand-in.

Code: `BossChallenge.luau`, `Rejoin.luau`, commit 5d88779. See [[Game Modes]].

![[05 Art and Audio/Assets/Interface/Previews/Phone-boss.jpg]]


> Update 2026-12-23: the Boss challenge gets auto-fill too. See [[D-179 Auto-fill Everywhere and Weekly Combo Goal]].
