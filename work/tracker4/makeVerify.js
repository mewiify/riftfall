const fs=require('fs')
let s=fs.readFileSync('../stoker41/pack/Build/verify.js','utf8').replaceAll('Stoker','Tracker').replace('frames.length,240','frames.length,192').replace('1920 overlap','1536 overlap').replace('for(let n of [\'Smile\'',`for(let p of layers)if(p.pivots)for(let [n,f] of Object.entries(p.swaps))imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/'+f))
for(let n of ['Smile'`)
s=s.replace(/let ps=a.map[\s\S]*?assert\(max<\.0001\)/,`let ps=a.map((p,k)=>p.map((x,l)=>l===0||((k===11||k===13)&&p[0]!==b[k][0])?x:l===5?x+((b[k][l]-x+540)%360-180)*j/8:x+(b[k][l]-x)*j/8))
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
assert(max<.0001)`)
fs.writeFileSync('verify.js',s)
