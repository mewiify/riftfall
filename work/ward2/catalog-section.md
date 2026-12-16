### Warden v2 · Approved and playable · 2026-12-15

Earl approved [[D-098 Warden v2]] under [[D-095 Guard Art Standard]]. The horned helmet, pale beard, cyan eyes and rune shield carry over from the first design. The new art adds bronze trim and a diamond clasp that echoes Guard’s armor. Warden keeps his own round shield and wider stance.

![[05 Art and Audio/Assets/Warden/v2/Warden-v2-Sheet.png|840]]

![[05 Art and Audio/Assets/Warden/v2/Warden-v2-Motion.webp|740]]

[Approved master](Assets/Warden/Concepts/Warden-v2.png) · [Comparison with Guard and Pyre](Assets/Warden/Concepts/Warden-v2-Comparison.png) · [Original reference](Assets/Warden/Concepts/Reference.png) · [Sheet](Assets/Warden/v2/Warden-v2-Sheet.png) · [Motion](Assets/Warden/v2/Warden-v2-Motion.webp) · [Studio preview](Assets/Warden/v2/Studio.jpg) · [Battle](Assets/Warden/v2/Battle.jpg)

**Playable rig** · [Assembly](Assets/Warden/v2/Rig/Assembled.png) · [Ten-layer PSD](Assets/Warden/v2/Rig/Warden-v2.psd) · [Pivots and swaps](Assets/Warden/v2/Rig/layout.json) · [Texture atlas](Assets/Warden/v2/Rig/Atlas.png) · [Icon atlas](Assets/Warden/v2/Rig/Icons.png)

- Parts · [Cape](Assets/Warden/v2/Rig/Parts/Cape.png) · [Leg-left](Assets/Warden/v2/Rig/Parts/Leg-left.png) · [Leg-right](Assets/Warden/v2/Rig/Parts/Leg-right.png) · [Arm-shield](Assets/Warden/v2/Rig/Parts/Arm-shield.png) · [Costume](Assets/Warden/v2/Rig/Parts/Costume.png) · [Arm-fist](Assets/Warden/v2/Rig/Parts/Arm-fist.png) · [Raised](Assets/Warden/v2/Rig/Parts/Raised.png) · [Hair](Assets/Warden/v2/Rig/Parts/Hair.png) · [Head](Assets/Warden/v2/Rig/Parts/Head.png) · [Helmet](Assets/Warden/v2/Rig/Parts/Helmet.png) · [Shield](Assets/Warden/v2/Rig/Parts/Shield.png)
- Face swaps · [Smile](Assets/Warden/v2/Rig/Faces/Smile.png) · [Blink](Assets/Warden/v2/Rig/Faces/Blink.png) · [Cast](Assets/Warden/v2/Rig/Faces/Cast.png) · [Hit](Assets/Warden/v2/Rig/Faces/Hit.png)
- Portraits · [Smile](Assets/Warden/v2/Portraits/Smile.png) · [Blink](Assets/Warden/v2/Portraits/Blink.png) · [Cast](Assets/Warden/v2/Portraits/Cast.png) · [Hit](Assets/Warden/v2/Portraits/Hit.png)
- Pose artwork · [Idle](Assets/Warden/v2/Poses/Idle.png) · [Attack](Assets/Warden/v2/Poses/Attack.png) · [Taunt](Assets/Warden/v2/Poses/Taunt.png) · [Bulwark](Assets/Warden/v2/Poses/Bulwark.png) · [Hit](Assets/Warden/v2/Poses/Hit.png)
- Shield and effects · [Shield](Assets/Warden/v2/Spells/Shield.png) · [Taunt](Assets/Warden/v2/Spells/Taunt.png) · [Bulwark](Assets/Warden/v2/Spells/Bulwark.png) · [Impact](Assets/Warden/v2/Spells/Impact.png)
- Sprite sheets · [Idle](Assets/Warden/v2/Animation/Idle.png) · [Attack](Assets/Warden/v2/Animation/Attack.png) · [Taunt](Assets/Warden/v2/Animation/Taunt.png) · [Bulwark](Assets/Warden/v2/Animation/Bulwark.png) · [Hit](Assets/Warden/v2/Animation/Hit.png) · [Timing](Assets/Warden/v2/Animation/clips.json)
- Animated previews · [Idle](Assets/Warden/v2/Animation/Idle.webp) · [Attack](Assets/Warden/v2/Animation/Attack.webp) · [Taunt](Assets/Warden/v2/Animation/Taunt.webp) · [Bulwark](Assets/Warden/v2/Animation/Bulwark.webp) · [Hit](Assets/Warden/v2/Animation/Hit.webp)

**Implementation** · [Handoff and tests](Assets/Warden/v2/Start%20here.txt) · [Art prompts](Assets/Warden/v2/Art%20prompts.txt) · [Drawings](Assets/Warden/v2/Build/src/) · [Build scripts](Assets/Warden/v2/Build/) · [Code snapshot](Assets/Warden/v2/Source%202026-12-15/) · [Actor](Assets/Warden/v2/Source%202026-12-15/WardenArt/init.luau) · [Motion data](Assets/Warden/v2/Source%202026-12-15/WardenArt/Motion.luau) · [Battle](Assets/Warden/v2/Source%202026-12-15/BattleUI.client.luau) · [Showcase](Assets/Warden/v2/Source%202026-12-15/PyreShowcase.luau) · [Hub](Assets/Warden/v2/Source%202026-12-15/HubUI.client.luau)

The live renderer is in `Riftfall Game/src/client/WardenArt`. The shield follows the grip during the bash and Bulwark. Taunt uses a second arm drawing at the same shoulder. The torso stays fixed at idle. Normal speed cues are 315 ms for bash contact, 480 ms for Taunt and 440 ms for Bulwark. Combat rules are unchanged.

Checked 80 frames and 1,920 interpolated samples. Two isolated 25-turn Studio battles at 1× and 2× matched the intended effects and targets. Hit recovery after an interrupted Taunt passed at both speeds. The existing Play session still had v1 loaded during testing. Sync Rojo in edit mode and start a new session to see v2. No publishing or physical phone test.

### Warden v1 · Archived

[Pre-redesign client code](Assets/Warden/Archive/v1-live-2026-12-15/)
