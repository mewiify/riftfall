$ErrorActionPreference = 'Stop'
$sharedRoot = 'C:\Users\earll\OneDrive\Desktop\Auto Battler'
$game = Join-Path $sharedRoot 'Riftfall Game'
$vault = Join-Path $sharedRoot 'Riftfall Vault'
$art = Join-Path $vault '05 Art and Audio'
$assets = Join-Path $art 'Assets\Pyre'
$source = Join-Path $assets 'Source snapshot'
$actual = 'C:\Users\earll\Documents\Codex\2026-12-14\new-chat'
if (Test-Path -LiteralPath $assets) { throw 'The Pyre asset folder already exists.' }
New-Item -ItemType Directory -Path $assets, $source, "$assets\Studio", "$source\client", "$source\shared\Combat" | Out-Null
Get-ChildItem -LiteralPath "$actual\work\pack" | ForEach-Object {Copy-Item -LiteralPath $_.FullName -Destination $assets -Recurse}
foreach ($name in 'Pyre-in-Studio.jpg','Pyre-in-Battle.jpg','Pyre-Battle-Card.jpg') {
    Copy-Item -LiteralPath "$actual\outputs\$name" -Destination "$assets\Studio"
}
foreach ($path in 'client\PyreArt', 'client\PyreShowcase.luau', 'client\BattleUI.client.luau', 'client\HubUI.client.luau', 'client\UIKit.luau', 'shared\Combat\HeroData.luau') {
    $destination = Split-Path -Parent (Join-Path $source $path)
    Copy-Item -LiteralPath "$game\src\$path" -Destination $destination -Recurse
}
$notePath = Join-Path $art 'Models and Textures.md'
New-Item -ItemType File -Path $notePath | Out-Null
$note = @"
---
type: art-catalog
status: draft
updated: 2026-12-14
---
# Models and Textures

Shared inventory for Riftfall. Pyre is the first entry. See [[Art Direction]] for the project's visual style.

## Pyre

**In Studio.** The 2D cutout is integrated into Place1 and was tested in Stage 1-1. Pyre has idle, attack, casting, and hit animations. Flare and Detonate share a casting animation with different effects. Attack and Strike use the projectile. The Units panel, summon results, turn order, and battle controls use her portrait or icons.

![[05 Art and Audio/Assets/Pyre/Pyre-Sheet.png|800]]

[Studio character preview](Assets/Pyre/Studio/Pyre-in-Studio.jpg) · [Battle screenshot](Assets/Pyre/Studio/Pyre-in-Battle.jpg) · [Battle card](Assets/Pyre/Studio/Pyre-Battle-Card.jpg) · [Motion preview](Assets/Pyre/Pyre-Motion.webp)

### Models, images, and effects

| Asset | Files | Use |
| --- | --- | --- |
| Ten-layer cutout | [Editable PSD](Assets/Pyre/Rig/Pyre.psd) · [Assembled PNG](Assets/Pyre/Rig/Assembled.png) · [Layer positions and pivots](Assets/Pyre/Rig/layout.json) | Editable character source and neutral assembly |
| Expressions | [Blink](Assets/Pyre/Rig/Faces/Blink.png) · [Cast](Assets/Pyre/Rig/Faces/Cast.png) · [Hit](Assets/Pyre/Rig/Faces/Hit.png) | Head replacements beneath the front hair |
| Portraits | [Smile](Assets/Pyre/Portraits/Smile.png) · [Blink](Assets/Pyre/Portraits/Blink.png) · [Cast](Assets/Pyre/Portraits/Cast.png) · [Hit](Assets/Pyre/Portraits/Hit.png) | Transparent icons for character UI |
| Full-body art | [Idle](Assets/Pyre/Poses/Idle.png) · [Attack](Assets/Pyre/Poses/Attack.png) · [Ability](Assets/Pyre/Poses/Ability.png) · [Hit](Assets/Pyre/Poses/Hit.png) | 1254 × 1254 illustrations and pose reference |
| Fire effects | [Palm flame and Flare icon](Assets/Pyre/Spells/Palm-flame.png) · [Projectile and Strike icon](Assets/Pyre/Spells/Projectile.png) · [Detonate](Assets/Pyre/Spells/Detonation.png) | Separate transparent effects |
| Sprite sheets | [Idle](Assets/Pyre/Animation/Idle.png) · [Attack](Assets/Pyre/Animation/Attack.png) · [Ability](Assets/Pyre/Animation/Ability.png) · [Hit](Assets/Pyre/Animation/Hit.png) · [Timing data](Assets/Pyre/Animation/clips.json) | Four 16-frame exports for reference and reuse. The current Studio implementation animates the cutout pieces. |

The [original handoff notes](Assets/Pyre/Start%20here.txt) describe the exported sprite sheets. The [art prompts](Assets/Pyre/Art%20prompts.txt) document how the illustrations and parts were made.

#### Individual cutout textures

"@
$parts = Get-ChildItem -LiteralPath "$assets\Rig\Parts" -Filter '*.png' | Sort-Object Name
foreach ($file in $parts) {
    $note += "`n- [$($file.BaseName)](Assets/Pyre/Rig/Parts/$($file.Name))"
}
$note += @"


### Luau source

The live Rojo project is in the sibling folder **Riftfall Game**. Edit its files when changing the game. The vault holds a readable source snapshot from December 14, 2026 so Claude can inspect the implementation from the vault.

| File in the game repo | Copy in this vault |
| --- | --- |
| src/client/PyreArt/init.luau | [Texture decoding, layered animation and spell effects](Assets/Pyre/Source%20snapshot/client/PyreArt/init.luau) |
| src/client/PyreArt/Motion.luau | [Texture coordinates and per-layer animation keyframes](Assets/Pyre/Source%20snapshot/client/PyreArt/Motion.luau) |
| src/client/PyreArt/Index.luau | [Texture module index](Assets/Pyre/Source%20snapshot/client/PyreArt/Index.luau), with the Parts and Icons modules alongside it |
| src/client/PyreShowcase.luau | [Character preview and ability controls](Assets/Pyre/Source%20snapshot/client/PyreShowcase.luau) |
| src/client/BattleUI.client.luau | [Battle integration, portraits, cooldowns and impact timing](Assets/Pyre/Source%20snapshot/client/BattleUI.client.luau) |
| src/client/HubUI.client.luau | [Collection, summon and Studio preview integration](Assets/Pyre/Source%20snapshot/client/HubUI.client.luau) |
| src/client/UIKit.luau | [Shared UI helpers](Assets/Pyre/Source%20snapshot/client/UIKit.luau) |
| src/shared/Combat/HeroData.luau | [Pyre's stats, passive, abilities and row bonuses](Assets/Pyre/Source%20snapshot/shared/Combat/HeroData.luau) |

## Adding or updating an asset

Add an entry to this catalog whenever you make or revise a Riftfall model or texture. Store the preview and editable or import-ready files under Assets in this section. Record where the asset appears, its animation or texture files, and the live code paths. If the code is outside the vault, refresh the relevant vault snapshot and note its date. Keep design approvals in the existing decision log.
"@
Set-Content -LiteralPath $notePath -Value $note -Encoding utf8
$dashboard = Join-Path $vault '00 Home\Dashboard.md'
$before = [IO.File]::ReadAllText($dashboard)
$section = '[[Art Direction]] · [[Audio Direction]]'
if (!$before.Contains($section)) { throw 'Dashboard section changed' }
[IO.File]::WriteAllText($dashboard, $before.Replace($section, "$section · [[Models and Textures]]"))

