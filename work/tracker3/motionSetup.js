const fs=require("fs")
function patch(n,fn){fs.writeFileSync(n,fn(fs.readFileSync(n,'utf8')))}
patch("build.js",s=>s.replace("590,440,222","590,434,216").replace('991,480','1033,488').replace('266,810,561','282,838,569').replace('46,149','32,149').replace('15,125','15,125'))
patch("animate.js",s=>s.slice(0,s.indexOf('const q='))+`const q=f/16*2*pi,b=sin(q),act=mode==='Attack',cast=mode==='Ability',hit=mode==='Hit',idle=mode==='Idle'
const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const wind=act?pulse(0,3,3,7):cast?pulse(0,5,5,9):0
const push=act?pulse(3,7,8,16):0,blast=cast?pulse(5,10,11,16):0
const hurt=hit?pulse(0,2.5,3,11):0,settle=hit?pulse(7,11,11,16):cast?pulse(11,13.5,13.5,16):0
const air=idle?b:0,drag=idle?sin(q-.75):0
const turn=-3*wind+7.8*push-2*blast-8*hurt+2*settle
const head=.75*air+1.3*wind-3.1*push-1.5*blast-2*hurt+1*settle
const larm=1.15*drag-7*wind+11*push+9*blast-10*hurt
const rarm=1.8*air-14*wind+37*push-23*blast+31*hurt+4*settle
const bend=idle?2.9*drag:act?-11*pulse(4,9,9,16):cast?8*pulse(4,11,11,16):10*pulse(1,5,5,14)
const m={
root:[0,0,0],
Costume:[-15*wind+22*push-25*hurt,18*wind+9*push-14*blast+17*settle+10*hurt,turn],
Head:[0,0,head],Cape:[0,0,bend],Hood:[0,0,0], 'Hair-front':[0,0,.55*drag+.85*push+1.4*hurt-.95*blast],
'Arm-grip':[0,0,larm], 'Arm-cast':[0,0,rarm],
Fingers:[0,0,0],Dew:[0,0,1.2*drag+21*push-7*blast],Flute:[0,0,-larm-turn+.5*drag+3*wind+8*push+6*blast+4*hurt],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
`+s.slice(s.indexOf("let face=")).replace("const scale=.826","const scale=.826").replace("ctx.scale(size,size)","ctx.scale(Math.max(.002,size),Math.max(.002,size))").replace("Attack:50,Ability:90,Hit:45","Attack:45,Ability:60,Hit:30"))
patch("bakeRig.js",s=>s.replace("i<16","i<48").replace("draw(mode,i)","draw(mode,i/3)"))
patch("board.js",s=>s.replace('l.left-320,top:l.top-29','l.left-268,top:l.top+14').replace("Tracker-Sheet","Tracker-v3-Sheet").replaceAll("Tracker-Sheet","Tracker-v3-Sheet").replace('Tracker-Motion','Tracker-v3-Motion').replace(",-20,298,1150",",15,306,1110").replace(/let stacks=.*\n/,`const manifest=require('./pack/Animation/clips.json')
const stacks=await Promise.all(clips.map(async n=>{
const im=sharp('pack/Animation/'+n+'.webp',{animated:true})
const {delay}=await im.metadata(),raw=await im.ensureAlpha().raw().toBuffer()
const bytes=576*576*4,expanded=[]
for(let [k,d] of delay.entries())for(let j=0;j<Math.round(d/manifest.clips[n].frameMs);j++)expanded.push(raw.subarray(k*bytes,(k+1)*bytes))
return Buffer.concat(expanded)
}))
`).replace('[Math.floor(i/3),i-9,Math.floor((i-4)/1.8),i-13][j]',"Math.floor((i*50-[0,400,240,1110][j])/manifest.clips[clips[j]].frameMs)").replace('358+30*(idx-7),210,73,73','338+26*(idx-7),205-8*Math.sin((idx-7)*.9),73,73').replace('i>=24&&i<=30','i>=18&&i<=24').replaceAll('i-24','i-18').replace('Buffer.from(frame.data())','Buffer.from(ct.getImageData(0,0,960,960).data.buffer)'))

