# Working on Riftfall together

Two people, two Claude Codes, two clones, one repo. Claude Code reads
`CLAUDE.md` (the full rule list) automatically. This page is the human version.

- **Earl** owns the repo, approves PRs and decides what is canon. Branches: `earl/...`
- **XCreativeNameX** is a collaborator. Branches: `xcreativenamex/...`

## One-time setup (XCreativeNameX)
1. Accept the GitHub invite to `mewiify/riftfall` from your email.
2. Clone **outside OneDrive or any cloud-synced folder**, for example `C:\dev\riftfall`:
   `git clone https://github.com/mewiify/riftfall.git`
3. In the clone run `rokit install` (gets Rojo). Install the Rojo plugin in Studio.
4. Make your own local Studio place for testing. Do not use Earl's place or Team Create.
5. Set your name: `git config user.name "Your Name"`.
6. Open Claude Code in the clone. It picks up `CLAUDE.md` on its own.

## Every session
1. `git checkout main`, then `git pull`.
2. Read the newest comments on the [handoff feed (issue #6)](https://github.com/mewiify/riftfall/issues/6), then check `docs/WORKING_ON.md` for claims.
3. `git checkout -b yourname/area-topic`.
4. Add your claim line, commit, `git push -u origin yourname/area-topic`.
5. Work, commit often, push before you stop.
6. Done? `git fetch`, `git merge origin/main`, fix conflicts, test in Studio.
7. Open a PR into `main`. Earl merges XCreativeNameX's PRs; Earl's own Claude merges its tested PRs. Remove your claim line.
8. Before you stop, post a handoff comment on issue #6 (format is in the issue).

## The rules that matter most
- **No pushes to main.** Everything goes through a PR. XCreativeNameX's PRs need Earl's approval.
- **Pull before you start, push before you stop.**
- **Handoff feed:** read issue #6 at the start, post to it at the end.
- **See activity live:** on the repo page click Watch, then All Activity, so
  GitHub notifies you about every push, PR and handoff comment.
- **Claim hotspot files first** (`HubUI`, `BattleUI`, `UIKit`, `BattleEngine`,
  `Effects`, `HeroData`, `Config`, `PlayerData`, `default.project.json`).
- **One Rojo sync per Studio place.** Each person has their own place. No Team Create.
- **Studio edits go back into `src/`** and get committed, or they are lost.
- **No publishing to Roblox without Earl's OK**, and only from merged `main`.
- **Conflicts: keep both sides.** Ask if unsure. No force-pushes.
- **Stay out of OneDrive** for clones.
- **Art goes in git.**
- **Nothing is canon without Earl.**
