const fs=require('fs'),{PNG}=require('pngjs')
const layers=require('./pack/Rig/layout.json').layers,imgs={}
for(let p of layers)imgs[p.name]=PNG.sync.read(fs.readFileSync('pack/Rig/'+p.file))
for(let n of ['Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
function read(path){return fs.readFileSync(path,'utf8').split('\n').filter(s=>s.trim().startsWith('{{')).map(s=>JSON.parse(s.trim().slice(0,-1).replaceAll('{','[').replaceAll('}',']')))}
function rot(x,y,d){let r=d*Math.PI/180;return [x*Math.cos(r)-y*Math.sin(r),x*Math.sin(r)+y*Math.cos(r)]}
function project(p,x,y){let im=imgs[p[0]], [u,v]=rot((x/im.width-.5)*p[3],(y/im.height-.5)*p[4],p[5]);return [u+p[1],v+p[2]]}
function opacity(p,xy){let im=imgs[p[0]],[x,y]=rot(xy[0]-p[1],xy[1]-p[2],-p[5]);return im.data[4*(Math.floor((y/p[4]+.5)*im.height)*im.width+Math.floor((x/p[3]+.5)*im.width))+3]}
const frames=read('TrackerArt/Motion.luau')
let n=0,max=0
for(let [i,a] of frames.entries()){
let b=frames[i%16===15?0:i+1]
for(let j=0;j<8;j++){
let poses=a.map((p,k)=>p.map((x,l)=>l?x+(b[k][l]-x)*j/8:x))
let arm=poses[3],pole=poses[4],hand=poses[5],body=poses[9],face=poses[10]
let collar=project(body,201,12),grip=project(arm,53,136)
if(opacity(face,collar)<170||opacity(body,collar)<170||opacity(pole,grip)<170||opacity(arm,grip)<170) throw Error(i+' '+j+' '+[opacity(face,collar),opacity(body,collar),opacity(pole,grip),opacity(arm,grip)])
let q=project(hand,53,64)
max=Math.max(max,Math.hypot(q[0]-grip[0],q[1]-grip[1]));n++
}}
console.log(n,'samples, max finger drift px',max)
for(let path of ['neck-only.luau','TrackerArt/Motion.luau']){
let c=read(path).slice(16,32).map(ps=>ps.find(p=>['Head','Blink','Cast'].includes(p[0])))
console.log(path,'max head step',Math.max(...c.slice(1).map((p,i)=>Math.hypot(p[1]-c[i][1],p[2]-c[i][2]))))
}
