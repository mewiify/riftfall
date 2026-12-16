const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-101 Herbalist v1.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Herbalist v1 · Draft'),b=md.indexOf('## Interface',a)
const match=s.match(/^\| D-100 .*$/m)
if(a<0||b<a||!match||s.includes('D-101')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
const base='Assets/Herbalist/v1/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+base+encodeURI(file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Herbalist v1 · Approved and playable · 2026-12-15',
'Earl approved the design in [[D-101 Herbalist v1]] under [[D-095 Guard Art Standard]]. Her round glasses, dark ponytail and olive bow, high collar and green flask follow the upper-left drawing in the supplied sheet. The lower row guides the windup, open-handed cast and four-flask ritual.',
'![[05 Art and Audio/Assets/Herbalist/v1/Herbalist-v1-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Herbalist/v1/Herbalist-v1-Motion.webp|690]]',
row('Review',link('Concepts/Herbalist-v1.png','Approved design'),link('Concepts/Reference.png','Original sheet'),link('Concepts/Herbalist-v1-Comparison.png','Guard comparison'),link('Herbalist-v1-Sheet.png','Sheet'),link('Herbalist-v1-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Herbalist-v1.psd','9-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Face changes','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Spell art','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The flask and gripping fingers are a single piece. The entire arm swaps at the shoulder. Glasses stay on each expression. Both hair layers follow the head. The idle torso and boots stay planted. The game interpolates 48 poses per clip.',
'Herbalist remains a Common back-row unit. Dew strike names the normal attack in the preview. The projectile hits after 515 ms at standard speed. The Regen preview shows her ritual. BattleUI displays ivy and a sprout on the actual regenGain recipient. The passive and combat rules are unchanged.',
row('Game code',link(source+'HerbalistArt/init.luau','Renderer'),link(source+'HerbalistArt/Motion.luau','Motion'),link(source+'HerbalistArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau'),link(source+'Effects.luau')),
group('Packed texture data',source+'HerbalistArt','.luau'),
group('Source drawings','Build/src'),group('Build scripts','Build','.js'),
row('Rebuild',link('Start here.txt'),link('Animation/clips.json','Timing'),link('Concepts/Prompt-v1.txt','Design prompt'),link('Art prompts.txt','Production prompts')),
'Checked 1,536 samples for layer contact and verified both atlas decodes. In three isolated Studio battles, all 18 attack targets and 18 Regen recipients matched the engine, including self Regen and a switch between injured allies. The running Play session used temporary test modules. Start a new session after Rojo sync to see the installed version.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-101
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-101 Herbalist v1

## Decision

Earl approved the [[Models and Textures#Herbalist|Herbalist v1 design]] based on his reference sheet. Preserve the round glasses, olive bow and streaks, stern blue eyes, dark split cloak, green flask and belt vials. Apply [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

The layered character and expression swaps are available alongside the approved drawing. The attack and automatic Regen effects use the existing battle events. The four-flask ritual can be reviewed separately in Studio. All art, animation and source files are in the shared inventory.
`
const line='| D-101 | 2026-12-15 | Earl approved Herbalist v1 based on the supplied reference sheet. | [[D-101 Herbalist v1]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+md.slice(b))
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Herbalist v1 · Approved'))
