const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-113 Alchemist v1.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Alchemist v1 · Draft'),b=md.indexOf('## Interface',a)
const match=s.match(/^\| D-112 .*$/m)
if(a<0||b<a||!match||s.includes('D-113')||fs.existsSync(entry)||md.slice(a,b).trim().replaceAll('\r','')!==read('section.md').slice(read('section.md').indexOf('### Alchemist v1')).replace(/^\uFEFF/,'').trim().replaceAll('\r',''))throw Error('Review latest decision log or catalog')
const base='Assets/Alchemist/v1/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+encodeURI(base+file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Alchemist v1 · Approved and playable · 2026-12-15',
'Earl approved [[D-113 Alchemist v1]] under [[D-095 Guard Art Standard]]. Alchemist wears oval glasses, long silver-lavender curls and a plum coat with gold trim. The raised violet flask and low ruby flask frame three smaller belt vials. At 110 px tall, both the rig and the approved design measure 90 px wide.',
'![[05 Art and Audio/Assets/Alchemist/v1/Alchemist-v1-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Alchemist/v1/Alchemist-v1-Motion.webp|800]]',
row('Review',link('Concepts/Alchemist-v1.png','Approved design'),link('Concepts/Reference-v1.png','Original sheet'),link('Concepts/Alchemist-v1-Comparison.png','Guard comparison'),link('Alchemist-v1-Sheet.png','Sheet'),link('Alchemist-v1-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg'),link('Rig-Comparison.png','Playable rig comparison')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Alchemist-v1.psd','13-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Faces','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Spell art','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The two long locks and coat panels swing independently. Each resting arm carries its own flask. Catalyst replaces both arms at the shoulders so the flasks can levitate above the violet seal. Only allies who regain HP show the rose star. Normal attacks land at 475 ms, Catalyst at 440 ms and Toxic Cloud at 650 ms. The boots and idle torso stay fixed. The existing Legendary back-row kit is unchanged.',
'Live files are in Riftfall Game/src/client/AlchemistArt, HubUI.client.luau, BattleUI.client.luau and PyreShowcase.luau.',
row('Game code',link(source+'AlchemistArt/init.luau','Renderer'),link(source+'AlchemistArt/Motion.luau','Motion'),link(source+'AlchemistArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau')),
row('Production',link('Start here.txt','Handoff and checks'),link('Art prompts.txt','Prompts'),link('Build/src/','Drawings'),link('Build/','Build scripts'),link('Animation/clips.json','Timing'),link(source,'Dated code snapshot')),
'Checked 80 frames, 1,920 interpolated samples and both packed textures. All ten units loaded in the Studio client. Across 163 samples, shoulder error stayed below 0.001 artboard pixel. Two isolated 58-turn battles at 1× and 2× each passed 18 damage cues and two positive heal checks. Both spells recovered from interruptions. No publishing or physical phone test.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-113
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-113 Alchemist v1

## Decision

Earl approved the [[Models and Textures#Alchemist|Alchemist v1 design]] with silver-lavender hair, wire glasses, a gold-trimmed plum coat and twin potions. Follow [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

The 13-layer resting rig includes separate long curls, coat panels, and arms holding the violet and ruby flasks. Four alternate expressions retain her spectacles. Catalyst uses casting hands and floating bottles. Toxic Cloud raises the ruby flask. Alchemist keeps her existing Legendary back-row role and combat kit. The production folder contains the illustrations, editable rig, previews, code and checks.
`
const line='| D-113 | 2026-12-15 | Earl approved Alchemist v1 with silver-lavender curls, glasses and twin flasks. | [[D-113 Alchemist v1]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+md.slice(b))
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Alchemist v1 · Approved'))




