const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
for(let n of ['Point','Reach'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Parts/'+n+'.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('TrackerArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,192)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
const rimSamples=[]
for(let x=286;x<=644;x+=2){
let last=0
for(let y=171;y<328;y++){
const n=(y*imgs.Hood.width+x)*4,d=imgs.Hood.data
if(d[n+1]>104&&d[n+2]<100&&d[n]>120)last=y
}
assert(last>175)
rimSamples.push([x,last-3])
}
assert(layers[12].name==='Hood-rim' && layers[13].name==='Side-locks')
let maxRimDrift=0,max=0
for(let [i,a] of frames.entries()){
for(let leg of [1,2])assert.deepStrictEqual(a[leg],frames[0][leg]);let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l?x+(b[k][l]-x)*j/8:x))
let arm=ps[3],flute=ps[4],fingers=ps[5],hood=ps[8],body=ps[9],face=ps[10],hair=ps[11]
let collar=project(body,236,35),grip=project(arm,38,105),q=project(flute,...layers[4].pivot),finger=project(fingers,38,76),brow=project(face,174,65)
const rim=ps[12],tips=ps[13]
for(let [x,y] of rimSamples){
let point=project(hood,x,y),over=project(rim,x-151,y-125)
assert(opacity(rim,point)>220,'rim gap '+i+' '+x)
maxRimDrift=Math.max(maxRimDrift,Math.hypot(point[0]-over[0],point[1]-over[1]))
}
for(let [x,y] of [[110,148],[528,176]]){
let a=project(hair,x,y),b=project(tips,x-54,y-78)
assert(Math.hypot(a[0]-b[0],a[1]-b[1])<.2,'temple drift')
}
let checks=[opacity(hood,collar),opacity(body,collar),opacity(hood,brow),opacity(face,brow),opacity(hair,brow),opacity(flute,grip),opacity(arm,grip),opacity(fingers,grip),opacity(hood,project(face,222,365))]
assert(checks.every(x=>x>120),'Overlap failure '+i+' '+checks.join())
max=Math.max(max,Math.hypot(q[0]-grip[0],q[1]-grip[1]),Math.hypot(finger[0]-grip[0],finger[1]-grip[1]))
}}
assert(maxRimDrift<.2);console.log('Rim samples',1536*rimSamples.length,'drift',maxRimDrift);assert(max<1);console.log('1536 overlap checks, max pivot error',max)
for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('TrackerArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('TrackerArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync("pack/Tracker-v3-Motion.webp"))sharp('pack/Tracker-v3-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Tracker-v3-Motion.webp',{page:13}).resize(650).toFile('proof.png')})


