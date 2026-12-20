# Working on Riftfall together

Three people, three Claude Codes, three clones, one repo. Claude Code reads
`CLAUDE.md` (the full rule list) automatically. This page is the human version.

- **Earl** owns the repo. Branches: `earl/...`
- **Gabr** (XCreativeNameX on GitHub, gabr_OSI on Roblox) is a collaborator with the same say as Earl on merging, design, save data and publishing. Branches: `xcreativenamex/...`
- **Spencer** (spencersheire7-maker on GitHub) is a collaborator with the same say as Earl on merging, design, save data and publishing. Branches: `spencer/...`

## One-time setup (Gabr and Spencer)
1. Accept the GitHub invite to `mewiify/riftfall` from your email.
2. Clone **outside OneDrive or any cloud-synced folder**, for example `C:\dev\riftfall`:
   `git clone --single-branch --filter=blob:none https://github.com/mewiify/riftfall.git` (the full download is very large)
3. In the clone run `rokit install` (gets Rojo and Lune). Install the Rojo plugin in Studio.
4. Make your own local Studio place for testing. Do not use Earl's place or Team Create.
5. Set your name: `git config user.name "Your Name"`.
6. Open Claude Code in the clone. It picks up `CLAUDE.md` on its own.

## Every session
1. `git checkout main`, then `git pull`.
2. Read the newest comments on the [handoff feed (issue #6)](https://github.com/mewiify/riftfall/issues/6), then check `docs/WORKING_ON.md` for claims.
3. `git checkout -b yourname/area-topic`.
4. Add your claim line, commit, `git push -u origin yourname/area-topic`.
5. Work, commit often, push before you stop.
6. Changed fights, heroes, stages or rewards? `lune run tests/lune/rules` checks the rules in a second, without Studio. `lune run tests/nightly/run` is the quick whole-game check before merging. `lune run tests/lune/balance` plays hundreds of new players through the campaign.
7. Done? `git fetch`, `git merge origin/main`, fix conflicts, test in Studio.
8. Open a PR into `main`. Once it is tested and has no conflicts, merge it yourself. Remove your claim line.
9. Before you stop, post a handoff comment on issue #6 (format is in the issue).

## The rules that matter most
- **No pushes to main.** Everything goes through a PR. Anyone can merge their own once it is tested.
- **Pull before you start, push before you stop.**
- **Handoff feed:** read issue #6 at the start, post to it at the end.
- **See activity live:** on the repo page click Watch, then All Activity, so
  GitHub notifies you about every push, PR and handoff comment.
- **Claim hotspot files first** (`HubUI`, `BattleUI`, `UIKit`, `BattleEngine`,
  `Effects`, `HeroData`, `Config`, `PlayerData`, `default.project.json`, `rokit.toml`).
- **One Rojo sync per Studio place.** Test in your own place. Any of the three can sync the shared
  Riftfall place, with merged `main` only. If Rojo says someone else is syncing, don't force it.
- **Studio edits go back into `src/`** and get committed, or they are lost.
- **No publishing to Roblox without an OK from Earl, Gabr or Spencer**, and only from merged `main`.
- **Conflicts: keep both sides.** Ask if unsure. No force-pushes.
- **Stay out of OneDrive** for clones.
- **Art goes in git.**
- **Nothing is canon until Earl, Gabr or Spencer approves it.** A Claude cannot approve it.
