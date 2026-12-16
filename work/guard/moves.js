const fs=require('fs'),read=n=>fs.readFileSync('../stoke/'+n+'.js','utf8')
let a=read('animate').replace(/const act=[\s\S]*?function apply/,`const act=mode==='Attack',power=mode==='Protect',idle=mode==='Idle', t=f*pi/8
const wind=act?pulse(0,4,4,7):0
const bash=act?pulse(4,7,8,15):0
const brace=power?pulse(0,7,10,16):0
const hit=mode==='Hit'?pulse(0,2,3,12):0
const rock=idle?sin(t):0
const lean=-5*wind+10*bash-10*hit+3*brace
const grip=1.2*rock+16*wind-22*bash+43*brace-13*hit
const m={
root:[0,0,0],
Costume:[-26*wind+45*bash-30*hit,22*wind+26*bash+20*hit+34*brace,lean],
Head:[0,0,.85*rock-4*bash+4*wind-5*hit+2*brace],
'Hair-front':[0,0,.5*rock-2*bash+1.8*hit],'Hair-back':[0,0,.5*rock+1.4*bash-1.5*hit],
Cape:[0,0,2*rock+12*bash-5*wind+5*brace+6*hit],
'Arm-fist':[0,0,-1.7*rock+18*wind-41*bash+26*brace-16*hit],
'Arm-shield':[0,-28*brace,grip],Shield:[0,0,-lean-grip+.6*rock-8*bash+10*brace+14*hit],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f===11)face='Blink'
if(brace>.59||bash>.55)face='Cast'
if(hit>.2)face='Hit'
if(power&&f>=12&&f<15)face='Smile'
function apply`).replace(/const scale=.826;ctx.translate\(720,796\)/,'const scale=.86;ctx.translate(720,777)').replace(/if\(n==='Arm-cast'[\s\S]*?ctx.restore\(\)/,`ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()`).replace(/art.Throw=.*\n/,'').replaceAll('Empowered','Protect').replace('Attack:50,Protect:65,Hit:45','Attack:45,Protect:60,Hit:30').replace('0,3,7,10,14','0,4,7,10,14')
fs.writeFileSync('animate.js',a)
let b=read('board').replaceAll('Stoker','Guard').replaceAll('FURNACE CREW','FRONTLINE').replaceAll('#faead4','#ece6f3').replaceAll('#fffaf1','#fffaf3').replaceAll('#aa4226','#705383').replaceAll('Empowered','Protect').replaceAll('Double damage','Protect').replaceAll('Coal toss','Shield bash').replaceAll('Cheer','Brace').replaceAll('width:800,height:800','width:670,height:670').replace('l.left-320,top:l.top-29','l.left-367,top:l.top-35').replaceAll('Fireball.png','Protect.png').replaceAll('Coal.png','Impact.png').replaceAll('i-10','Math.floor((i-10)/.9)').replaceAll('(i-6)/1.3','(i-6)/1.2').replaceAll('(i-14)/.9','(i-14)/.6').replace(',-18,-26,480,480',',0,-26,480,480').replace(/if\(j===1&&index[\s\S]*?ct.textAlign/,`if(j===1&&index>=7&&index<11){ct.globalAlpha=1-(index-7)/4;ct.drawImage(coal,370,145,109,109)}
if(j===2&&index>=8&&index<15){ct.globalAlpha=Math.min(1,(15-index)/4);ct.drawImage(fire,154,141,222,222)}
ct.globalAlpha=1
ct.textAlign`)
fs.writeFileSync('board.js',b)
