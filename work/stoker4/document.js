const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-106 Stoker v4.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Stoker v4 · Draft'),b=md.indexOf('### Stoker v3 · Approved and playable',a)
const match=s.match(/^\| D-105 .*$/m)
if(a<0||b<a||!match||s.includes('D-106')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
const base='Assets/Stoker/v4/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+base+encodeURI(file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Stoker v4 · Approved and playable · 2026-12-15',
'Earl approved the Stoker design in [[D-106 Stoker v4]] under [[D-095 Guard Art Standard]]. The hammer rests across his shoulders. His red eyes, tousled plum hair, rolled sleeves, brass fittings and soot-stained apron follow the standing pose in the upper left. The glowing furnace stays on the floor beside his boot on screen left.',
'![[05 Art and Audio/Assets/Stoker/v4/Stoker-v4-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Stoker/v4/Stoker-v4-Motion.webp|690]]',
row('Review',link('Concepts/Stoker-v4.png','Approved design'),link('Concepts/Reference-v4.png','Original sheet'),link('Concepts/Stoker-v4-Comparison.png','Guard comparison'),link('Stoker-v4-Sheet.png','Sheet'),link('Stoker-v4-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg'),link('Rig-Comparison.png','Playable rig comparison')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Stoker-v4.psd','10-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Face changes','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Spell art','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The ten-layer cutout uses separate front and back hair, face, apron, arms, boots, hammer and furnace. The hammer pivots inside the glove after interpolation. Forge brings in a separate anvil and sparks. Reach is an extra arm drawing. The actor interpolates 48 poses per clip.',
'Stoker is a Common back-row unit. Normal attacks alternate between Hammer sweep at 315 ms and Forge at 400 ms. The existing Burning double-damage event triggers Eruption at 440 ms. BurnAndDouble and stats are unchanged. Live files are in Riftfall Game/src/client/StokerArt, BattleUI.client.luau and PyreShowcase.luau. The previous client snapshot is under Assets/Stoker/Archive/v3-live-2026-12-15.',
row('Game code',link(source+'StokerArt/init.luau','Renderer'),link(source+'StokerArt/Motion.luau','Motion'),link(source+'StokerArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau'),link(source+'Effects.luau')),
group('Packed texture data',source+'StokerArt','.luau'),
group('Source drawings','Build/src'),group('Build scripts','Build','.js'),
row('Rebuild',link('Start here.txt'),link('Animation/clips.json','Timing'),link('Concepts/Prompt-v4.txt','Design prompt'),link('Art prompts.txt','Production prompts')),
'Verified 1,920 interpolated samples, 80 preview frames and both packed textures. All eight units loaded in Studio. The furnace held position across 288 live frames. The grip error stayed below 0.001 px. Two isolated battles at 1× and 2× matched all eight attacks, including five double-damage hits. Temporary effects cleared and Studio returned to Edit.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-106
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-106 Stoker v4

## Decision

Earl approved the [[Models and Textures#Stoker|Stoker v4 design]] based on his reference sheet. Keep the furnace next to his boot, the cracked hammer over his shoulders and the red-eyed smith design. This supersedes [[D-100 Stoker v3]]. Follow [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

Hammer sweep and Forge alternate on normal hits. Eruption follows the existing Burning double-damage combo. The production pack includes the art, rig, animations, code and Studio checks.
`
const line='| D-106 | 2026-12-15 | Earl approved Stoker v4 with a separate furnace beside his boot. | [[D-106 Stoker v4]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
let tail=md.slice(b).replace('### Stoker v3 · Approved and playable','### Stoker v3 · Archived')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+tail)
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Stoker v4 · Approved'))
