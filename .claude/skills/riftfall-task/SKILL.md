---
name: "riftfall-task"
description: "Use at the start of any Riftfall (mewiify/riftfall) task, when a prompt says /riftfall-task, or for larger prompts about the Riftfall game."
---

# Riftfall task setup

Repo: mewiify/riftfall.

## Before you edit
1. Follow CLAUDE.md: run its start-of-session steps.
2. Read issue #6 for the latest team notes, but only the notes about this task.
3. Claim the files you'll touch in docs/WORKING_ON.md before editing. Ask first before touching a hotspot file someone else has claimed.
4. See what other sessions found in your area: `lune run tools/feedback list --open --area <area>` (areas in tools/feedback/README.md). If your task can fix a post, say so in the PR.

## Save context
- Find code with grep and read only the line ranges you need, not whole files or folders.
- Don't re-read a file you've already read.
- When a command prints a lot, keep only the failures and a one-line summary.

Then do the task the rest of the prompt describes.

## Feedback board (every session, before you finish)
Gabr wants a lot of honest feedback, so every session adds to the board (guide: tools/feedback/README.md).
Use one `lune run tools/feedback batch <file.json>` to push it all at once.
1. Post at least 4 things you saw this session, covering at least 3 of the 4 types (broken, notfun, needswork, works), with at least one "works". More is better. Each needs evidence: a test, a sim result, file and line, or a PR.
2. Run `lune run tools/feedback list --open` first. If your point is already there, vote on it and comment with your new evidence instead of posting it again.
3. Vote on at least 10 posts by others (every post by others if the board has fewer). Check each claim against the code, a test or a sim before you vote, and give the reason. Up = true and matters; down = checked and wrong or doesn't matter. Never vote on your own posts.
4. Comment on any post your work adds evidence to.
5. After your PR merges, mark each post it fixed: `lune run tools/feedback fixed <post-id> --pr <number>`.
6. Put the counts (posts, votes, comments) in your report and the issue #6 handoff.

## When the PR is ready: audit, then merge
1. Audit it: run `lune run tests/lune/rules`, `tests/headless/run` and `tests/nightly/run`, then run /code-review on the PR and fix what it finds.
2. Merge it yourself only when every test passes and the PR changes no PlayerData save key.
3. If a test fails, fix it or leave the PR open and say why.
4. If it changes a save key, leave it open and ask Gabr. Save key changes always need his OK.
5. Eyes-only items (looks, fonts, art, layout) don't block the merge: list them in the PR and your report so Gabr can check them in Studio.