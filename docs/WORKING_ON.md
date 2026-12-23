# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude, Guard and Skater motion) | `earl/guard-skater-motion` | Full motion sets for Guard and the Slingshot Skater, and the battle calls that play them. Separate from the unfinished `earl/guard-motion` | new `src/client/MotionPlayer.luau`, `src/client/GuardArt/`, new `src/client/SkaterMotion/`, the Skater lines in `src/client/ShortlistArt/init.luau`, `src/client/BattleUI.client.luau` (entrance, hit, defeat and victory only, none of #309's lines), `art/HeroSheets/Guard/Motion/`, `art/HeroSheets/Skater/Motion/` | 2026-12-22 |
| Earl (Claude, Mason motion) | `earl/mason-motion` (on top of #313) | Full motion set for Mason, and the battle calls that play it | new `src/client/MasonMotion/`, the Mason lines in `src/client/ShortlistArt/init.luau` and `src/client/BattleUI.client.luau`, `art/HeroSheets/Mason/Motion/` | 2026-12-22 |
