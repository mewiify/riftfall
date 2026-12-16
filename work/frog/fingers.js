const fs=require('fs')
let s=fs.readFileSync('grip.js','utf8').split('b=b.replace("let file=')[1].split('`')[1]
let b=fs.readFileSync('pregrip.js','utf8').replace(/await part\('Flute'.*\n/,'').replace("await part('Dew'",`await part('Flute',165,341,-202,36,1040,'Arm-grip',45,1195)
parts.Fingers=parts['Arm-grip']
await part('Fingers',297,324,702,242,58,'Arm-grip',0,220)
await part('Dew'`)
b=b.replace("let file='Parts/",s.slice(s.indexOf("if(name==='Arm-grip')")).replace("name==='Arm-grip'","name==='Fingers'").replace("g.globalCompositeOperation='destination-out'","g.globalCompositeOperation='destination-in'").replace("g.lineTo(95,114);g.lineTo(99,124);g.lineTo(55,172);g.lineTo(39,181)","g.lineTo(90,72);g.lineTo(0,72);g.lineTo(0,181)").replace('input=c.toBuffer(\'image/png\')',`input=await sharp(c.toBuffer('image/png')).extract({left:0,top:72,width:91,height:110}).png().toBuffer()
 top+=72; ay-=72;info.width=91;info.height=110`))
fs.writeFileSync('build.js',b)
let a=fs.readFileSync('pregripmotion.js','utf8').replace('Dew:[','Fingers:[0,0,0],Dew:[').replace('-larm-turn+1.6*drag+8*wind+12*push+10*blast+8*hurt','-larm-turn+1.6*drag+7*wind+9*push+10*blast+4*hurt')
fs.writeFileSync('animate.js',a)
