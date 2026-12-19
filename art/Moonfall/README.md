# Moonfall icons in game

Astra's ivory-and-gold Moonfall icon pack replaces the chibi icon wherever the pack has a match.
The full library (all 256 icons, `Icons.json`, `Catalog.html`) stays in the vault at
`Riftfall Vault/05 Art and Audio/Assets/Interface/MoonfallIcons`. Only the icons the game uses are copied here.

- `Map.csv`: game icon key, Moonfall icon, and which sheet it lands on (`Main` 128 px, `Extra` 64 px, `Mode` 192 px).
- `128/`: 128 px atlas tiles. `256/`: masters for the 192 px mode tiles (Tower, Boss, Duo Tower, Expeditions).
- `Overlay.cjs`: paints them over the packed sheets in `src/client/InterfaceArt`. `Pack.ps1` runs it at the end;
  it can also run alone with `node art/Moonfall/Overlay.cjs` (Node 22+). Running it twice changes nothing.

To swap another icon, copy its 128 px tile from the vault into `128/`, add a line to `Map.csv`, and run `Overlay.cjs`.
Keys not in `Map.csv` keep their current art: currency and resource icons (gold, gems, cores, Timekeeper shard, XP, energy, summon ticket, gem pack; Earl wants them colorful), all battle effect icons (Earl's pick, one style per status row), the seven approved hub navigation icons (already ivory and gold),
hero ability icons, and rarity gems, because the pack has no matching picture for them.
