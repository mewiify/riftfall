const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-111 Sniper v1.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Sniper v1 · Draft'),b=md.indexOf('## Interface',a)
const match=s.match(/^\| D-110 .*$/m)
if(a<0||b<a||!match||s.includes('D-111')||fs.existsSync(entry)||md.slice(a,b).trim().replaceAll('\r','')!==read('section.md').slice(read('section.md').indexOf('### Sniper v1')).replace(/^\uFEFF/,'').trim().replaceAll('\r',''))throw Error('Review latest decision log or catalog')
const base='Assets/Sniper/v1/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+encodeURI(base+file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Sniper v1 · Approved and playable · 2026-12-15',
'Earl approved [[D-111 Sniper v1]] under [[D-095 Guard Art Standard]]. Sniper wears a blue visor and dark scarf. A snowy owl perches on the white fur collar of his split winter cloak. At 110 px tall the assembled rig is 101 px wide, compared with 106 px for the approved illustration.',
'![[05 Art and Audio/Assets/Sniper/v1/Sniper-v1-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Sniper/v1/Sniper-v1-Motion.webp|800]]',
row('Review',link('Concepts/Sniper-v1.png','Approved design'),link('Concepts/Reference-v1.png','Original sheet'),link('Concepts/Sniper-v1-Comparison.png','Guard comparison'),link('Sniper-v1-Sheet.png','Sheet'),link('Sniper-v1-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg'),link('Rig-Comparison.png','Playable rig comparison')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Sniper-v1.psd','12-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Faces','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Spell art','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The owl and two coat panels move independently. The visor follows the face. Both sleeves stay attached to the shared glove layer through transitions. The boots and idle torso remain planted. Normal attacks land at 475 ms, Line Up at 600 ms and Long Shot at 810 ms. The Epic back-row kit and combat rules remain unchanged.',
'Live files are in Riftfall Game/src/client/SniperArt, HubUI.client.luau, BattleUI.client.luau and PyreShowcase.luau.',
row('Game code',link(source+'SniperArt/init.luau','Renderer'),link(source+'SniperArt/Motion.luau','Motion'),link(source+'SniperArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau')),
row('Production',link('Start here.txt','Handoff and checks'),link('Art prompts.txt','Prompts'),link('Build/src/','Drawings'),link('Build/','Build scripts'),link('Animation/clips.json','Timing'),link(source,'Dated code snapshot')),
'Reviewed 80 frames and 1,920 interpolated samples. All nine heroes loaded together in the Studio client. Wrist alignment stayed within 0.001 artboard pixel across 154 samples. Two isolated 25-turn battles at 1× and 2× each passed seven target and delay checks. Hit interrupted Long Shot and recovered at both speeds. See the handoff for details on image memory and verification. No publishing or physical phone test.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-111
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-111 Sniper v1

## Decision

Earl approved the [[Models and Textures#Sniper|Sniper v1 design]] with the snowy owl, sapphire visor and split winter cloak. Follow [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

The 12-layer rig includes a perched owl, separate coat panels and four face changes. Line Up uses the blue ring and Long Shot summons the spirit owl. Sniper retains his existing Epic back-row role and combat kit. The production folder includes the art, editable rig, previews, sources and tests.
`
const line='| D-111 | 2026-12-15 | Earl approved Sniper v1 with a snowy owl and sapphire visor. | [[D-111 Sniper v1]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+md.slice(b))
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Sniper v1 · Approved'))


