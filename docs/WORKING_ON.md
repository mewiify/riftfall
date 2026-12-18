# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, Campaign thread) | `earl/stage-stars` | Stage stars and chapter chests (PR open, waiting for Earl and a Studio test) | `src/shared/Progression/StageStars.luau` (new), round limits in `Campaign.luau`, `stageStars` in `PlayerData.luau`, the win block in `BattleService.server.luau`, `claimChest` in `HubService.server.luau`, one dispatch line in `HubUI.client.luau`, the stage card and chapter picker in `HubView/init.luau` | 2026-12-18 |
| Earl (Claude, Campaign thread) | `earl/campaign-strays` | Morrow's new 1-1 lines about the hired swords | `src/shared/Progression/Story.luau` (the 1-1 opening scene only) | 2026-12-18 |
| Earl (Claude, Campaign thread) | `earl/soften-4-10` | Ease the 4-10 boss after star gold costs | `scale` of 4-10 and its round limit in `src/shared/Progression/Campaign.luau` | 2026-12-18 |
| Earl (Claude, Campaign thread) | `earl/auto-replay` | Campaign auto replay and auto next stage | campaign chaining in `src/server/BattleService.server.luau`, `src/server/Rejoin.luau`, `src/client/CampaignAuto.client.luau` (new), the Rift Pass auto-next block, idle check and replayStopped handler in `src/client/HubUI.client.luau`, the battle controls in `src/client/HubView/init.luau`, one Repeat button in `src/client/BattleUI.client.luau` | 2026-12-18 |
| Earl (Claude, first-time tips thread) | `earl/first-time-tips` | Pop-ups that explain a mechanic the first time a player meets it | new `src/shared/Progression/Tips.luau`, `src/client/Tips.luau`, `src/client/TipsWatcher.client.luau`, `src/server/TipsService.server.luau`; `tips` save entry in `PlayerData.luau` (TEMPLATE only, Earl OK'd 2026-12-18); a pause hook in the `runBattle` turn loop and a `tipHold` action in `BattleService.server.luau`; one `Panel` attribute line in `redraw()` of `HubUI.client.luau` | 2026-12-18 |
