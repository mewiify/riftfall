const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Smile','Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('StokerArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,240)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
let max=0
for(let [i,a] of frames.entries()){
let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l===0?x:l===5?x+((b[k][l]-x+540)%360-180)*j/8:x+(b[k][l]-x)*j/8))
let arm=ps[13],body=ps[7],face=ps[11],hair=ps[12],back=ps[10],hammer=ps[9],far=ps[6]
let collar=project(body,253,28),mount=project(face,138,100),joint=project(arm,73,73),shoulder=project(arm,239,147),right=project(far,45,68)
const pt=project(hammer,288,342)
hammer[1]+=joint[0]-pt[0];hammer[2]+=joint[1]-pt[1]
const pixels=[opacity(face,collar),opacity(body,collar),opacity(hair,mount),opacity(face,mount),opacity(back,mount),opacity(arm,joint),opacity(hammer,joint),opacity(arm,shoulder),opacity(body,shoulder),opacity(far,right),opacity(body,right)]
assert(pixels.every(x=>x>125),'Overlap failure '+i+' '+pixels.join())
for(let leg of [3,4,5])assert.deepStrictEqual(a[leg],frames[0][leg])
let grip=project(hammer,288,342)
max=Math.max(max,Math.hypot(joint[0]-grip[0],joint[1]-grip[1]))
}}
assert(max<.0001);console.log('1920 overlap checks, max pivot error',max)

for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('StokerArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('StokerArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync('pack/Stoker-v4-Motion.webp'))sharp('pack/Stoker-v4-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Stoker-v4-Motion.webp',{page:13}).resize(650).toFile('proof.png')})








