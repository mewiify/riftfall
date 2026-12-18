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
| Back up the art and interface work | Done | Nothing |
| Private test build | Not started | Earl publishes it privately under a new Roblox group (D-119) |
| Ten save and rejoin tests | Blocked | Needs the private build, and the save name fixed first |
| Older phone test | Blocked | Needs the private build and a real phone |
| Phone-safe art delivery | Hero art uploaded (D-129), being tested | Finish the Studio test and merge it. Turn the D-117 setting on for the pictures that still use the old method |
| Bring the vault up to date | Done | Nothing |

## Backups
- **Game art and interface work:** branch `backup/art-2026-12-15` on GitHub (`mewiify/riftfall`). 204 changed files, matched against the Desktop folder when it was made. The working folder was not changed.
- **Vault notes:** branch `backup/vault-notes-2026-12-15` in the same repo. Text notes only, including the updates listed below.
- **Newer interface (the first audit missed this):** branch `backup/chatgpt-interface-2026-12-15`, made from `Documents/ChatGPT/riftfall`. 546 files, including the Studio place file `Riftfall_Chibi.rbxl` saved at 10:32 PM on 2026-12-15. Only the `.godot` cache was left out. Changes made in Studio after that save are not in it.
- **Merging it (D-120):** Earl chose on 2026-12-15 to keep the Desktop "Riftfall Game" folder as the main code and merge this interface in. Campaign is doing it. Keep the Desktop `BattleEngine.luau` and `HeroData.luau`, because the ChatGPT copies are from before D-115 and D-116. Nobody connects Rojo to Studio until Campaign says it is done.
- **Full snapshot (2026-12-15, about 11:03 PM):** Earl asked for the whole game to be saved. Four branches in `mewiify/riftfall`, each matched against the PC:
  - `snapshot/2026-12-15-game`: main game folder, including unfinished work (500 files).
  - `snapshot/2026-12-15-interface`: newer interface folder and Studio place file (976 files). Only two Godot cache folders were left out.
  - `snapshot/2026-12-15-vault`: the whole vault with all art (2,849 files).
  - `snapshot/2026-12-15-art-work-files`: art work files that are not in the vault (1,247 files), saved earlier that evening.
  - Do not merge these into main. They are copies to restore from.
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
- **✅ Approved by Earl, 2026-12-15 (D-117):** turn the setting on. It can only be done after the first private publish, so it is not on yet.
- **Proposed with it, not confirmed:** load each hero only when needed. The switch to uploaded images was approved on 2026-12-17 ([[D-129 Uploaded Hero Art]]).

## Vault updates made
- Added [[Game Blueprint]], this note and [[Build Checklist]]. Updated the [[Dashboard]], [[Roadmap]], [[Open Questions]], [[Technical Overview]] and [[Roblox Platform Notes]].
- Fixed one broken link. All decision notes are listed in the [[Decision Log]]. D-080 to D-094 and D-096 exist only as log entries, with no separate note.

## Publishing plan (✅ group approved by Earl, 2026-12-15, D-119)
- **Group owner (Earl, 2026-12-18):** Earl owns the Roblox group Cryptic Art Studios, and that account has ID verification and 2-step verification. Roblox needs both before the game can be shown to under-16 players. Still needed for that: the content rating, a refundable fee (or Roblox Plus) and the review with 100 engaged 16+ players (`teen-trial` task).
Wait until the save name fix and chapters 3 to 5 are in the game folder. Then Earl:
1. Creates a Roblox group (100 Robux) and stays its owner.
2. Adds a playtester role that can only play the group's unreleased games. Edit and publish access goes only to trusted helpers.
3. Publishes the game from Studio with the group as its owner, and does not release it to the public.
4. Turns on "Allow Mesh / Image APIs" under Experience Settings > Security (D-117), then publishes again.
5. Joins from the Roblox app and checks that hero art shows.
6. Invites friends to the group and gives them the playtester role.

Upload hero art to the group, not to a personal account. A game can move from a person to a group, but not back. Sources: https://create.roblox.com/docs/projects/groups and https://create.roblox.com/docs/projects/game-ownership-transfer
