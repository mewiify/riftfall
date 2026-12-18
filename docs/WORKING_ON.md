# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, Campaign thread) | `earl/campaign-strays` | Morrow's new 1-1 lines about the hired swords | `src/shared/Progression/Story.luau` (the 1-1 opening scene only) | 2026-12-18 |
| Gabr (Claude) | `xcreativenamex/event-system` | Event system: winter event moves into a data file, no gameplay change | `src/shared/Events/` (new), `src/shared/Progression/WinterTower.luau` (becomes `EventTower.luau`), only the winter event lines in `src/client/HubUI.client.luau`, `src/server/PlayerData.luau` (no save key changes), `src/server/HubService.server.luau` and `src/server/BattleService.server.luau`, `tests/winter.luau`, `tests/lune/`, `tests/nightly/suites/`, `tools/sim/winter_sweep.luau` | 2026-12-18 |
