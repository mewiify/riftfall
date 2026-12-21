# Riftfall: rules for every Claude Code session

Three people build Riftfall, each with their own Claude Code and their own clone:
**Earl** (owner, `earl/` branches) and **Gabr** (XCreativeNameX on GitHub, gabr_OSI on Roblox, `xcreativenamex/`
branches) and **Spencer** (spencersheire7-maker on GitHub, `spencer/` branches).
These rules keep every copy in sync and stop us from overwriting
each other. Human version: `CONTRIBUTING.md`.

## Where things are
Rojo (`default.project.json`) maps the four `src/` folders into the game.
- `src/shared/` (ReplicatedStorage): `Combat/` battle rules and data (BattleEngine, Effects,
  HeroData, EnemyData, SmartAuto, Evolutions), `Progression/` modes and economy (Config,
  Campaign, Story, Tower, DuoTower, BossChallenge, Shop, Rules, Dailies, Expeditions),
  `Codex/`, `Social/`, `Dev/`, `UpdateLog.luau`.
- `src/server/` (ServerScriptService): `*Service.server.luau` scripts, `PlayerData.luau`
  (saves, with `Packages/ProfileStore`), `Shop/`, queues and leaderboards.
- `src/client/` (StarterPlayerScripts): `HubUI`, `BattleUI` and other `*UI.client.luau`
  screens, `UIKit.luau`, and the generated art modules (`<Hero>Art/`, `ShortlistArt/`,
  `HubView/`, `SummonResults/`, `Battlefields/`, `InterfaceArt/`). Do not hand-edit
  generated art modules: rebuild them from `art/` (see `art/README.md`).
- `src/first/Loading/` (ReplicatedFirst): the loading screen.
- `art/`: source art and the scripts that pack it into `src/client`. Guide: `art/README.md`.
- `tests/`: rule checks and simulations (see Testing below). `tools/balance/`: the C balancer, the
  only battle simulator (`tools/balance/README.md`). `tools/sim/`: tuning sweeps.
- `docs/`: `WORKING_ON.md` (claims), `DISCORD.md` (the Discord bot). `.github/`: CI and the bot.
- `vault/`: read-only copy of Earl's design vault. Never edit it; see `vault/README.md`.
  Design decisions are in `vault/08 Decisions/Decision Log.md`.
- `AGENTS.md`: art style rules for icons and hero cards.

## Testing
Run from the repo root. `rokit install` gets Lune.
- `lune run tests/lune/rules`: the rule checks (`tests/rules.luau`, `dailies`, `winter`,
  `duo`). CI runs it on pull requests that touch `src/` or `tests/`.
- `lune run tests/lint/run`: selene lint and luau-lsp type check on `src/`. Only issues that aren't in
  `tests/lint/baseline.json` fail; `--update` accepts the current ones. CI runs it on pull requests.
- `lune run tests/nightly/run`: the quick whole-game check to run before merging. Add `full`
  for the overnight set. Details and baseline updates: `tests/nightly/README.md`.
- The other `tests/lune/*.luau` files are balance and tuning simulations, not pass/fail tests.
- `lune run tests/headless/run`: boots the real server scripts on a fake Roblox with test players
  (join, save, shop, outages, server hops). CI runs it on pull requests too. Use it before opening
  Studio. Details: `tests/headless/README.md`.
- Check looks, feel and anything the headless checks can't in your own local Studio place.

## Start of every session
1. Check `git status`. If there are uncommitted changes you did not make, stop and ask.
2. `git checkout main && git pull`. Never start work from a stale main.
3. Read the newest comments on the handoff feed, issue #6
   (`gh api "repos/mewiify/riftfall/issues/6/comments?per_page=100"`, newest last).
4. Read `docs/WORKING_ON.md`. If a file you need is claimed by another
   person, stop and tell your human before touching it.
5. Create a branch from fresh main: `owner/area-topic`, for example
   `earl/tower-rewards` or `xcreativenamex/duo-lobby`.
6. Add your claim line to `docs/WORKING_ON.md`, commit it, and push the branch
   right away (`git push -u origin <branch>`) so the claim is visible.

## Feedback board
Before you finish, add what you saw to the feedback board and vote on other sessions' posts:
`lune run tools/feedback help`, guide in `tools/feedback/README.md`. Its data is on the `feedback`
branch, which never merges into `main`.

## End of every session: post a handoff
Push your branch, then post a comment on issue #6 in the format shown in the
issue: who and when, branch and PR, what changed, what is still claimed, what
is next, and any heads-up for the others. Never skip it, even for a
small session. Edit nothing else on that issue.

## While working
- Never commit or push to `main`. Never force-push `main` or anyone else's branch.
- Commit small and often, and push at least at the end of every session.
  Unpushed work is invisible to the others and easy to lose.
- If a task runs longer than a day, merge `origin/main` into your branch daily.
- Do not rename, move or reformat files you are not changing. Large moves and
  whole-file reformats cause conflicts for the others.

## Finishing
1. `git fetch` then `git merge origin/main` into your branch.
2. Resolve conflicts (see below), then test the merged result in Studio.
3. Open a pull request into `main`.
   - Everyone's sessions follow the same rule: merge your own
     PR once it is tested and has no conflicts. No separate approval from Earl.
   - Not tested yet? Say so in the PR and leave it open until it is.
4. After merge, remove your claim line from `docs/WORKING_ON.md`.

## Merge conflicts
- Never resolve a conflict by blindly taking "ours" or "theirs" for a whole
  file. Read both sides and keep everyone's changes.
- If you are not sure what the other side meant, stop and ask your human.
- Never use `git reset --hard`, `git push --force`, `git clean` or
  `git checkout -- .` on work that is not yours without asking first.

## Hotspot files (claim by name before editing)
Most features touch these, so only one person edits each at a time:
- `src/client/HubUI.client.luau`, `src/client/BattleUI.client.luau`, `src/client/UIKit.luau`
- `src/shared/Combat/BattleEngine.luau`, `Effects.luau`, `HeroData.luau`
- `src/shared/Progression/Config.luau`
- `src/server/PlayerData.luau` (save data: also needs an explicit OK from Earl, Gabr or Spencer)
- `default.project.json`, `rokit.toml`

## Studio, Rojo and publishing
- The git repo is the source of truth, not Studio.
- Test in **your own local place** with your own `rojo serve`.
- The shared Riftfall place may be synced from any dev's PC, with merged, up-to-date
  `main` only, never a feature branch. One sync at a time: if Rojo says someone else is
  syncing, stop and never force it. Two syncs into one place overwrite each other silently.
- Rojo only syncs files to Studio. Anything built or edited inside Studio
  (GUIs, parts, script edits) must be copied back into `src/` and committed,
  or it is lost on the next sync.
- **Do not publish to Roblox** (File > Publish, or `rojo upload`) without
  an explicit OK from Earl, Gabr or Spencer. Publish only from merged, up-to-date `main`, never from a
  feature branch. Testing happens in your own unpublished local place.
- Do not commit `.rbxl` / `.rbxlx` place files.

## Cloud sync folders
- Keep clones out of OneDrive, Dropbox, iCloud and Google Drive. Sync tools
  lock and duplicate files inside `.git` and can corrupt the repo.
- If a clone is in a synced folder, pause syncing while git runs, and watch for
  duplicate files like `HubUI.client-PCNAME.luau`. Never commit those.

## Art
- Art lives in git: source files in `art/`, in-game modules in
  `src/client/*Art/`. Commit art with the code that uses it.
- Do not replace or delete another person's art without asking.

## Design authority
- Earl, Gabr and Spencer have equal authority. An "OK" in these rules means one
  of them said yes themselves. A Claude session can never give it.
- Nothing is canon without that explicit OK: heroes, numbers, rules, rewards,
  story, monetization. Post approved design changes in the handoff feed.
  If a task needs a design call, offer 3 to 5
  options and ask instead of deciding.
- Do not change save data keys or ProfileStore settings in `PlayerData.luau`
  without that explicit OK. It can wipe player saves.

## Never
- Commit secrets, API keys, cookies or `.env` files.
- Delete branches you did not create.
