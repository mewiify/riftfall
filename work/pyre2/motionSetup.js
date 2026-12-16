const fs=require('fs')
let a=fs.readFileSync('../guard/animate.js','utf8').replace(/const act=[\s\S]*?function apply/,`const basic=mode==='Attack', flare=mode==='Flare', det=mode==='Detonate',idle=mode==='Idle',t=f*pi/8
const prep=basic?pulse(0,3,3,7):flare?pulse(0,3,3,8):det?pulse(0,5,5,9):0
const send=basic?pulse(3,7,8,15):0
const lift=flare?pulse(3,8,10,16):0
const strike=det?pulse(5,9,10,16):0
const hit=mode==='Hit'?pulse(0,2,3,12):0
const bounce=det?pulse(10,12,12,16):0
const lag=basic?pulse(5,9,9,16):flare?pulse(5,10,10,16):det?pulse(7,11,11,16):mode==='Hit'?-pulse(2,4,4,14):0
const breath=idle?sin(t):0, up=det?prep:0
const lean=-4*prep+8*send-3*lift+10*strike-10*hit-2*bounce
const grip=-1.8*breath-10*prep+24*up-12*send+36*lift-18*strike-9*hit
const palm=2*breath+16*prep+16*send-9*lift+24*strike+23*hit-7*bounce
const head=1.2*breath+1*prep-3*send-4*lift-3*strike-5*hit+2*bounce
const m={
root:[0,0,0],
Costume:[-18*prep+37*send+37*strike-22*hit,14*prep+9*send-13*lift+40*strike+8*hit-7*bounce,lean],
Head:[0,0,head],
'Hair-front':[0,0,.65*breath+1.3*lag-1.8*strike],
'Hair-back':[0,0,-head*.5+2.2*breath+4*lag-3*hit],
Cape:[0,0,1.7*breath+8*lag-3*prep],
'Arm-grip':[0,0,grip],Staff:[0,0,-grip-lean-1.3*breath-6*prep-4*send-11*lift-6*strike-5*hit],
'Arm-cast':[0,0,palm],Palm:[0,-4*sin(t*2),-palm-lean+6*sin(t*3)],
Crown:[0,0,5*sin(t*2)-head*.5+4*lag],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f>=11&&f<12)face='Blink'
if(send>.48||strike>.32||up>.74)face='Cast'
if(lift>.32)face='Smile'
if(hit>.22)face='Hit'
function apply`).replace('const scale=.86;ctx.translate(720,777)','const scale=.833;ctx.translate(720,792)').replace('apply(n)\nctx.drawImage',`apply(n)
if(n==='Palm'||n==='Crown'){
 const [x,y]=part.canvasPivot
 const scale=n==='Crown'?1+.055*sin(3*t)+.1*lift+.08*up:1+.08*sin(3*t)+.27*prep+.35*lift-.87*(basic?pulse(6,7,9,15):0)-.34*hit+.42*strike
 ctx.translate(x,y);ctx.scale(scale,scale);ctx.translate(-x,-y)
}
ctx.drawImage`).replace("Protect:60","Flare:60,Detonate:55").replace("mode==='Protect'?9","mode==='Flare'?9:mode==='Detonate'?10").replace("height:1024,channels","height:1280,channels")
fs.writeFileSync('animate.js',a)
let v=fs.readFileSync('../guard/verify.js','utf8').replaceAll('GuardArt','PyreArt').replace('Guard-Motion','Pyre-v2-Motion').replace('frames.length,256','frames.length,240').replace('slice(0,64)','slice(0,48)').replace('[1,2]','[2,3]').replace('i%64===63','i%48===47').replace('2048','1920').replace(/let arm=ps[\s\S]*?max=Math.max/,`let arm=ps[6],staff=ps[5],body=ps[7],face=ps[8]
let collar=project(body,247,37),grip=project(arm,50,60),q=project(staff,...layers[5].pivot)
let checks=[opacity(face,collar),opacity(ps[9],project(face,192,75)),opacity(ps[0],project(face,192,75)),opacity(body,collar),opacity(staff,grip),opacity(arm,grip),opacity(ps[9],project(ps[10],79,145))]
assert(checks.every(x=>x>150),'Overlap failure '+i+' '+checks.join())
max=Math.max`).replace('sharp(\'pack/Pyre-v2-Motion','if(fs.existsSync("pack/Pyre-v2-Motion.webp"))sharp(\'pack/Pyre-v2-Motion')
fs.writeFileSync('verify.js',v)
