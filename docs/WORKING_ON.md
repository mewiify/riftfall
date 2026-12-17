# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, battle layout thread) | `earl/team-builder` | Team builder: practice fight and unit card on the Units page | `src/client/TeamBuilder/` (new). `src/client/HubView/init.luau`: only `party()`, the row buttons in `hero()` and the Units page bar (PR open, waiting for a Studio test) | 2026-12-17 |
| Earl | `earl/codex-pages` | Codex (Combos, Enemies, Laws, Archive) + hero backstories | `src/client/CodexUI.client.luau`, `src/client/Backstory.luau`, `src/shared/Codex/` (all new), `src/server/Codex.luau` (new); small hooks: `PlayerData.luau` (new `combos` save entry, OK'd by Earl), one line in `BattleService` `send()`, `StoryScene.replay`, Story button in `HubView/init.luau` | 2026-12-17 |
