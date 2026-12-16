const fs=require('fs'),path=require('path'),assert=require('assert')
const [vault,root,client]=process.argv.slice(2)
const art=path.join(vault,'05 Art and Audio'),catalog=path.join(art,'Models and Textures.md'),log=path.join(vault,'08 Decisions/Decision Log.md'),rec=path.join(vault,'08 Decisions/D-114 Grunt v1.md')
const cat=fs.readFileSync(catalog,'utf8'),log0=fs.readFileSync(log,'utf8'),a=cat.indexOf("### Grunt v1 · Draft"),b=cat.indexOf('## Interface',a)
assert(a>0&&b>a&&b-a<1600&&!log0.includes('D-114')&&!fs.existsSync(rec))
const L=(name,p)=>{assert(fs.existsSync('pack/'+p),p);return '['+name+'](Assets/Grunt/v1/'+p.replaceAll(' ','%20')+')'}
const section=`### Grunt v1 · Approved enemy · 2026-12-15

Earl approved [[D-114 Grunt v1]] under [[D-095 Guard Art Standard]]. Place Grunt in the right front row. His gaze and attacks go left. Keep the longer cape tail on screen right and leave horizontal flipping off.

![[05 Art and Audio/Assets/Grunt/v1/Grunt-v1-Sheet.png|920]]

${L('Approved master','Concepts/Grunt-v1.png')} · ${L('Reference','Concepts/Reference-v1.png')} · ${L('Guard comparison','Rig-Comparison.png')} · ${L('Handoff','Start here.txt')}

![[05 Art and Audio/Assets/Grunt/v1/Grunt-v1-Motion.webp|600]]

The rig uses 14 cutouts, four alternate faces and three independent effects. The hand and sword share one layer. At 56, 80 and 110 px tall, the assembled rig matches the approved width at 42, 60 and 83 px. Guard measures 40, 57 and 79 px at those heights.

${L('Layered PSD','Rig/Grunt-v1.psd')} · ${L('Rest pose','Rig/Assembled.png')} · ${L('Parts','Rig/Parts')} · ${L('Pivots','Rig/layout.json')} · ${L('Motion','Rig/motion.json')} · ${L('Faces','Rig/Faces')} · ${L('Portraits','Portraits')} · ${L('Poses','Poses')} · ${L('Effects','Spells')} · ${L('Atlas','Rig/Atlas.png')} · ${L('Build scripts and source art','Build')} · ${L('Prompts','Build/Prompts.json')}

Grunt alternates slash and lunge on his existing basic attack. Both take 36 frames at 24 fps and cue at index 7. Idle takes 48 frames and hit recovery takes 12. Every transparent PNG sequence has identical neutral endpoints. Keep the foot anchor at (563, 906) on the 1024 px frames. The sheets contain 16 samples each.

${['Idle','Attack','Lunge','Hit'].map(n=>L(n,'Animation/'+n+'.webp')).join(' · ')} · ${L('Timing','Animation/clips.json')} · ${L('Sequences and sheets','Animation')}

**Godot 4.8** — Live files in \`${root}/art/enemies/grunt/\`. Instance Grunt.tscn at the foot position. The preview runs independently of the main scene. ${L('Preview project','Godot/project.godot')} · ${L('Scene','Godot/art/enemies/grunt/Grunt.tscn')} · ${L('Controller','Godot/art/enemies/grunt/grunt.gd')} · ${L('Checks','Godot/check.gd')}

**Roblox** — Live files in \`${client}/GruntArt/\` and \`BattleUI.client.luau\` in the same client directory. ${L('Actor','Source 2026-12-15/client/GruntArt/init.luau')} · ${L('Battle UI','Source 2026-12-15/client/BattleUI.client.luau')} · ${L('Code snapshot','Source 2026-12-15')}

![[05 Art and Audio/Assets/Grunt/v1/Battle.jpg|900]]

Godot passed leftward impact, interruption and recovery checks at 1×, 2× and 3×. Studio used an isolated client battle screen with local BattleEngine events and server actions disabled. Guard and Pyre faced Grunt and Slinger. At each speed seven attacks produced seven correctly timed effects on the intended targets. All 11 art modules loaded. Physical phones and published servers remain untested.

`
const decision=`---
type: decision
id: D-114
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-114 Grunt v1

Earl approved the left-facing Grunt design for the enemy front row. Keep his tousled brown hair, pale scarf, patched clothes and torn cape. He stands on the right and faces the player team on the left. The master already has the correct orientation.

![[05 Art and Audio/Assets/Grunt/v1/Concepts/Grunt-v1.png|420]]

See [[Models and Textures#Grunt]] and [[Unit Art Workflow]].
`
const log1=log0.replace(/^(\| D-113 [^\r\n]*)(\r?\n)/m,'$1$2| D-114 | 2026-12-15 | Earl approved Grunt v1 facing left from the enemy front row. | [[D-114 Grunt v1]] |$2')
assert(log1!==log0)
const target=path.join(art,'Assets/Grunt/v1')
assert(!fs.existsSync(target))
fs.cpSync('pack',target,{recursive:true})
assert(fs.readFileSync(catalog,'utf8')===cat&&fs.readFileSync(log,'utf8')===log0)
fs.writeFileSync(rec,decision,{flag:'wx'})
fs.writeFileSync(catalog,cat.slice(0,a)+section+cat.slice(b))
fs.writeFileSync(log,log1)
console.log(target,fs.readdirSync(target,{recursive:true}).length)

