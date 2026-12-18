# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, Campaign thread) | `earl/campaign-strays` | Morrow's new 1-1 lines about the hired swords | `src/shared/Progression/Story.luau` (the 1-1 opening scene only) | 2026-12-18 |
| Gabr (Claude, launch fixes) | `xcreativenamex/launch-hardening` | Launch fixes from the code review: art fallbacks, keep unknown heroes in saves + save version, rate limit and friend cache, more CI | the `CreateEditableImage` line in `src/client/CardRegions.luau`, `BattleUI.client.luau`, `ShortlistArt/`, `InterfaceArt/`, `Battlefields/`, `RiftwalkerArt/`, `DuelistArt/`, `HubView/MoonfallTitle.luau`, `SummonResults/GateArt/`; `updateRoster`, the template and load in `src/server/PlayerData.luau` (keeps every save key); `src/server/SaveMigrations.luau` (new); the `battleAction` handler and `weeklyBoard` action in `BattleService.server.luau`; `tests/saves.luau` (new); `.github/workflows/` (rules trigger, new checks); `tools/balance/` | 2026-12-18 |
