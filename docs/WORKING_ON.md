# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, launch plan thread) | `earl/afk-screen` | Welcome-back offline rewards window | new `src/client/WelcomeBackUI.client.luau`, new `src/shared/Progression/WelcomeBack.luau`, new `tests/welcome_back.luau`, one name in `tests/lune/rules.luau` | 2026-12-19 |
| Earl (Claude, UI revert thread) | `earl/hub-fallback-recover` | Hub: one page error no longer sticks the old plain panels | `redraw()` styled-hub block and the `fallback` dispatch in `src/client/HubUI.client.luau`, `draw`/`render` in `src/client/HubView/init.luau` | 2026-12-19 |
