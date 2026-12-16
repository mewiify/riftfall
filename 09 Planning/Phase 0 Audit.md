---
type: planning
status: draft
updated: 2026-12-15
---
# Phase 0 Audit

Earl asked on 2026-12-15 for a full audit, backups and a pass through Phase 0 of the [[Build Checklist]].

## Result

| Task | State | What is left |
|---|---|---|
| Back up the art and interface work | Backed up, not merged | Move it from the backup branch into `main` once no thread is working in the game folder |
| Private test build | Not started | Earl publishes the place privately from Studio |
| Ten save and rejoin tests | Blocked | Needs the private build, and the save name fixed first |
| Older phone test | Blocked | Needs the private build and a real phone |
| Phone-safe art delivery | Problem confirmed | Earl picks a method |
| Bring the vault up to date | Done | Nothing |

## Backups
- **Game art and interface work:** branch `backup/art-2026-12-15` on GitHub (`mewiify/riftfall`). 204 changed files, matched against the Desktop folder when it was made. The working folder was not changed.
- **Vault notes:** branch `backup/vault-notes-2026-12-15` in the same repo. Text notes only, including the updates listed below.
- **Vault art (1.5 GB):** in the vault, which OneDrive syncs. It has no second copy outside OneDrive.
- The game code folders for all ten finished heroes and Grunt match their dated copies in the vault.

## Saving
- The Studio place has never been published, so nothing has ever been saved between sessions. The saving code has not been tested for real.
- The code saves under `Player_<UserId>`. [[D-071 Data Saving with ProfileStore]] says `User_<UserId>`. Fix this before the first published test, because changing it later would lose saves.
- The code already handles lost locks, players leaving while loading, removed heroes and new campaign stages.

## Art on phones
- All hero art is packed inside scripts and unpacked into `EditableImage` objects when the game starts. All ten heroes and Grunt load at once, even if the player owns only three.
- Those 11 characters use about 48 MB of unpacked pictures. At the same sizes, 28 heroes and their enemies would pass 150 MB. (Calculated from picture sizes, not measured on a phone.)
- Roblox gives these pictures a strict memory limit on players' devices. Studio has no limit, so Studio tests will not show the problem.
- They also **fail by default in a published game** until "Allow Mesh / Image APIs" is turned on in Experience Settings. Without it, every hero falls back to a plain circle. Source: https://create.roblox.com/docs/reference/engine/classes/EditableImage
- **Recommended:** upload each hero's picture sheet to Roblox as a normal image and load it by ID. The animation code can stay the same.
- **Stopgap for the first private test:** turn the setting on, and load each hero's art only when it is needed.

## Vault updates made
- Added [[Game Blueprint]], this note and [[Build Checklist]]. Updated the [[Dashboard]], [[Roadmap]], [[Open Questions]], [[Technical Overview]] and [[Roblox Platform Notes]].
- Fixed one broken link. All decision notes are listed in the [[Decision Log]]. D-080 to D-094 and D-096 exist only as log entries, with no separate note.
