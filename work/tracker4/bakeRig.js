const fs=require("fs"),z=require("zlib"),sharp=require("sharp")
const dir='TrackerArt/'
const rig=require('./pack/Rig/layout.json'),P=Object.fromEntries(rig.layers.map(p=>[p.name,p]))
const source=fs.readFileSync('animate.js','utf8')
const drawSource=source.slice(source.indexOf('function draw('),source.indexOf('async function main')).replace('const c=createCanvas(1440,1440),ctx=c.getContext(\'2d\');ctx.imageSmoothingQuality=\'high\'','const ctx=scene()').replace("return c.toBuffer('image/png')",'return ctx.result')
const {createCanvas}=require('@napi-rs/canvas')
const D=Math.PI/180,pi=Math.PI,sin=Math.sin,trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
const art={}
for(const layer of rig.layers)art[layer.name]={...layer,file:'pack/Rig/'+layer.file}
for(const [name,file] of Object.entries(P.Head.swaps))art[name]={...P.Head,name,file:'pack/Rig/'+file}

for(let p of rig.layers)if(p.pivots)for(let [name,f] of Object.entries(p.swaps)){
 let file='pack/Rig/'+f,b=fs.readFileSync(file)
 art[name]={name,file,width:b.readUInt32BE(16),height:b.readUInt32BE(20)}
}
for(let [n,f] of Object.entries(rig.effects)){
 let path='pack/Rig/'+f,b=fs.readFileSync(path)
 art[n]={name:n,width:n==="Vial"?180:500,height:Math.round((n==="Vial"?180:500)*b.readUInt32BE(20)/b.readUInt32BE(16)),file:path}
}
function scene(){
 const ctx=createCanvas(2,2).getContext('2d')
 ctx.result=[]
 ctx.drawImage=(asset,x,y,w=asset.width,h=asset.height)=>{
 let t=ctx.getTransform(),point=t.transformPoint({x:x+w/2,y:y+h/2}),scale=Math.hypot(t.a,t.b)
 ctx.result.push([asset.name,point.x,point.y,w*scale,h*scale,Math.atan2(t.b,t.a)/D].map(n=>typeof n==='string'?n:Math.round(n*100)/100))
 }
 return ctx
}
const draw=eval('('+drawSource+')')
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
for(const mode of ['Idle','Attack','Ability','Hit']){
 output+='\t'+mode+' = {\n'
 for(let i=0;i<48;i++){
 const frames=draw(mode,i/3)
 if(frames.length<9||!Number.isFinite(frames[0][1]))throw Error('bad coordinates')
 output+='\t\t{'+frames.map(r=>'{'+r.map(n=>JSON.stringify(n)).join(',')+'}').join(',')+'},\n'
 }
 output+='\t},\n'
}
fs.writeFileSync(dir+'Motion.luau',output+'}\n')
fs.writeFileSync(dir+'Index.luau','return { Parts = '+chunks.length+', Icons = 4 }\n')
}
bake()
