const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Smile','Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
for(let n of ['Grip','Reach'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Parts/'+n+'.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('SkaterArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,192)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
let max=0,grips=0
for(let [i,a] of frames.entries()){
let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l&&!(k>=8&&k<=10&&(a[k][0]!==b[k][0]||(a[k][3]===0)!==(b[k][3]===0)))?x+(b[k][l]-x)*j/8:x))
let body=ps[4],face=ps[5],rear=ps[1],hair=ps[6],mask=ps[7],stick=ps[8],arm=ps[10],far=ps[9]
let collar=project(body,240,26),brow=project(face,96,83),crown=project(mask,215,128)
let check=[]
function contact(p,q,xy){check.push(opacity(p,xy),opacity(q,xy))}
contact(body,face,collar);contact(face,hair,brow);contact(hair,mask,crown);contact(rear,mask,crown)
if(stick[3]){
function lock(p,pt,q,qt){
let anchor=project(q,...qt),a=project(p,...pt)
p[1]+=anchor[0]-a[0];p[2]+=anchor[1]-a[1]
let r=project(p,...pt)
max=Math.max(max,Math.hypot(r[0]-anchor[0],r[1]-anchor[1]))
contact(p,q,anchor)
}
lock(stick,[274,323],arm,[148,293])
if(far[0]==='Grip'){lock(far,[317,186],stick,[468,563]);grips++}
}
if(i<96||i>=144)for(let leg of [2,3])assert.deepStrictEqual(a[leg],frames[0][leg])
assert(check.every(x=>x>130),'contact '+i+' '+check.join(','))
}}
assert(max<.0001&&grips>0)
console.log('1536 samples, double grip checks',grips,'max error',max)
for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('SkaterArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('SkaterArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync('pack/Skater-v1-Motion.webp'))sharp('pack/Skater-v1-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Skater-v1-Motion.webp',{page:13}).resize(650).toFile('proof.png')})









