# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, Campaign thread) | `earl/campaign-strays` | Morrow's new 1-1 lines about the hired swords | `src/shared/Progression/Story.luau` (the 1-1 opening scene only) | 2026-12-18 |
| Earl (Claude, battle layout thread) | `earl/star-gold` | Star-ups also cost gold | `src/shared/Progression/Config.luau` (StarGoldPerStar only), `src/shared/Progression/Rules.luau` (star cost), `src/server/HubService.server.luau` (starUp), `src/client/TeamBuilder/init.luau` + `src/client/HubView/init.luau` (star-up button), `tests/lune/Sim.luau`, `tests/rules.luau`, `tests/nightly/baseline.json` | 2026-12-18 |
| Earl (Claude, battle layout thread) | `earl/spare-cores` (on top of `earl/star-gold`) | Spare max-star copies turn into Rift Cores | `src/shared/Progression/Config.luau` (CoreSpareCopy only), `src/shared/Progression/Rules.luau` (grantHero, copyProblem), grant calls in `src/server/HubService.server.luau`, `BattleService.server.luau`, `DevService.server.luau`, `src/client/SummonResults/` (spare badge), `src/client/TeamBuilder/init.luau` (Buy copy), `tests/rules.luau`, `tests/lune/Sim.luau` | 2026-12-18 |
