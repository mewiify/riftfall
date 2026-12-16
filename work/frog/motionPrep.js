const fs=require('fs')
let b=fs.readFileSync('build.js','utf8').replace('await part(\'Flute\',175,358, -134,39,945,\'Arm-grip\',46,1100)',"await part('Flute',183,338,-192,40,1040,'Arm-grip',54,1195)").replace('343,668,242,58','324,702,242,58').replace('1040,486','1090,540').replace('816,585','866,639').replace('420,254','420,243').replace('492,274','492,271').replace('600,420','614,413').replace('300,89','307,89').replace('const p=new PNG','const p=new PNG').replace('parts[name]=PNG.sync.write(p)',`if(name==='Flute')for(let r=0;r<h;r++)for(let c=0;c<w;c++)if(c>82&&(r<170||r>350))p.data[4*(r*w+c)+3]=0
parts[name]=PNG.sync.write(p)`)
fs.writeFileSync('build.js',b)
let a=fs.readFileSync('../animate.js','utf8').replace("head=-3","head=-8").replace("9*push+2*blast","10*push+1*blast").replace("2*float+12*wind-19*push-20*blast-22*hurt","2*float+26*wind-8*push-31*blast+28*hurt").replace("2*drag+14*wind-19*push-15*blast+16*hurt","2*drag-14*wind+16*push+18*blast-27*hurt").replace("'Hair-back':[0,0,bend-head*.7]","Cape:[0,0,bend],Hood:[0,0,.45*drag]").replace("Staff:","Dew:[0,0,3*drag+14*push],Flute:").replace("if(n==='Palm-flame')","if(n==='Dew')").replace("art.spell=await loadImage('pack/Spells/Detonation.png')","")
a=a.slice(0,a.indexOf("apply('Arm-cast')"))+`apply(n)
const size=act?1-pulse(6,7,12,16):cast?1-pulse(10,11,13,16):hit?1-pulse(0,2,8,14):1
const [x,y]=part.canvasPivot
ctx.translate(x,y);ctx.scale(size,size);ctx.translate(-x,-y)
ctx.drawImage(art[n],part.left,part.top)
`+a.slice(a.indexOf("}else{apply(n)"))
fs.writeFileSync('animate.js',a)
let r=fs.readFileSync('../bakeRig.js','utf8').replace('integration/src/client/PyreArt/','TrackerArt/').replace(/^art.spell=.*$/m,'').replace('const chunks=',"await sharp(data,{raw:{width:1024,height:1024,channels:4}}).png().toFile('pack/Rig/Atlas.png')\nconst chunks=")
fs.writeFileSync('bakeRig.js',r)
