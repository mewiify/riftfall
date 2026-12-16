const fs=require("fs"),path=require("path")
const root=process.argv[2],file=path.join(root,'Models and Textures.md'),get=()=>fs.readFileSync(file,'utf8')
let md=get(),start=md.indexOf('### Stoker v4 · Approved and playable'),end=md.indexOf('### Stoker v3 · Archived',start)
if(start<0||end<start||md.includes("Assets/Stoker/v4.1/"))throw Error('check catalog')
const block=md.slice(start,end)
let s=block.replaceAll('Assets/Stoker/v4/','Assets/Stoker/v4.1/').replace('### Stoker v4 · Approved and playable','### Stoker v4 · Updated playable proportions')
s=s.replace(/!\[\[05 Art and Audio\/Assets\/Stoker\/v4.1\/Stoker-v4-Sheet/,'The v4.1 rig keeps the same height and ground anchor. At 110 px tall the resting silhouette including the hammer and furnace is 83 px wide, down from 94 px. Guard measures 79 px and Pyre 89 px at the same height. Stoker has a closer stance, narrower apron and shoulders, and a shorter hammer. See the [previous rig](Assets/Stoker/v4/Rig/Assembled.png) and [previous source](Assets/Stoker/v4/Source%202026-12-15/StokerArt/init.luau).\n\n![[05 Art and Audio/Assets/Stoker/v4.1/Rig-Comparison.png|900]]\n\n![[05 Art and Audio/Assets/Stoker/v4.1/Stoker-v4-Sheet')
s=s.replace(/Verified 1,920[^\n]*/,process.argv[3])
let n=0
for(let m of s.matchAll(/\]\((Assets\/Stoker\/[^)]+)\)/g)){if(!fs.existsSync(path.join(root,decodeURI(m[1]))))throw Error(m[1]);n++}
if(get()!==md)throw Error('concurrent edit')
fs.writeFileSync(file,md.slice(0,start)+s.replace(/\r?\n/g,md.includes('\r\n')?'\r\n':'\n')+md.slice(end))
console.log(n,'links checked')
