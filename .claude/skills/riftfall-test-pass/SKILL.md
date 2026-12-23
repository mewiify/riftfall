---
name: "riftfall-test-pass"
description: "Use when Gabr asks what needs testing in Riftfall since a date or PR, asks for a test pass or batch test, or asks to check roadmap items against the repo and tick them."
---

# Riftfall test pass

Repo: mewiify/riftfall. Run the riftfall-task setup first (CLAUDE.md, issue #6, WORKING_ON.md). This pass doesn't change game code. Its writes are step 6 (audit and merge open PRs) and step 7 (the feedback board).

## 1. Find what changed
- Ask Gabr for the start point if he didn't give one (a date, a PR number, or "since the last pass"). The last pass is the newest `studio-test-*.md` results file.
- List every PR merged into main since then (git log --merges, or gh pr list --state merged). gh GraphQL may be blocked: fall back to git log and the PR merge commits.
- Check each PR one by one against the code on main. Never tick from a PR title or description alone.

## 2. Sort each PR into a group
- **A Saves:** anything touching PlayerData, save keys, migrations. Note any save key change; those need Gabr's OK.
- **B Server features:** HubService, remotes (HubRequest, BattleAction, DevRequest, SettingsRequest), rewards, quests, shops.
- **C Several players:** guilds, trading, anything that needs two clients.
- **D Screens:** HubUI and other client UI.
- **Eyes only:** looks, fonts, art, animation, layout. Only a human can judge these.
- Skip PRs that only change docs, tests or tooling, and say so.

## 3. Test automatically
- Run `lune run tests/lune/rules`, `tests/headless/run` and `tests/nightly/run` (Lune 0.11.2).
- For A to C, write headless fake-server checks: join players, call the remotes, leave and rejoin on a new server, advance the clock, buy passes, tap screens.
- For D, use the Roblox Studio MCP if it is connected: open the place, press Play, check each screen. Landscape only; never test portrait.
- Batch every eyes-only item at the end as a short checklist for Gabr.

## 4. Write results
- Save `studio-test-YYYY-MM-DD.md` with one section per group: each PR, what was checked, pass / fail / needs eyes, and the exact failure.
- Report to Gabr: the count that passed, every failure first, then the eyes-only checklist.

## 5. Tick the roadmap
- On the plan page (https://claude.ai/artifact/9pFUjvPuEtuQvr7Ys3e1Hm), tick each Testing checklist card whose group fully passed, with the date. Gabr's manual test results count too.
- Never untick anything Gabr ticked.

## 6. Audit and merge open PRs
- List the open PRs from Gabr, Earl and Claude sessions.
- For each one: run the Lune rules, headless and nightly tests on its branch, then /code-review.
- Merge it only when every test passes and it changes no PlayerData save key.
- Leave a PR open if a test fails or it changes a save key, and say why. Save key changes always need Gabr's OK.
- Eyes-only items don't block a merge: add them to the eyes-only checklist.
- Report what you merged, what you left open and why.

## 7. Feedback board
Every pass adds a lot to the board (guide: tools/feedback/README.md). Use `--session test-pass-YYYY-MM-DD` and push with one `lune run tools/feedback batch <file.json>`.
- Run `lune run tools/feedback list --open` first.
- Post every failure as `broken`, and anything that felt slow, confusing or grindy as `notfun` or `needswork`. Post what passed and plays well as `works`. At least 8 posts, each with the test or check as evidence. If a point is already posted, vote and comment instead of posting it again.
- Vote on at least 15 posts by others (every post by others if the board has fewer). Start with posts in the areas you tested; use your test results as the reason. Up = your checks agree; down = your checks show it's wrong or already fine. Never vote on your own posts.
- Comment your test results on every post your tests touched.
- For each PR merged in step 6 that fixes a post, mark it: `lune run tools/feedback fixed <post-id> --pr <number>`.
- Report the counts (posts, votes, comments, fixed) with the results.

## House rules
- Ask Gabr before guessing at anything unclear.
- Never fix bugs during the pass; list them so he can decide.