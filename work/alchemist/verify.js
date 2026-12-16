const fs=require('fs'),assert=require('assert'),{PNG}=require('pngjs'),sharp=require('sharp'),z=require('zlib')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let p of Object.values(require('./pack/Rig/layout.json').extra))imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Cast','Hit','Blink','Smile'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
let frames=fs.readFileSync('AlchemistArt/Motion.luau','utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))
assert.equal(frames.length,240)
for(const frame of frames.slice(0,48))assert.deepStrictEqual(frame.find(p=>p[0]==='Costume'),frames[0].find(p=>p[0]==='Costume'),'Idle torso must stay fixed')
let max=0,minOverlap=1000
for(let [i,a] of frames.entries()){
for(let leg of [2,3])assert.deepStrictEqual(a[leg],frames[0][leg]);let b=frames[i%48===47?0:i+1]
for(let j=0;j<8;j++){
let ps=a.map((p,k)=>p.map((x,l)=>l?x+(b[k][l]-x)*j/8:x))
let body=ps[6],face=ps[8]
let collar=project(body,201,55),crown=project(face,110,91)
let checks=[opacity(face,collar),opacity(body,collar),opacity(ps[7],crown),opacity(ps[9],crown)]
let open=a[11][0]==='CastFar'
assert.equal(open,a[12][0]==='CastNear')
assert.equal(open,a[13][3]>1)
assert.equal(open,a[14][3]>1)
for(let [ind,x,y,u,v] of open?[[11,252,52,356,137],[12,62,55,131,105]]:[[11,45,49,356,137],[12,263,81,131,105]]){
 let arm=a[ind][0]===b[ind][0]?ps[ind]:a[ind],joint=project(arm,x,y),q=project(body,u,v)
 max=Math.max(max,Math.hypot(q[0]-joint[0],q[1]-joint[1]))
 let overlap=0
 for(let i=-50;i<=50;i+=5)for(let j=-50;j<=50;j+=5){let p=[q[0]+i,q[1]+j];if(opacity(arm,p)>125&&opacity(body,p)>125)overlap++}
 minOverlap=Math.min(minOverlap,overlap)
 checks.push(opacity(arm,joint),overlap>0?255:0)
}
assert(checks.every(x=>x>125),'Overlap failure '+i+' '+checks.join())
}}
console.log({minOverlap,max});assert(max<4,'unconstrained drift '+max);console.log('1920 overlap checks, max shoulder drift before runtime correction',max)
for(let [name,path] of [['Parts','Atlas'],['Icons','Icons']]){
let list=[]
for(let i=1;fs.existsSync('AlchemistArt/'+name+i+'.luau');i++)list.push(JSON.parse(fs.readFileSync('AlchemistArt/'+name+i+'.luau','utf8').slice(7)))
assert(z.zstdDecompressSync(Buffer.from(list.join(''),'base64')).equals(PNG.sync.read(fs.readFileSync('pack/Rig/'+path+'.png')).data))
}
if(fs.existsSync("pack/Alchemist-v1-Motion.webp"))sharp('pack/Alchemist-v1-Motion.webp',{animated:true}).metadata().then(m=>{assert.equal(m.delay.reduce((a,b)=>a+b),2400);return sharp('pack/Alchemist-v1-Motion.webp',{page:13}).resize(650).toFile('proof.png')})




