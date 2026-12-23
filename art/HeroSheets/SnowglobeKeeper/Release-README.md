# Snowglobe Keeper

This package uses the exact local illustration supplied as SnowglobeKeeper.webp. Its contents are PNG, so Master.png and the portrait source use the PNG extension with unchanged bytes. All visible source pixels matched the 1440 × 1440 resting assembly. The in-game renderer uses a scaled 768 px atlas. The extra painted surfaces behind the globes are visible when the globes move.

## Desktop Rojo and vault sync

Extract this archive and run the following command from the extracted folder in PowerShell with Node installed. Use it before reconnecting Rojo to avoid restoring an older roster.

```
node .\Install-Keeper.cjs
```

The default project root is OneDrive\Desktop\Auto Battler under the current Windows user. For another location, supply its full Auto Battler folder path as the first argument. The installer checks conflicts, makes backups beside the installer, adds this character to the existing indexes and keeps other roster entries. It adds the art and catalog entry if the sibling Riftfall Vault is present. The shared modules in the archive are a dated Studio snapshot. Use the installer to merge them with the current Desktop files. Do not overwrite the shared indexes wholesale.

## Animation and effects

The existing ShortlistArt renderer animates the individual layers at 24 frames per second. The full-size editable rig, individual parts, expressions, animations, preview sheets, clip data, portrait comparison, and source snapshot live in Riftfall Vault/05 Art and Audio/Assets/SnowglobeKeeper. The extra bases and rear hand complete the hidden portions of each part in flight. The ability art uses the supplied globes and the existing Winter Festival snowflake.

| Ability | Globe action | Main cue at normal speed |
| --- | --- | --- |
| Snowglobe | The captive globe rises clear of both hands | 625 ms |
| Flurry Shake | Three small globes leave the rack in sequence | 667 ms |
| Keepsake | The middle cottage globe lifts out | 583 ms |
| Attack | The pine globe flies out | 417 ms |

## Verification

The main Riftfall Studio client ran a local practice fight beside Guard. A separate client test used the combat engine to fire all three abilities and verified each moving globe returned to its resting position. The client loaded all three Mythic portraits, the battle face, four skill icons and eight clips. The game continues to use its existing combat rules and event availability. The current playtest may retain cached modules until the next playtest. No Roblox publication is included.

## Rebuild

In a scratch copy of the SnowglobeKeeper folder, use Node 24 with sharp, pngjs and @napi-rs/canvas. Run Build/rig.cjs, Build/motion.cjs and Build/preview.cjs in order. To rebuild portraits copy the project's UnitPortraits/Compose.cjs, Beekeeper.png, Acrobat.png and SnowglobeKeeper.png to game/art/UnitPortraits, add game/src/shared/Combat/HeroData.luau and copy the Hub and Summon art folders into game/art. Use Build/cards.cjs and Build/cardcheck.cjs. Build/deploy.cjs uses baseline/live.json to stage the tested Studio integration. Review any changes to shared modules against the latest Studio sources before applying.
