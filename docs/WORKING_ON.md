# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, Campaign thread) | `earl/stage-stars` | Stage stars and chapter chests (PR open, waiting for Earl and a Studio test) | `src/shared/Progression/StageStars.luau` (new), round limits in `Campaign.luau`, `stageStars` in `PlayerData.luau`, the win block in `BattleService.server.luau`, `claimChest` in `HubService.server.luau`, one dispatch line in `HubUI.client.luau`, the stage card and chapter picker in `HubView/init.luau` | 2026-12-18 |
| Earl (Claude, Campaign thread) | `earl/campaign-strays` | Morrow's new 1-1 lines about the hired swords | `src/shared/Progression/Story.luau` (the 1-1 opening scene only) | 2026-12-18 |
| Earl (Claude, Rust battle sim thread) | `earl/rust-battle-sim` | Exact Rust copy of the fight rules for fast sims | `tools/battle-sim/` (new), `tests/lune/sim_export.luau` + `tests/lune/sim_trace.luau` (new). No game code touched. | 2026-12-18 |
