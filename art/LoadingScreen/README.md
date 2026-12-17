# Loading screen pictures

These are the pictures for `src/first/Loading`, the animation between Roblox's join screen and the hub.
They are uploaded to the **Cryptic Art Studios** group, and their IDs are in `src/first/Loading/Art.luau`
(`Sky.png` is `Scene.Sky`, `HeroPyre.png` is `Heroes.Pyre`).

## Changing a picture
An uploaded picture can't be replaced. Upload the new file as an Image under the group and change its ID.
If any of the 15 `Scene` IDs is 0, the loading screen switches itself off and the game opens without it.
A hero without an ID is left out of the shuffle.

`Logo` and `Star1` also put the real logo in the hub's top banner. The star is a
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
