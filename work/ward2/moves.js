const fs=require('fs')
let a=fs.readFileSync('../pyre2/animate.js','utf8').replace(/const basic=[\s\S]*?function apply/,`const t=f*pi/8, idle=mode==='Idle', taunt=mode==='Taunt'
const breath=idle?sin(t):0, bash=mode==='Attack'?pulse(4,7,8,15):0
const prep=mode==='Attack'?pulse(0,4,4,7):0
const brace=mode==='Bulwark'?pulse(0,8,10,16):0
const roar=taunt?pulse(1,7,10,16):0
const raise=taunt?pulse(2,7,10,15):0
const raised=taunt&&f>=4.333&&f<13
const dip=taunt?pulse(0,2,2,5):0
const hit=mode==='Hit'?pulse(0,2,3,11):0
const follow=mode==='Attack'?pulse(5,9,9,16):mode==='Hit'?-pulse(2,4,4,14):0
const lean=-5*prep+10*bash-10*hit+3*brace-2*roar
const grip=1.5*breath+11*prep-39*bash+53*brace-18*hit-8*roar
const fist=raised?(-76+94*raise):(-1.6*breath-18*prep+33*bash-34*brace+24*hit+92*raise-12*dip)
const m={
root:[0,0,0],
Costume:[-21*prep+55*bash-32*hit,18*prep+32*bash+23*hit+43*brace-14*roar+14*dip,lean],
Head:[0,0,.75*breath-4*bash+3*prep-5*hit+3*brace-6*roar],
Hair:[0,0,.55*breath+2*follow],Helmet:[0,0,0],
Cape:[0,0,2*breath+14*follow-5*prep+4*brace+5*roar],
'Arm-fist':[0,0,fist],
'Arm-shield':[-27*brace,-94*brace-12*bash,grip],
Shield:[0,0,-lean-grip+.7*breath+5*bash-7*brace+19*hit],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f>=11&&f<12)face='Blink'
if(roar>.61||bash>.65)face='Cast'
if(hit>.2)face='Hit'
if(taunt&&f>=12&&f<15)face='Smile'
function apply`).replace(/if\(n==='Palm'[\s\S]*?ctx.restore\(\)/,`if(n==='Arm-fist'&&raised){
 const r=rig.raised
 ctx.drawImage(art.Raised,r.canvasPivot[0]-r.pivot[0],r.canvasPivot[1]-r.pivot[1])
}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()`).replace('const modes=',"art.Raised=await loadImage('pack/Rig/'+rig.raised.file)\nconst modes=").replaceAll('Flare','Taunt').replaceAll('Detonate','Bulwark').replace("mode==='Bulwark'?10","mode==='Bulwark'?9")
fs.writeFileSync('animate.js',a)
let v=fs.readFileSync('../pyre2/verify.js','utf8').replaceAll('Pyre','Warden').replace('for(let n of','imgs.Raised=PNG.sync.read(fs.readFileSync("pack/Rig/Parts/Raised.png"))\nfor(let n of').replace('[2,3]','[1,2]').replace(/let arm=ps[\s\S]*?assert\(checks/,`let arm=ps[3],shield=ps[9],body=ps[4],face=ps[7]
let collar=project(body,277,48),grip=project(arm,261,389),q=project(shield,...layers[9].pivot)
let checks=[opacity(face,collar),opacity(ps[8],project(face,192,75)),opacity(ps[6],project(face,192,75)),opacity(body,collar),opacity(shield,grip),opacity(arm,grip)]
assert(checks`).replace('if(fs.existsSync("pack/Warden-v2-Motion.webp"))','if(fs.existsSync("pack/Warden-v2-Motion.webp"))')
fs.writeFileSync('verify.js',v)
