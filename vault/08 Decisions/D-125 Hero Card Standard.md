---
type: decision
id: D-125
status: approved
date: 2026-12-16
tags: [decision, art, ui]
---
# D-125 Hero Card Standard

Earl chose Beekeeper and Acrobat as the reference for every existing and future hero card, across all rarities and redesigns. Keep [[D-095 Guard Art Standard]] for illustration quality and follow [[Unit Art Workflow]] for new art approval.

| View | Source size | Framing |
| --- | --- | --- |
| Roster | 144 × 156 | Close face with eyes around y 84. Keep the upper right clear enough for the lock. |
| Party and unit details | 256 × 522 | Head and upper body with eyes around y 213. Keep room for level, stars, hero name, and row or rarity. |
| Summon results | 160 × 505 | Tall portrait with eyes around y 210. Keep rarity above and the name and skill seal below. |

Frame each face separately. A hat, wings, weapon or trailing hair can extend past the crop. Match the visible face size to the two references. Keep the rarity frame and navy fade and draw names and status in the interface. Check locked and selected states and long names at phone size.

## Implementation

In Riftfall Game, save the approved transparent master in `art/UnitPortraits/<HeroId>.png` and add the matching key in `Focus.json`. Follow the coordinate guide in Compose.cjs. Run `node art/UnitPortraits/Compose.cjs` from the game root with Node 24, sharp, @napi-rs/canvas and pngjs. The builder takes rarities from HeroData, makes all three portraits and packs both interfaces. It checks for missing portrait settings on heroes with art. A kit with no artwork may keep its temporary icon until its design is approved.

Check the main open Riftfall place in Studio. Use that place for tests and keep separate test places and experiences out of the workflow. Update [[Models and Textures#Interface]] with previews and a dated copy of the source.

[All cards](../05%20Art%20and%20Audio/Assets/Interface/HeroCardStandard-2026-12-16/Card.png) · [Main place roster](../05%20Art%20and%20Audio/Assets/Interface/HeroCardStandard-2026-12-16/MainRoster.jpg) · [Summon results](../05%20Art%20and%20Audio/Assets/Interface/HeroCardStandard-2026-12-16/MainSummon.jpg)