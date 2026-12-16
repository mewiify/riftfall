const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let p of layers)if(p.pivots)for(let [n,f] of Object.entries(p.swaps))imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/'+f))
for(let n of ['Smile','Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('TrackerArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,192)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
let max=0
for(let [i,a] of frames.entries()){
let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l===0||((k===11||k===13)&&p[0]!==b[k][0])?x:l===5?x+((b[k][l]-x+540)%360-180)*j/8:x+(b[k][l]-x)*j/8))
let body=ps[6],face=ps[9],hair=ps[10],back=ps[5],far=ps[11],palm=ps[13],orb=ps[12]
let collar=project(body,166,25),mount=project(face,151,90)
const pixels=[opacity(face,collar),opacity(body,collar),opacity(hair,mount),opacity(face,mount),opacity(back,mount)]
function join(parent,child,x,y,u,v){
 let q=project(parent,x,y),r=project(child,u,v)
 child[1]+=q[0]-r[0];child[2]+=q[1]-r[1]
 const end=project(child,u,v)
 max=Math.max(max,Math.hypot(end[0]-q[0],end[1]-q[1]))
 pixels.push(opacity(parent,q),opacity(child,q))
}
join(body,far,267,122,...(layers[9].pivots[far[0]]||layers[9].pivot))
join(body,palm,65,117,...(layers[11].pivots[palm[0]]||layers[11].pivot))
if(palm[0]==='Palm'&&orb[3]>.5)join(palm,orb,89,95,145,275)
assert(pixels.every(x=>x>125),'Overlap failure '+i+' '+pixels.join())
for(let leg of [3,4])assert.deepStrictEqual(a[leg],frames[0][leg])
}}
assert(max<.0001);console.log('1536 overlap checks, max pivot error',max)

for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('TrackerArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('TrackerArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync('pack/Tracker-v4-Motion.webp'))sharp('pack/Tracker-v4-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Tracker-v4-Motion.webp',{page:13}).resize(650).toFile('proof.png')})








