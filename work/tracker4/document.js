const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-109 Tracker v4.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Tracker v3 · Approved and playable'),b=a
const match=s.match(/^\| D-108 .*$/m)
if(a<0||b<a||!match||s.includes('D-109')||md.includes('### Tracker v4')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
const base='Assets/Tracker Dart Frog/v4/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+encodeURI(base+file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Tracker v4 · Approved and playable · 2026-12-15',
'Earl approved the Tracker design in [[D-109 Tracker v4]] under [[D-095 Guard Art Standard]]. The approved upper-left pose has a curled sage forelock, wire glasses, violet eyes, dark waistcoat and split ivory laboratory coat. The poison rests on her glove. Compare the playable rig to the approved drawing, Guard and Stoker at 56, 80 and 110 px.',
'![[05 Art and Audio/Assets/Tracker Dart Frog/v4/Tracker-v4-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Tracker Dart Frog/v4/Tracker-v4-Motion.webp|690]]',
row('Review',link('Concepts/Tracker-v4.png','Approved design'),link('Concepts/Reference-v4.png','Original sheet'),link('Concepts/Tracker-v4-Comparison.png','Guard comparison'),link('Tracker-v4-Sheet.png','Sheet'),link('Tracker-v4-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg'),link('Rig-Comparison.png','Playable rig comparison')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Tracker-v4.psd','12-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Face changes','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Spell art','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The 12-layer rig keeps the glasses on the face. The two front coat panels and lining move separately. Three arm swaps share shoulder anchors, and the poison follows the glove. The casting gestures include a charge phase and a vial release. The game interpolates 48 samples per clip.',
'Tracker is a Rare back-row unit. Poison sweep lands at 495 ms. Volley hits all enemies at 840 ms. PoisonAndMark, cooldown and stats are unchanged. Live files are in Riftfall Game/src/client/TrackerArt and PyreShowcase.luau. The previous client snapshot is under Assets/Tracker Dart Frog/Archive/v3-live-2026-12-15.',
row('Game code',link(source+'TrackerArt/init.luau','Renderer'),link(source+'TrackerArt/Motion.luau','Motion'),link(source+'TrackerArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau'),link(source+'Effects.luau')),
group('Packed texture data',source+'TrackerArt','.luau'),
group('Source drawings','Build/src'),group('Build scripts','Build','.js'),
row('Rebuild',link('Start here.txt'),link('Animation/clips.json','Timing'),link('Concepts/Prompt-v4.txt','Design prompt'),link('Art prompts.txt','Production prompts')),
'Reviewed 64 preview frames and checked 1,536 interpolated samples for collar, hair, shoulder and palm overlap, planted feet and a steady idle torso. Both packed textures matched the PNGs. All eight heroes loaded in Studio. Over 320 sampled Studio frames the measured near shoulder and orb alignment error was below 0.001 artboard pixel. Two isolated client battles at 1× and 2× with server requests disabled ended in 24 and 26 turns. All 15 targets and hit delays matched, with 15 Poison applications, 15 Marks and seven hit reactions. The Volley cooldown cycled between 2 and 1. Preview and battle effects cleared. Studio returned to Edit. No publishing or physical phone test.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-109
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-109 Tracker v4

## Decision

Earl approved the [[Models and Textures#Tracker|Tracker v4 design]] based on his reference sheet. Keep the sage hair, glasses, violet eyes, split lab coat and green poison. This supersedes [[D-099 Tracker v3]]. Follow [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

The poison sweep and charged vial Volley use the existing combat events. The green liquid follows the hand while the face, glasses and hair remain attached. The production pack includes the art, rig, animations, code and Studio checks.
`
const line='| D-109 | 2026-12-15 | Earl approved Tracker v4 with the laboratory coat, glasses and green poison. | [[D-109 Tracker v4]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
let tail=md.slice(b).replace('### Tracker v3 · Approved and playable','### Tracker v3 · Archived')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+tail)
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Tracker v4 · Approved'))
