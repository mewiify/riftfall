const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-103 Brawler v1.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Brawler v1 · Draft'),b=md.indexOf('## Interface',a)
const match=s.match(/^\| D-102 .*$/m)
if(a<0||b<a||!match||s.includes('D-103')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
const base='Assets/Brawler/v1/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+base+encodeURI(file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Brawler v1 · Approved and playable · 2026-12-15',
'Earl approved the bronze armor and crimson plume design in [[D-103 Brawler v1]] under [[D-095 Guard Art Standard]]. Keep his amber eyes, scar, wrapped forearms, bare knuckles, split cape and worn bronze trim. The top-left pose sets the idle. The lower row guides the three attack variants.',
'![[05 Art and Audio/Assets/Brawler/v1/Brawler-v1-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Brawler/v1/Brawler-v1-Motion.webp|690]]',
row('Review',link('Concepts/Brawler-v1.png','Approved design'),link('Concepts/Reference.png','Original sheet'),link('Concepts/Brawler-v1-Comparison.png','Guard comparison'),link('Brawler-v1-Sheet.png','Sheet'),link('Brawler-v1-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg'),link('Rig-Comparison.png','Playable rig comparison')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Brawler-v1.psd','11-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Face changes','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Spell art','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The upper arm, forearm, shoulders, cape, helmet and plume move independently. Three alternative fist drawings follow the elbow after interpolation. The actor uses 48 poses per clip and keeps his feet planted.',
'Brawler is a Common front-row hero. The client shows Punch above 75% health, Fury above 50% through 75% and Ground slam at 50% or below. They land at 315, 400 and 440 ms respectively at normal speed. The server still applies StrongWhileHurt continuously with no changes to stats or cooldowns.',
row('Game code',link(source+'BrawlerArt/init.luau','Renderer'),link(source+'BrawlerArt/Motion.luau','Motion'),link(source+'BrawlerArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau'),link(source+'Effects.luau')),
group('Packed texture data',source+'BrawlerArt','.luau'),
group('Source drawings','Build/src'),group('Build scripts','Build','.js'),
row('Rebuild',link('Start here.txt'),link('Animation/clips.json','Timing'),link('Concepts/Prompt-v1.txt','Design prompt'),link('Art prompts.txt','Production prompts')),
'Verified 1,920 interpolated samples, 80 preview frames and both packed textures. The local Studio client loaded all seven units. Two isolated 20-turn battles at 1× and 2× verified eight attacks, fourteen hit reactions, correct targets and effect cleanup. The Studio test was stopped after review.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-103
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-103 Brawler v1

## Decision

Earl approved the [[Models and Textures#Brawler|Brawler v1 design]] based on his reference sheet. Preserve the crimson helmet plume, scar, bronze armor and bare fists of the approved drawing. Follow [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

The three attack animations visualize the existing StrongWhileHurt passive. The health thresholds are visual choices only. The production pack includes artwork, animation, sources and Studio checks.
`
const line='| D-103 | 2026-12-15 | Earl approved Brawler v1 based on the supplied reference sheet. | [[D-103 Brawler v1]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
const draft=read("section.md").replace(/^\uFEFF/,'').trim().replace(/\r?\n/g,eol(md))
let tail=md.slice(b)
const duplicate='#'+draft+eol(md)+eol(md)+'## Interface style'
if(tail.includes(duplicate))tail=tail.replace(duplicate,'### Interface style')
if(tail.includes('### Brawler'))throw Error('Unexpected duplicate section')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+tail)
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Brawler v1 · Approved'))
