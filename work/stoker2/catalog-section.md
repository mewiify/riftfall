### Stoker v3 · Approved and playable · 2026-12-15

Earl approved [[D-100 Stoker v3]] under [[D-095 Guard Art Standard]]. Stoker keeps his soot marks, nose bandage, red headband and coal shovel. The orange grate makes his backpack furnace visible beside his arm. He is a Common back-row attacker who Burns enemies and deals double damage to Burning targets.

![[05 Art and Audio/Assets/Stoker/v3/Stoker-v3-Sheet.png|850]]

![[05 Art and Audio/Assets/Stoker/v3/Stoker-v3-Motion.webp|690]]

[Approved design](Assets/Stoker/v3/Concepts/Stoker-v3.png) · [Roster comparison](Assets/Stoker/v3/Concepts/Stoker-v3-Comparison.png) · [Sheet](Assets/Stoker/v3/Stoker-v3-Sheet.png) · [Motion](Assets/Stoker/v3/Stoker-v3-Motion.webp) · [Studio](Assets/Stoker/v3/Studio.jpg) · [Battle](Assets/Stoker/v3/Battle.jpg)

**Rig** · [Assembly](Assets/Stoker/v3/Rig/Assembled.png) · [12-layer PSD](Assets/Stoker/v3/Rig/Stoker-v3.psd) · [Pivots and swaps](Assets/Stoker/v3/Rig/layout.json) · [Parts atlas](Assets/Stoker/v3/Rig/Atlas.png) · [Icons](Assets/Stoker/v3/Rig/Icons.png)

- Parts · [Smoke](Assets/Stoker/v3/Rig/Parts/Smoke.png) · [Boiler](Assets/Stoker/v3/Rig/Parts/Boiler.png) · [Shovel](Assets/Stoker/v3/Rig/Parts/Shovel.png) · [Leg-left](Assets/Stoker/v3/Rig/Parts/Leg-left.png) · [Leg-right](Assets/Stoker/v3/Rig/Parts/Leg-right.png) · [Hair-back](Assets/Stoker/v3/Rig/Parts/Hair-back.png) · [Costume](Assets/Stoker/v3/Rig/Parts/Costume.png) · [Arm-cast](Assets/Stoker/v3/Rig/Parts/Arm-cast.png) · [Throw](Assets/Stoker/v3/Rig/Parts/Throw.png) · [Flame](Assets/Stoker/v3/Rig/Parts/Flame.png) · [Arm-grip](Assets/Stoker/v3/Rig/Parts/Arm-grip.png) · [Head](Assets/Stoker/v3/Rig/Parts/Head.png) · [Hair-front](Assets/Stoker/v3/Rig/Parts/Hair-front.png)
- Face changes · [Blink](Assets/Stoker/v3/Rig/Faces/Blink.png) · [Cast](Assets/Stoker/v3/Rig/Faces/Cast.png) · [Hit](Assets/Stoker/v3/Rig/Faces/Hit.png)
- Portraits · [Smile](Assets/Stoker/v3/Portraits/Smile.png) · [Blink](Assets/Stoker/v3/Portraits/Blink.png) · [Cast](Assets/Stoker/v3/Portraits/Cast.png) · [Hit](Assets/Stoker/v3/Portraits/Hit.png)
- Drawings · [Idle](Assets/Stoker/v3/Poses/Idle.png) · [Attack](Assets/Stoker/v3/Poses/Attack.png) · [Empowered](Assets/Stoker/v3/Poses/Empowered.png) · [Hit](Assets/Stoker/v3/Poses/Hit.png) · [Cheer](Assets/Stoker/v3/Poses/Cheer.png)
- Effects · [Coal](Assets/Stoker/v3/Spells/Coal.png) · [Fireball](Assets/Stoker/v3/Spells/Fireball.png) · [Smoke](Assets/Stoker/v3/Spells/Smoke.png) · [Flame](Assets/Stoker/v3/Spells/Flame.png)
- Sprite sheets · [Idle](Assets/Stoker/v3/Animation/Idle.png) · [Attack](Assets/Stoker/v3/Animation/Attack.png) · [Empowered](Assets/Stoker/v3/Animation/Empowered.png) · [Hit](Assets/Stoker/v3/Animation/Hit.png) · [Timing](Assets/Stoker/v3/Animation/clips.json)
- Animated previews · [Idle](Assets/Stoker/v3/Animation/Idle.webp) · [Attack](Assets/Stoker/v3/Animation/Attack.webp) · [Empowered](Assets/Stoker/v3/Animation/Empowered.webp) · [Hit](Assets/Stoker/v3/Animation/Hit.webp)

**Source** · [Handoff](Assets/Stoker/v3/Start%20here.txt) · [Prompts](Assets/Stoker/v3/Art%20prompts.txt) · [Original sheets](Assets/Stoker/v3/Build/src/) · [Build scripts](Assets/Stoker/v3/Build/) · [Game code](Assets/Stoker/v3/Source%202026-12-15/) · [Actor](Assets/Stoker/v3/Source%202026-12-15/StokerArt/init.luau) · [Motion](Assets/Stoker/v3/Source%202026-12-15/StokerArt/Motion.luau) · [Battle](Assets/Stoker/v3/Source%202026-12-15/BattleUI.client.luau) · [Showcase](Assets/Stoker/v3/Source%202026-12-15/PyreShowcase.luau) · [Hub](Assets/Stoker/v3/Source%202026-12-15/HubUI.client.luau)

The live renderer is in `Riftfall Game/src/client/StokerArt`. Smoke moves with the pipe and fire follows the shovel. The coal hits at 515 ms. A Burning double-damage event triggers the leaping fireball, which hits at 640 ms. Speed changes scale the timing. No balance changes.

Reviewed 64 frames and verified 1,536 samples. In two isolated Studio client battles at 1× and 2×, all 13 attacks matched their targets, including nine empowered shots. The effect icons use 128 px cells to limit image memory. Full-size effect drawings are in Spells. The running session still had v2 loaded during these tests. Start a fresh session after Rojo sync for v3. No publishing or physical phone test.

### Stoker v2 · Archived

[Pre-redesign client code](Assets/Stoker/Archive/v2-live-2026-12-15/)
