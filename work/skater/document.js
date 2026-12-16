const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-104 Skater v1.md')
const read=f=>fs.readFileSync(f,'utf8'),md=read(catalog),s=read(log)
const a=md.indexOf('### Skater v1 · Draft'),b=md.indexOf('## Interface',a)
const match=s.match(/^\| D-103 .*$/m)
if(a<0||b<a||!match||s.includes('D-104')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
const base='Assets/Skater/v1/',source='Source 2026-12-15/'
let count=0
function link(file,title=p.parse(file).name){if(!fs.existsSync(p.join(art,base,file)))throw Error(file)
count++
return '['+title+']('+base+encodeURI(file)+')'}
const row=(title,...list)=>'**'+title+'** · '+list.join(' · ')
const group=(title,dir,ext='')=>row(title,...fs.readdirSync(p.join(art,base,dir)).filter(f=>f.endsWith(ext)).map(f=>link(dir+'/'+f)))
const section=[
'### Skater v1 · Approved and playable · 2026-12-15',
'Earl approved the Skater design in [[D-104 Skater v1]] under [[D-095 Guard Art Standard]]. The raised ivory mask, copper curls, navy cowl, striped pads and taped hockey stick follow the standing pose on the left of the original sheet. The two lower poses guide the sweep and glide.',
'![[05 Art and Audio/Assets/Skater/v1/Skater-v1-Sheet.png|900]]',
'![[05 Art and Audio/Assets/Skater/v1/Skater-v1-Motion.webp|690]]',
row('Review',link('Concepts/Skater-v1.png','Approved design'),link('Concepts/Reference.png','Original sheet'),link('Concepts/Skater-v1-Comparison.png','Guard comparison'),link('Skater-v1-Sheet.png','Sheet'),link('Skater-v1-Motion.webp','Animation'),link('Studio.jpg'),link('Battle.jpg'),link('Rig-Comparison.png','Playable rig comparison')),
row('Rig',link('Rig/Assembled.png','Assembly'),link('Rig/Skater-v1.psd','10-layer PSD'),link('Rig/layout.json','Pivots and swaps'),link('Rig/Atlas.png'),link('Rig/Icons.png')),
group('Parts','Rig/Parts'),group('Face changes','Rig/Faces'),group('Portraits','Portraits'),group('Illustrated poses','Poses'),group('Spell art','Spells'),group('Sprite sheets','Animation','png'),group('Clips','Animation','webp'),
'The goalie mask and fringe stay aligned with the face. The blocker holds the stick and the second arm reaches a point on the shaft during the sweep. Both contacts are aligned after interpolation. The glide uses the open-handed pose. The actor interpolates 48 poses per clip.',
'Skater is a Common back-row unit. Stick sweep lands at 515 ms and Ice glide at 550 ms at normal speed. The client uses the glide against a target already Chilled. A snowflake appears only when the engine reports chillApplied. The existing ChillOnAttack passive and game balance are unchanged.',
row('Game code',link(source+'SkaterArt/init.luau','Renderer'),link(source+'SkaterArt/Motion.luau','Motion'),link(source+'SkaterArt/Index.luau','Texture index'),link(source+'HubUI.client.luau','Hub'),link(source+'BattleUI.client.luau','Battle'),link(source+'PyreShowcase.luau','Showcase'),link(source+'HeroData.luau'),link(source+'BattleEngine.luau'),link(source+'Effects.luau')),
group('Packed texture data',source+'SkaterArt','.luau'),
group('Source drawings','Build/src'),group('Build scripts','Build','.js'),
row('Rebuild',link('Start here.txt'),link('Animation/clips.json','Timing'),link('Concepts/Prompt-v1.txt','Design prompt'),link('Art prompts.txt','Production prompts')),
'Verified 1,536 interpolated samples, 64 preview frames and both packed textures. All eight units loaded in Studio. In two isolated client battles the ten attacks and nine Chill effects matched the combat events, including a finishing hit with no Chill. The test session ended after cleanup.'
].join('\n\n')+'\n\n'
const note=`---
type: decision
id: D-104
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-104 Skater v1

## Decision

Earl approved the [[Models and Textures#Skater|Skater v1 design]] based on his reference sheet. Preserve the raised goalie mask, copper curls, navy and ivory pads, blocker, mitt and taped stick. Follow [[D-095 Guard Art Standard]] and [[Unit Art Workflow]].

## Implementation

The two attack animations visualize the existing ChillOnAttack passive. The game uses the ice glide on a target already Chilled. The production pack includes the art, rig, animations, code and Studio checks.
`
const line='| D-104 | 2026-12-15 | Earl approved Skater v1 based on the supplied reference sheet. | [[D-104 Skater v1]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
const draft=read("section.md").replace(/^\uFEFF/,'').trim().replace(/\r?\n/g,eol(md))
let tail=md.slice(b)
if(tail.includes('### Skater'))throw Error('Unexpected duplicate section')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+tail)
console.log(count,'links verified',read(log).includes(line),read(catalog).includes('### Skater v1 · Approved'))
