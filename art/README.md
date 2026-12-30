# Riftfall art

Source art and the scripts that pack it into Lua modules under `src/client`. The packed
modules are generated: change the art here and rebuild, never hand-edit the modules.
Do not replace or delete another person's art without asking (see `CLAUDE.md`).

## What is where

| Folder | Holds | Built into |
|---|---|---|
| `Sheets/`, `IconIndex.csv`, `Interface-icons.png`, `Navigation/` | Icon sheets, mode pictures, menu tiles | `src/client/InterfaceArt` via `Pack.ps1` |
| `UnitPortraits/` | Hero portrait masters, `Focus.json` | `Compose.cjs` writes the Spotlight sheets in `Hub/` and `Summon/` |
| `Summon/` (and `Summon/Gate/`) | Summon reveal art | `src/client/SummonResults` via `Pack.cjs` |
| `Hub/` | Hub screen art | `src/client/HubView` via `Pack.cjs` and `PackMoonfall.cjs` |
| `Battlefields/` | Chapter backgrounds (`Archive/` keeps the old abbey) | `src/client/Battlefields` via `Pack.cjs` |
| `MotionKit/`, `HeroSheets/<Hero>/Motion/` | Full motion sets for Guard, Skater, Mason, Falconer, Brewer, Ice Fisher, Beekeeper and Lancer | `src/client/GuardArt`, `src/client/SkaterMotion`, `src/client/MasonMotion`, `src/client/FalconerMotion`, `src/client/BrewerMotion`, `src/client/IceFisherMotion`, `src/client/BeekeeperMotion` and `src/client/LancerMotion` via `MotionKit/export.js` |
| `HeroSheets/`, `EnemySheets/` | Hero and enemy picture sheets | Uploaded to Roblox; IDs in `src/client/ArtImages.luau` |
| `LoadingScreen/` | Loading screen pictures | Uploaded; IDs in `src/first/Loading/Art.luau`, see its README |
| `Shortlists/`, `pyre-handoff/`, `pyre-concept-*` | Concept and review drafts | Not used by the game |

## Rebuild commands

Node 24 for every `.cjs` script. `Pack.ps1` needs Windows and PowerShell 7.
- `pwsh -File ./art/Pack.ps1`: icon sheets and navigation into `src/client/InterfaceArt`.
- `node art/UnitPortraits/Compose.cjs` (needs `@napi-rs/canvas`): hero card crops.
- `node art/Summon/Pack.cjs`, `node art/Summon/Gate/Pack.cjs` (need `pngjs`).
- `node art/Hub/Pack.cjs`; `cd art/Hub && node PackMoonfall.cjs`.
- `node art/Battlefields/Pack.cjs` (needs `sharp`).

The sections below are the approval notes that used to be in the root README, kept as written
on December 15-16, 2026, with outdated counts removed.

## Icons

- Review the helmet and backpack in `Riftfall_Icon_References/Riftfall_Chibi_Standard.png` (repo root) before editing Riftfall icons. The full style rules are in `AGENTS.md`.
- The 185 entries in art/IconIndex.csv give icon names and coordinates on the source sheets. The PNG column identifies original artwork in the separate Riftfall_Chibi_Icons.zip master collection, which is not in the repo.
- The runtime uses two embedded image sheets. The main sheet holds 17 navigation and resource icons at 128 px, plus the existing ground shadow and turn ring. The second holds 166 icons at 64 px plus the three mode illustrations at 192 px.
- Call `UIKit.icon("Inventory", props)` for an image or pass an Icon key to `UIKit.button`. Use `UIKit.abilityKey` to distinguish the Taunt skill from its status. Icons for planned features stay available until those screens exist.
- To rebuild the embedded images after changing the art inputs, run `pwsh -File ./art/Pack.ps1` on Windows with PowerShell 7 and Node 24. The three large mode images live beside the source sheets in art/Sheets. Keep their order in sync with src/client/InterfaceArt/init.luau.

## Approved summon rewards

Earl approved the Jade Valley summon reward screen on December 15, 2026. The reference is art/Summon/Approved.png. The remaining dated approvals are documented below.

The HubUI summon buttons show the results returned by the existing server handler. SummonResults presents one centered card or ten cards in server order. Narrow screens use two rows of five. The previous inline grid remains available after dismissal and if the new pictures cannot load. A repeat requires confirmation and displays prices and odds from the existing configuration. Share only opens a native Roblox prompt after a deliberate click on a supported client.

Heroes with illustrated cards use their approved card crops (portrait masters are in art/UnitPortraits). Other heroes show their passive emblems, names, rarity and ability or row icons. To add artwork later, update art/Summon/Pulls.png and Rectangles.json, then run `node art/Summon/Pack.cjs` with Node 24 and pngjs available. The packed sheets are in src/client/SummonResults.

## Approved hub screens

On December 15, 2026, Earl approved the remaining component designs in art/Hub. The screen logic and the embedded art sheets are in src/client/HubView. This module also reuses the valley and badges from SummonResults. Rebuild the hub sheets with `node art/Hub/Pack.cjs` after editing the adjacent PNGs and Rectangles.json. The Moonfall wordmark sheet is built by `art/Hub/PackMoonfall.cjs`, which must be run from inside `art/Hub` because it uses relative paths.

- Campaign uses the current stage, team, first-clear eligibility and actual rewards. Select the stage title for the chapter list. Select an enemy to inspect its stats.
- Units opens the party editor. Tap a hero and choose a row, then select Save party. Auto-fill is a draft until saved. The team selectors use the existing mode unlocks. The row bonus window explains current bonuses.
- Index shows the entire roster. Heroes with art show their portraits; the rest use their passive emblems. Select Pyre and choose Base card for the illustrated collectible. Level changes, stars and resets still use the server handlers.
- The broken bridge is a sample event briefing with sample costs and rewards. It opens from Events. No event fight, spending, reward grant or support system is enabled.

## Main hub

Style C is the approved navigation treatment. See art/Navigation/Approved.jpg for the Event layout. The eight transparent 128 px tiles in art/Navigation are applied by art/Pack.ps1 to the existing main sheet. The first seven replace the original navigation tiles and Back occupies cell 18. The original source sheets remain available. UIKit.ribbon draws the translucent panels on both the hub and battlefield. The active menu uses a gold frame and diamond accents. Portrait mode uses a horizontal strip.

The new hub follows Earl's two-column navigation reference. Modes, Social and Units are on the left. Events, Campaign, Summon and Rewards are on the right. Portrait phones stack the panels and use a compact navigation row. The central Modes cards read campaign progress from the player view. Social lists players in the current server. The gear opens the same Auto and Speed controls as the battle screen.

The summon panel reads its costs and odds from Config and uses the existing server request and Jade Valley reveal. The first pull from the hub asks for confirmation, as do repeat pulls. The tutorial retains its original prompt. The standard panels remain available if the embedded images cannot load. No additional artwork uploads are needed.

## Campaign battlefields

Select the chapter or stage title in Campaign and use the arrows to preview Windmill Meadow, Willow Ford, The Withering Valley, Ashfall Pass and The Riftheart. Only stages listed in src/shared/Progression/Campaign.luau can be played. All five chapters have ten stages each. After 5-10 the screen says more chapters are coming soon. Closing a preview restores the selected stage or active battle.

The five numbered PNGs in art/Battlefields are packed by running `node art/Battlefields/Pack.cjs` with Node 24 and sharp. The shared 1024 × 576 texture loads one chapter at a time. The number before the dash in a stage name selects its scene. The tutorial uses Chapter 1, while Tower and Boss Challenge use their original background. The previous abbey painting is preserved in art/Battlefields/Archive.
