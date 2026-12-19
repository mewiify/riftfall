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
| Gabr (Claude, auto fill thread) | `xcreativenamex/autofill-tested-teams` | Auto fill picks the best tested team | `autoFill`/`powerFill` in `src/shared/Progression/Rules.luau`, `src/shared/Progression/TestedTeams.luau` (new), `tests/autofill.luau` (new), `tests/lune/tested_teams.luau` (new), `tests/lune/autofill_check.luau` (new), one line each in `tests/rules.luau` and `tests/lune/rules.luau`, a new section at the end of `tools/balance/README.md` | 2026-12-18 |
