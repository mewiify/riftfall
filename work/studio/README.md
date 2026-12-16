# Riftfall • Pyre preview

Open Riftfall-Pyre.rbxlx as a separate place in Roblox Studio, then press Play. The Pyre screen shows her base stats, passive, row bonuses and three ability descriptions from HeroData. Tap any ability to preview its motion. Attack and Take hit are also available.

Fight 3 and Mini-boss run the existing five-unit practice teams from FightData. Use Auto to let the fight play out, or tap available ability icons on a hero's turn. Pyre's bottom-bar icons show Flare, Detonate and Strike from left to right. Cooldowns replace the icons with numbers. The Pyre button returns to the showcase after a fight.

## Scope

This independent Rojo project uses copies of Riftfall's combat modules and UIKit. The practice server only runs fights 3 and 4. It contains no player profile, campaign progression, rewards, or saving. Other characters retain the prototype art. No live place or Claude session was changed.

## Handoff for the game project

- PyreArt is a client ModuleScript. Its children contain compressed artwork. It uses [EncodingService](https://create.roblox.com/docs/reference/engine/classes/EncodingService) to decode RGBA textures for [EditableImage](https://create.roblox.com/docs/reference/engine/classes/EditableImage). The bundled version is for testing in Studio. For release, replace embedded sheets with approved Roblox image assets to reduce the amount of source sent to each client.
- PyreShowcase is the separate character screen. Its practice controls belong only to this preview.
- BattleUI contains the sprite, portrait, cooldown and event connections. Port just those parts to the campaign client. Keep the existing campaign server, hub and navigation in the game.
- Flare and Detonate share the large cast, with different effects on the affected units. Strike and basic attack share the projectile animation. Hit plays when Pyre takes damage. The action timings are shortened for Riftfall's 0.9-second action interval and follow the 1× or 2× setting.
- Artwork uses 256-pixel square cells. The four clips contain 16 frames each. A fifth texture supplies the portrait and three spell icons.
- To rebuild from this directory, run `rojo build default.project.json -o Riftfall-Pyre.rbxlx`. Built with Rojo 7.7.1.

## Checks

The build and embedded textures were checked outside Studio. The live client still needs a Play test on desktop and phone. If image creation fails, check Studio Output for the Pyre warning. The battle keeps its placeholder controls when art is unavailable.

