# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, results thread) | `earl/results-retry` | Results screen: Retry, Next stage, Repeat, combos, why you lost | `src/client/Results.luau`, new `src/shared/Combat/FightTally.luau`, new `src/shared/Progression/LossReason.luau`, the fight-end handler and one tally line in `HubUI.client.luau`, one test block in `tests/rules.luau` | 2026-12-19 |
| Earl (Claude, launch plan thread) | `earl/battle-log` | Battle log window | new `src/client/BattleLog.luau`, new `src/shared/Combat/StatLines.luau`, new `tests/stat_lines.luau`, a Details button in `src/client/Results.luau`, one name in `tests/lune/rules.luau` | 2026-12-19 |
