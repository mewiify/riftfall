---
type: design
status: approved
stage: 8
updated: 2026-12-15
---
# Technical Overview

✅ Stage 8 signed off ([[D-073 Stage 8 Sign-off]]). Building has started. Current saving and phone art problems are in [[Phase 0 Audit]].

## Research (2026-12-14)
- **Orthographic camera** (true flat 2D view) is a **Studio-only beta**; published games can't use it yet. Source: https://devforum.roblox.com/t/studio-beta-build-2d-isometric-and-top-down-games-with-orthographic-camera/4966772
- Workarounds used today: draw everything in GUI, or a 3D scene with a near-zero field of view to fake flatness (older forum advice).
- **Server Authority** (server-run game with client prediction) is Roblox's current anti-cheat approach for real-time physics games: https://create.roblox.com/docs/projects/server-authority.md
- **Leaderboards:** built-in Friends/Global tabs from one ordered data store: https://create.roblox.com/docs/players/leaderboards.md
- **Player data keys** should include the user ID (for example `User_{UserId}`) so Roblox can delete data on request: https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten.md

## ✅ Approved
- Drawn entirely as GUI. ([[D-068 2D Drawn as GUI]])

- The server runs every battle; devices only animate and send taps. ([[D-069 Server Runs Battles]])


- Duo tower with anyone in your server; ranked PvP matchmaking across all servers. ([[D-070 Matchmaking]])

Matchmaking sources (community, 2026-12-14): queue-based matchmaking with MemoryStore queues and reserved servers: https://devforum.roblox.com/t/matchmaking-how-to-use-memorystorequeue/1515961 ; reserved vs public servers: https://devforum.roblox.com/t/public-servers-vs-reserved-servers/3471347

## ✅ Data
- ProfileStore, `User_{UserId}` keys, separate leaderboard stores. ([[D-071 Data Saving with ProfileStore]])

## ✅ Workflow
- Rojo + GitHub for code; Studio for UI and art; Claude in Studio case by case when allowed. ([[D-072 Tools and Workflow]])
