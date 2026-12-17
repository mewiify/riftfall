---
type: decision
id: D-137
status: approved
date: 2026-12-17
tags: [decision, modes, duo]
---
# D-137 Duo Season Climb

## ✅ Decision (Earl, 2026-12-17)
Earl chose **"Season climb from floor 1"** on the Duo Tower thread's card.
- Each season every pair starts again at floor 1 for the leaderboard.
- **Gems and cores** pay only for floors past a player's all-time best, so climbing again can't be farmed.
- **Gold** still pays on every win.
- Earl also approved a new save entry, `duoSeason` (season number and season best floor).

## Why
Gabr's code check found that pairs always played the floor after their all-time best. A pair stuck on a hard floor could never get onto a new season's leaderboard.

## Status
Built in PR 43, not merged or tested in Studio when this was written.

Builds on [[D-133 Duo Tower Rules]] and [[D-134 Duo Season Capsules]].
