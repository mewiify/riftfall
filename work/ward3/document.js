const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-110 Warden v3.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Warden v3 · Draft'),b=md.indexOf('### Warden v2 · Approved and playable')
const match=s.match(/^\| D-109 .*$/m)
if(a<0||b<a||!match||s.includes('D-110')||fs.existsSync(entry)||md.slice(a,b).trim().replaceAll('\r','')!==read('section.md').replace(/^\uFEFF/,'').trim().replaceAll('\r',''))throw Error('Review latest decision log or catalog')
const base='Assets/Warden/v3/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+encodeURI(base+file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Warden v3 · Approved and playable · 2026-12-15',
'Earl approved [[D-110 Warden v3]] under [[D-095 Guard Art Standard]]. Warden wears a horned helmet with cyan inlays, dark beard, ivory fur, bronze-trimmed plate and violet cape. His tall kite shield has a cyan rune. The rig matches the approved drawing at 45, 64 and 88 px wide at heights of 56, 80 and 110 px.',
'![[05 Art and Audio/Assets/Warden/v3/Warden-v3-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Warden/v3/Warden-v3-Motion.webp|800]]',
row('Review',link('Concepts/Warden-v3.png','Approved design'),link('Concepts/Reference-v3.png','Original sheet'),link('Concepts/Warden-v3-Comparison.png','Guard comparison'),link('Warden-v3-Sheet.png','Sheet'),link('Warden-v3-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg'),link('Rig-Comparison.png','Playable rig comparison')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Warden-v3.psd','10-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Faces','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Effects and shield','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The torso stays still at idle. Both boots remain planted. The helmet and hair follow the face, the shield follows the fist and Taunt swaps in an open palm. Shield bash connects at 315 ms, Taunt at 480 ms and Bulwark at 440 ms. Epic front-row role, opening Shield, cooldowns and stats are unchanged.',
'Live files are in Riftfall Game/src/client/WardenArt. [Previous v2 client](Assets/Warden/Archive/v2-live-2026-12-15/WardenArt/).',
row('Game code',link(source+'WardenArt/init.luau','Renderer'),link(source+'WardenArt/Motion.luau','Motion'),link(source+'WardenArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau')),
row('Production',link('Start here.txt','Handoff and checks'),link('Art prompts.txt','Prompts'),link('Build/src/','Drawings'),link('Build/','Build scripts'),link('Animation/clips.json','Timing'),link(source,'Dated code snapshot')),
'Reviewed 80 frames and checked 1,920 interpolated samples. A duplicate local test copy reached the image budget. Releasing it allowed all eight heroes to load together. In Studio the shield tracked the hand within 0.001 artboard pixel over 131 samples. At both 1× and 2× the interrupted Taunt recovered and each isolated battle ran 25 turns with five correct effect targets and cues. The main Play session needs a fresh start after Rojo sync. No publishing or physical phone test.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-110
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-110 Warden v3

## Decision

Earl approved the [[Models and Textures#Warden|Warden v3 remodel]] based on his reference sheet. The dark beard, curved horns, bronze pauldrons, violet cape and pointed cyan rune shield define his silhouette. This supersedes [[D-098 Warden v2]]. Follow [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

The ten-layer rig uses separate hand and expression drawings. Warden keeps his epic front-row kit. The production pack contains the approved illustration, editable parts, motion, effects, code and Studio previews.
`
const line='| D-110 | 2026-12-15 | Earl approved Warden v3 with a dark beard and cyan rune kite shield. | [[D-110 Warden v3]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+md.slice(b).replace('### Warden v2 · Approved and playable','### Warden v2 · Archived'))
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Warden v3 · Approved'))
