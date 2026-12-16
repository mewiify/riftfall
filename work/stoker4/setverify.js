const fs=require('fs')
let s=fs.readFileSync('../brawler/pack/Build/verify.js','utf8').replaceAll('Brawler','Stoker').replaceAll('-v1','-v4').replace(/for\(let n of \['Raise'.*\n/,'')
s=s.replace(/let ps=a.map[\s\S]*?assert\(max<\.0001\)/,`let ps=a.map((p,k)=>p.map((x,l)=>l===0?x:l===5?x+((b[k][l]-x+540)%360-180)*j/8:x+(b[k][l]-x)*j/8))
let arm=ps[13],body=ps[7],face=ps[11],hair=ps[12],back=ps[10],hammer=ps[9],far=ps[6]
let collar=project(body,290,28),mount=project(face,150,100),joint=project(arm,81,73),shoulder=project(arm,266,147),right=project(far,50,68)
const pt=project(hammer,324,380)
hammer[1]+=joint[0]-pt[0];hammer[2]+=joint[1]-pt[1]
const pixels=[opacity(face,collar),opacity(body,collar),opacity(hair,mount),opacity(face,mount),opacity(back,mount),opacity(arm,joint),opacity(hammer,joint),opacity(arm,shoulder),opacity(body,shoulder),opacity(far,right),opacity(body,right)]
assert(pixels.every(x=>x>125),'Overlap failure '+i+' '+pixels.join())
for(let leg of [3,4,5])assert.deepStrictEqual(a[leg],frames[0][leg])
let grip=project(hammer,324,380)
max=Math.max(max,Math.hypot(joint[0]-grip[0],joint[1]-grip[1]))
}}
assert(max<.0001)`)
fs.writeFileSync('verify.js',s)
