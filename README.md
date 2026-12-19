# Riftfall

A Roblox hero-collecting autobattler built by Earl, Gabr and Spencer. Code is Luau, synced
into Studio with Rojo. Git is the source of truth, not Studio.

## Start here

- **Working rules** (branches, claims, handoffs, publishing): `CONTRIBUTING.md` for people,
  `CLAUDE.md` for Claude Code. `CLAUDE.md` also has the folder map and the test commands.
- **Who is editing what:** `docs/WORKING_ON.md`, and the handoff feed in issue #6.
- **Design decisions:** `vault/` (read-only copy of Earl's design vault). Start at
  `vault/00 Home/Dashboard.md` and `vault/08 Decisions/Decision Log.md`.
- **Art and how to rebuild it:** `art/README.md`. Art style rules: `AGENTS.md`.
- **Balancer:** `tools/balance/README.md`. **Nightly tests:** `tests/nightly/README.md`.
- **Discord bot:** `docs/DISCORD.md`.

## Running it

1. Install Rokit, then run `rokit install` in this folder to get Rojo and Lune.
2. Install the Rojo plugin in Roblox Studio.
3. Run `rojo serve` here, open your own local place in Studio, and click Connect in the Rojo plugin.
4. Press Play.

Do not connect Rojo from the older copy in Documents/ChatGPT. It was merged into this repo on
December 16, 2026, and syncing from it would undo newer work.

## Testing without Studio

- `lune run tests/lune/rules`: rule checks, about a second. CI runs it on pull requests.
- `lune run tests/nightly/run`: the quick whole-game check before merging.
