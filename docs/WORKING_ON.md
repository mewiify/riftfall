# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, settings/audio thread) | `earl/settings-access` | Settings and accessibility: text size, reduced motion, reduced effects, controls page | `src/client/Settings.luau`, `SettingsUI.client.luau`, `src/server/SettingsService.server.luau`, `UIKit.luau` (text size), `BattleUI.client.luau` (motion/effects/shortcuts only), reduced-motion reads in `HubView/init.luau` and `SummonResults/RiftArrival.luau`, `Starfall.luau`, `TeamBuilder/init.luau`, `HubScene.luau`; text size in `Keywords.luau` and `DialogueUI.luau` | 2026-12-19 |
| Earl (Claude, results thread) | `earl/results-retry` | Results screen: Retry, Next stage, Repeat, combos, why you lost | `src/client/Results.luau`, new `src/shared/Combat/FightTally.luau`, new `src/shared/Progression/LossReason.luau`, the fight-end handler and one tally line in `HubUI.client.luau`, one test block in `tests/rules.luau` | 2026-12-19 |
