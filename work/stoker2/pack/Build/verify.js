const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('StokerArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,192)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
let max=0
for(let [i,a] of frames.entries()){
let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l?x+(b[k][l]-x)*j/8:x))
let arm=ps[9],shovel=ps[2],body=ps[6],face=ps[10],smoke=ps[0],boiler=ps[1],flame=ps[8],hair=ps[11]
let collar=project(body,220,24),grip=project(arm,57,90),q=project(shovel,...layers[2].pivot)
let base=project(flame,81,224),vent=project(smoke,52,164),brow=project(face,170,90)
let overlaps=[opacity(face,collar),opacity(body,collar),opacity(shovel,grip),opacity(arm,grip),opacity(flame,base),opacity(shovel,base),opacity(boiler,vent),opacity(smoke,vent),opacity(hair,brow),opacity(face,brow)]
assert(overlaps.every(x=>x>145),'Overlap failure '+i+' '+overlaps.join())
if(i<96)for(let leg of [3,4])assert.deepStrictEqual(a[leg],frames[0][leg])

max=Math.max(max,Math.hypot(q[0]-grip[0],q[1]-grip[1]))
}}
assert(max<.3);console.log('1536 overlap checks, max pivot error',max)
for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('StokerArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('StokerArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync('pack/Stoker-v3-Motion.webp'))sharp('pack/Stoker-v3-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Stoker-v3-Motion.webp',{page:13}).resize(650).toFile('proof.png')})

