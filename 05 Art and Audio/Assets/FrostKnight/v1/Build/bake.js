const fs=require("fs"),z=require("zlib"),sharp=require("sharp")
const dir='FrostKnightArt/'
const rig=require('./pack/Rig/layout.json'),P=Object.fromEntries(rig.layers.map(p=>[p.name,p]))
const dataRig=require('./pack/Rig/motion.json')
const art={}
for(const layer of rig.layers)art[layer.name]={...layer,file:'pack/Rig/'+layer.file}
for(const [name,file] of Object.entries(P.Head.swaps))art[name]={...P.Head,name,file:'pack/Rig/'+file}

for(let name of ['Sweep','Ice','Flash','Wall','Halo'])art[name]={name,width:name==='Wall'||name==='Sweep'?540:314,height:name==='Wall'?530:283,file:'pack/Spells/'+name+'.png'}
for(let name of ['FrostStance','GlacierCut','IceArmor'])art[name]={name,width:300,height:300,file:'pack/Icons/'+name+'.png'}
function pack(scale){
 let free=[{x:0,y:0,w:1024,h:1024}],rects={}
 for(let a of Object.values(art).sort((a,b)=>b.width*b.height-a.width*a.height)){
 let w=Math.round(a.width*scale)+6,h=Math.round(a.height*scale)+6
 const box=free.filter(f=>f.w>=w&&f.h>=h).sort((a,b)=>Math.min(a.w-w,a.h-h)-Math.min(b.w-w,b.h-h))[0]
 if(!box)return null
 let {x,y}=box
 rects[a.name]=[x+3,y+3,w-6,h-6]
 const next=[]
 for(let f of free){
 if(f.x>=x+w||f.y>=y+h||f.x+f.w<=x||f.y+f.h<=y){next.push(f);continue}
 if(f.x<x)next.push({...f,w:x-f.x})
 if(f.y<y)next.push({...f,h:y-f.y})
 if(f.x+f.w>x+w)next.push({...f,x:x+w,w:f.x+f.w-x-w})
 if(f.y+f.h>y+h)next.push({...f,y:y+h,h:f.y+f.h-y-h})
 }
 free=next.filter((r,i)=>!next.some((b,j)=>j!==i&&r.x>=b.x&&r.y>=b.y&&r.x+r.w<=b.x+b.w&&r.y+r.h<=b.y+b.h&&(j<i||r.w*r.h<b.w*b.h)))
 }
 return rects
}
async function bake(){
let scale=.65,rects
while(!(rects=pack(scale))){scale-=.005}
console.log(scale,rects)
let layers=[]
for(const [name,[left,top,width,height]] of Object.entries(rects)){
 const input=await sharp(art[name].file).resize(width,height,{fit:'fill'}).png().toBuffer()
 layers.push({left,top,input})
}
const data=await sharp({create:{width:1024,height:1024,channels:4,background:'#00000000'}}).composite(layers).raw().toBuffer()
await sharp(data,{raw:{width:1024,height:1024,channels:4}}).png().toFile('pack/Rig/Atlas.png')
const chunks=z.zstdCompressSync(data,{params:{[z.constants.ZSTD_c_compressionLevel]:13}}).toString('base64').match(/.{1,125000}/g)
chunks.forEach((chunk,i)=>fs.writeFileSync(dir+'Parts'+(i+1)+'.luau','return "'+chunk+'"\n'))
let output='-- Frame data in 1440px artboard coordinates. Each layer stores name, center, size and rotation.\nreturn {\n\tregions = {\n'
for(const [name,rect] of Object.entries(rects))output+='\t\t["'+name+'"] = {'+rect.join(', ')+'},\n'
output+='\t},\n'
for(const mode of Object.keys(dataRig.motion)){
 output+='\t'+mode+' = {\n'
 for(let pose of dataRig.motion[mode]){
 const frames=pose.map(([name,x,y,w,h,r])=>[name,...[720+(x-805)*.826,1304+(y-1337)*.826,w*.826,h*.826,r].map(v=>Math.round(v*100)/100)])
 if(frames.length!==rig.layers.length+5||!Number.isFinite(frames[0][1]))throw Error('bad coordinates')
 output+='\t\t{'+frames.map(r=>'{'+r.map(n=>JSON.stringify(n)).join(',')+'}').join(',')+'},\n'
 }
 output+='\t},\n'
}
fs.writeFileSync(dir+'Motion.luau',output+'}\n')
fs.writeFileSync(dir+'Index.luau','return { Parts = '+chunks.length+' }\n')
}
bake()
