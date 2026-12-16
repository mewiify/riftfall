const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Smile','Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
for(let n of ['Raise','Punch','SlamFist'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Parts/'+n+'.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('BrawlerArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,240)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
let max=0
for(let [i,a] of frames.entries()){
let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l&&!(k===12&&a[k][0]!==b[k][0])?x+(b[k][l]-x)*j/8:x))
let arm=ps[12],body=ps[7],face=ps[11],plume=ps[10],upper=ps[8],pad=ps[9],far=ps[5],cap=ps[6]
let collar=project(body,334,34),mount=project(plume,370,152),joint=project(upper,56,202),shoulder=project(upper,83,60),right=project(far,61,58)
const anchor=layers[10].pivots[arm[0]]||layers[10].pivot,pt=project(arm,...anchor);arm[1]+=joint[0]-pt[0];arm[2]+=joint[1]-pt[1]
const pixels=[opacity(face,collar),opacity(body,collar),opacity(plume,mount),opacity(face,mount),opacity(arm,joint),opacity(upper,joint),opacity(upper,shoulder),opacity(pad,shoulder),opacity(far,right),opacity(cap,right)]
assert(pixels.every(x=>x>125),'Overlap failure '+i+' '+pixels.join())
for(let leg of [3,4])assert.deepStrictEqual(a[leg],frames[0][leg])
const local=layers[10].pivots[arm[0]]||layers[10].pivot
{
let grip=project(arm,...local)
max=Math.max(max,Math.hypot(joint[0]-grip[0],joint[1]-grip[1]))
}
}}
assert(max<.0001);console.log('1920 overlap checks, max pivot error',max)

for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('BrawlerArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('BrawlerArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync('pack/Brawler-v1-Motion.webp'))sharp('pack/Brawler-v1-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Brawler-v1-Motion.webp',{page:13}).resize(650).toFile('proof.png')})








