const fs=require('fs'),read=f=>fs.readFileSync('../ward/'+f+'.js','utf8'),write=(f,s)=>fs.writeFileSync(f+'.js',s)
write('build',fs.readFileSync('build.js','utf8').replace('parts[name]=PNG.sync.write(p)',`if(name==='Costume')for(let row=0;row<170;row++)p.data.fill(0,(row*w+w-41)*4,(row+1)*w*4)
parts[name]=PNG.sync.write(p)`).replace("627,465,310","690,455,310").replace('226,956','226,1007').replace('209,310,185','209,254,132').replace('147,231,75,74,188','147,175,74,74,188').replace('356,363,699,293,74','351,307,646,293,74').replace('Hair-front\',662,399,62','Hair-front\',662,399,80'))
let a=read('animate')
a=a.slice(0,a.indexOf('const pulse='))+`
const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const act=mode==='Attack',power=mode==='Empowered', idle=mode==='Idle', t=f*pi/8
const throwNow=(act&&f>=6&&f<12)||(power&&f>=7&&f<13)
const wind=(act||power)?pulse(0,4,4,8):0
const toss=act?pulse(4,7,8,16):power?pulse(4,8,10,16):0
const hit=mode==='Hit'?pulse(0,2,3,11):0
const hop=power?pulse(4,8,9,14):0
const rock=idle?sin(t):0
const lean=-4*wind+6*toss-8*hit
const grip=1.7*rock-7*wind+6*toss-8*hit
const m={
root:[0,-92*hop,0],
Costume:[-18*wind+32*toss-25*hit,18*wind+10*toss+14*hit,lean],
Head:[0,0,-4+rock-2*toss+2*wind-3*hit],
'Hair-front':[0,0,.6*rock],'Hair-back':[0,0,1.2*rock+4*toss-4*hit],
Boiler:[0,0,-.45*lean],Smoke:[8*sin(t),-8+7*Math.cos(t),5*sin(t)],
'Arm-grip':[0,0,grip],Shovel:[0,0,-lean-grip-1.3*rock-3*toss+4*hit],
Flame:[0,0,5*sin(3*t)+4*wind],
'Arm-cast':[0,0,throwNow?(power?-20:-7)+17*(1-toss):-19*wind-12*toss+20*hit],
'Leg-left':[0,0,21*hop],'Leg-right':[0,-25*hit-36*hop,-24*hop-21*hit]
}
let face='Head'
if(idle&&f===11)face='Blink'
if(toss>.32)face='Cast'
if(hit>.2)face='Hit'
`+a.slice(a.indexOf('function apply'))
a=a.replace("{apply(n);ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)}",`apply(n)
if(n==='Arm-cast'&&throwNow){
 ctx.drawImage(art.Throw,part.canvasPivot[0]-54,part.canvasPivot[1]-114)
}else{
 if(n==='Flame'||n==='Smoke'){
 const [x,y]=part.canvasPivot
 const size=n==='Flame'?1+.07*sin(3*t)+.14*hop:1+.07*sin(t)+.12*wind
 ctx.translate(x,y);ctx.scale(size,size);ctx.translate(-x,-y)
 }
 ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
}`).replace("const modes={Idle:150,Attack:50,Taunt:65,Bulwark:65,Hit:45}","art.Throw=await loadImage('pack/Rig/Parts/Throw.png')\nconst modes={Idle:150,Attack:50,Empowered:65,Hit:45}").replace("['Taunt','Bulwark'].includes(mode)?7","mode==='Empowered'?9").replace("height:1280","height:1024")
write('animate',a)
