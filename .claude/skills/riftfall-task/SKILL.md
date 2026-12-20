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

## Save context
- Find code with grep and read only the line ranges you need, not whole files or folders.
- Don't re-read a file you've already read.
- When a command prints a lot, keep only the failures and a one-line summary.

Then do the task the rest of the prompt describes.

## When the PR is ready: audit, then merge
1. Audit it: run `lune run tests/lune/rules`, `tests/headless/run` and `tests/nightly/run`, then run /code-review on the PR and fix what it finds.
2. Merge it yourself only when every test passes and the PR changes no PlayerData save key.
3. If a test fails, fix it or leave the PR open and say why.
4. If it changes a save key, leave it open and ask Gabr. Save key changes always need his OK.
5. Eyes-only items (looks, fonts, art, layout) don't block the merge: list them in the PR and your report so Gabr can check them in Studio.