const assert=require('node:assert/strict'),fs=require('fs'),sharp=require('sharp'),z=require('zlib')
;(async()=>{
const dir='pack/Animation/',idle=fs.readFileSync(dir+'Idle/00.png')
let total=0
for(const [clip,data] of Object.entries(require('./pack/Animation/clips.json').clips)){
let margins=1024
for(let f=0;f<data.frames;f++){
let b=fs.readFileSync(dir+clip+'/'+String(f).padStart(2,'0')+'.png')
if(f===0 || f===data.frames-1)console.log(clip,f,'neutral',b.equals(idle))
let {data:p,info:g}=await sharp(b).extractChannel(3).raw().toBuffer({resolveWithObject:true})
assert(g.width===1024&&g.height===1024)
for(let i=0;i<p.length;i++)if(p[i]){let x=i%1024,y=i>>10;margins=Math.min(margins,x,y,1023-x,1023-y)}
total++
}
assert(margins>0)
console.log(clip,'clearance',margins)
}
let atlas=await sharp('pack/Rig/Atlas.png').raw().toBuffer()
const chunks=fs.readdirSync('FrostKnightArt').filter(x=>x.startsWith('Parts')).sort((a,b)=>parseInt(a.slice(5))-parseInt(b.slice(5))).map(f=>fs.readFileSync('FrostKnightArt/'+f,'utf8').split('"')[1])
assert(z.zstdDecompressSync(Buffer.from(chunks.join(''),'base64')).equals(atlas))
console.log('atlas exact',total)
})().catch(e=>{console.error(e.message.slice(0,100));process.exit(1)})


