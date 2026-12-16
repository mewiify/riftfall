const fs=require('fs')
let s=fs.readFileSync('../ward2/verify.js','utf8').replaceAll('WardenArt','TrackerArt').replaceAll('Warden-v2','Tracker-v3').replace('240)','192)').replace('1920','1536')
s=s.replace(/imgs.Raised=.*\nfor\(let n.*\n/,`for(let n of ['Cast','Hit','Blink'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Faces/'+n+'.png'))
for(let n of ['Point','Reach'])imgs[n]=PNG.sync.read(fs.readFileSync('pack/Rig/Parts/'+n+'.png'))
`)
s=s.slice(0,s.indexOf('let arm=ps'))+`let arm=ps[3],flute=ps[4],fingers=ps[5],hood=ps[8],body=ps[9],face=ps[10],hair=ps[11]
let collar=project(body,236,35),grip=project(arm,38,105),q=project(flute,...layers[4].pivot),finger=project(fingers,38,76),brow=project(face,174,65)
let checks=[opacity(hood,collar),opacity(body,collar),opacity(hood,brow),opacity(face,brow),opacity(hair,brow),opacity(flute,grip),opacity(arm,grip),opacity(fingers,grip),opacity(hood,project(face,222,365))]
assert(checks.every(x=>x>120),'Overlap failure '+i+' '+checks.join())
max=Math.max(max,Math.hypot(q[0]-grip[0],q[1]-grip[1]),Math.hypot(finger[0]-grip[0],finger[1]-grip[1]))
`+s.slice(s.indexOf('}}\nassert(max'))
fs.writeFileSync("verify.js",s)
