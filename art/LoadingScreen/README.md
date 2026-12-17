# Loading screen pictures

These are the pictures for `src/first/Loading`, the animation between Roblox's join screen and the hub.
**It stays switched off until the IDs are filled in.** Until then the game opens as it did before.

## Switching it on
1. In the Creator Dashboard (or Studio's Asset Manager), upload every PNG here as an **Image** under the
   **Cryptic Art Studios** group, so the game can use them.
2. Copy each picture's ID into `src/first/Loading/Art.luau`. The names match the file names:
   `Sky.png` is `Scene.Sky`, `HeroPyre.png` is `Heroes.Pyre`.
3. All 15 in `Scene` are needed. A hero without an ID is left out of the shuffle.
4. Sync with Rojo, then press Play in Studio.

The same two pictures (`Logo` and `Star1`) also put the real logo in the hub's top banner. The star is a
separate picture there because the loading screen's star flies up and lands on it.

## What is in the sheets
| File | Contents |
|---|---|
| Sky, Meadow | Full backgrounds |
| Logo | The logo without its star |
| Icon | The game icon without its star |
| Star1, Star2 | 3 x 3 cells of 341 px. Cells 0 to 14: the star from the logo's own star to white heat. 15 to 17: sparks |
| Strike1 to 3 | The big lightning strike and its two after-strikes |
| Arcs | Three star bursts (512 px), three small arcs and the comet's head (256 px) |
| CloudsNight, CloudsStorm, CloudsDawn | Two clouds each, 990 x 511 |
| CloudDecks | Night, storm and dawn cloud banks, 825 x 341 |
| Glow | Soft light, eclipse ring, two far-off bolts |
| Hero... | Full-body heroes from `art/UnitPortraits`, feet on the bottom edge |

Keep the sizes when replacing a file: the code cuts the sheets by pixel.

## Changing the animation
- `Parts.luau`: the seven parts. Each is a function of its own time, so changing one leaves the others alone.
- `Show.luau`: the order of the parts and the hero shuffle.
- `Heroes.luau`: names and tips.
