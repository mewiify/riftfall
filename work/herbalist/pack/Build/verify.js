const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Startled','Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
imgs.Throw=PNG.sync.read(fs.readFileSync('pack/Rig/Parts/Throw.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('HerbalistArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,192)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
let max=0
for(let [i,a] of frames.entries()){
let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l?x+(b[k][l]-x)*j/8:x))
let arm=ps[6],body=ps[5],face=ps[7],hair=ps[8],rear=ps[3]
let collar=project(body,254,23),brow=project(face,138,100),shoulder=project(body,153,130),side=project(body,418,116)
let overlaps=[opacity(face,collar),opacity(body,collar),opacity(hair,brow),opacity(face,brow),opacity(rear,brow),opacity(arm,shoulder),opacity(body,shoulder),opacity(ps[4],side),opacity(body,side)]
assert(overlaps.every(x=>x>145),'Overlap failure '+i+' '+overlaps.join())
if(i<144)for(let leg of [1,2])assert.deepStrictEqual(a[leg],frames[0][leg])
if(a[6][0]===b[6][0]){
let grip=project(arm,...(arm[0]==='Throw'?[310,70]:[210,73]))
let q=project(body,155,126)
max=Math.max(max,Math.hypot(q[0]-grip[0],q[1]-grip[1]))
}
}}
assert(max<.3);console.log('1536 overlap checks, max pivot error',max)
for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('HerbalistArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('HerbalistArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync('pack/Herbalist-v1-Motion.webp'))sharp('pack/Herbalist-v1-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Herbalist-v1-Motion.webp',{page:13}).resize(650).toFile('proof.png')})



