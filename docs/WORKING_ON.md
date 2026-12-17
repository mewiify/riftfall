# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| XCreativeNameX | `xcreativenamex/audit-fixes` | Bug fixes from the code audit | `src/server/*.luau` (not Packages), `src/client/HubUI.client.luau`, `BattleUI.client.luau`, `PyreShowcase.luau`, `HeroArt.luau` (new), `src/shared/Combat/Effects.luau`, `BattleEngine.luau`, `src/shared/Progression/Rules.luau`, `tests/` (new), `.github/workflows/discord-updates.yml` | 2026-12-17 |
| Earl (Claude, Echo Duels thread) | `earl/echo-duels` | Live PvP (Echo Duels), off by default | `src/shared/Combat/BattleEngine.luau` (small PvP-only option), `src/server/BattleService.server.luau` (small hooks), `src/client/BattleUI.client.luau` + `HubUI.client.luau` (a few lines each), new `src/shared/Progression/EchoDuels.luau`, `src/server/EchoDuel.luau`, `src/server/EchoQueue.luau`, `src/client/EchoDuelsUI.client.luau` | 2026-12-17 |
