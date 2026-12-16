const fs=require('fs'),read=f=>fs.readFileSync(f+'.js','utf8'),write=(f,s)=>fs.writeFileSync(f+'.js',s)
write('build',read('build').replace('parts[name]=PNG.sync.write(p)',`if(name==='Helmet')for(let row=590;row<h;row++)p.data.fill(0,(row*w+w-28)*4,(row+1)*w*4)
parts[name]=PNG.sync.write(p)`).replace('345,44,375','345,68,375'))
let a=read('animate')
a=a.slice(0,a.indexOf('const q='))+`
const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const breath=mode==='Idle'?sin(f*pi/8):0
const hit=mode==='Hit'?pulse(0,2,3,11):0
const prep=mode==='Attack'?pulse(0,4,4,7):0
const bash=mode==='Attack'?pulse(4,7,8,16):0
const roar=mode==='Taunt'?pulse(0,6,9,16):0
const guard=mode==='Bulwark'?pulse(0,6,10,16):0
const shake=roar*sin(f*1.6)
const lean=7*bash-4*prep-7*hit-2*roar+3*guard
const m={
root:[0,0,0],
Costume:[-23*prep+49*bash-35*hit,8*breath+14*prep+11*bash-10*roar+33*guard+13*hit,lean],
Head:[0,0,1.1*breath-4*roar+2*bash-3*hit+1],
Hair:[0,0,.8*breath],Helmet:[0,0,0],
'Arm-fist':[0,0,1.6*breath+94*roar+3*shake-20*prep+15*bash-21*guard+28*hit],
'Arm-shield':[-72*guard-27*prep,-104*guard-20*bash,1.2*breath+10*prep-17*bash+12*guard-10*hit+7*roar],
Shield:[0,0,-8*prep+9*bash-14*guard+23*hit+3*roar],
'Leg-left':[0,0,3*bash],'Leg-right':[0,-35*hit,-21*hit]
}
let face='Head'
if(mode==='Idle'&&f===11)face='Blink'
if(roar>.58)face='Cast'
if(hit>.27)face='Hit'
if(prep>.7)face='Blink'
`+a.slice(a.indexOf('function apply'))
a=a.slice(0,a.indexOf("if(n==='Dew')"))+a.slice(a.indexOf("{apply(n);"))
a=a.replace('Ability:90','Taunt:65,Bulwark:65').replace("mode==='Ability'?12","['Taunt','Bulwark'].includes(mode)?7").replace('height:1024','height:1280')
write('animate',a)
write('bakeRig',read('bakeRig').replace('TrackerArt','WardenArt').replace("'Ability'","'Taunt','Bulwark'"))
