# Working on

Add a line **before** you start a task, on your branch, and push it right away.
Remove it when the PR merges. If you see a claim on what you need, talk to
that person first.

| Who | Branch | Area | Files or folders claimed | Since |
|---|---|---|---|---|
| Earl (Claude) | `earl/phone-text-buttons` | Phone text and tap sizes, same look | `UIKit.luau`, and the phone sizes in `HubUI`, `HubView/init.luau`, `BattleUI` (hero bar, ability icons), `TeamBuilder/init.luau` and `PracticeFight.luau`, `SocialUI`, `RewardsUI`, `CodexUI`; `tests/headless/lib` (screen layout) | 2026-12-23 |
| Earl (Claude, Guard and Skater motion) | `earl/guard-skater-motion` | Full motion sets for Guard and the Slingshot Skater, and the battle calls that play them. Separate from the unfinished `earl/guard-motion` | new `src/client/MotionPlayer.luau`, `src/client/GuardArt/`, new `src/client/SkaterMotion/`, the Skater lines in `src/client/ShortlistArt/init.luau`, `src/client/BattleUI.client.luau` (entrance, hit, defeat and victory only, none of #309's lines), `art/HeroSheets/Guard/Motion/`, `art/HeroSheets/Skater/Motion/` | 2026-12-22 |
