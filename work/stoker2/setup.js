const fs=require('fs')
let b=fs.readFileSync('build.js','utf8')
b=b.replace("const {im,a}","const {im,a,ids}").replace(/if\(name==='Costume'\).*\n/,`for(let r=0;r<h;r++)for(let c=0;c<w;c++){
let index=(r+y)*im.width+c+x
if(ids[index]===b.i)continue
let adjacent=false
for(let u=-2;u<=2;u++)for(let v=-2;v<=2;v++)if(ids[index+u*im.width+v]===b.i)adjacent=true
if(!adjacent)p.data[4*(r*w+c)+3]=0
}
`)
b=b.slice(0,b.indexOf("await cut('props'"))+`await cut('props',['Boiler','Shovel','Fireball','Smoke','Flame','Coal'])
fs.copyFileSync('pack/Concepts/Stoker-v3.png','pack/Poses/Idle.png')
`+b.slice(b.indexOf('for(let name of'))
b=b.slice(0,b.indexOf("await part('Boiler'"))+`await part('Smoke',231,1008,137,51,168,'Boiler',0,186)
await part('Boiler',696,435,288,303,494,'Costume',0,655)
await part('Leg-left',221,492,988,149,54,'root',0,349)
await part('Leg-right',232,778,988,68,54,'root',0,349)
await part('Hair-back',537,439,96,280,416,'Head',0,552)
await part('Costume',471,478,578,232,403,'root',0,492)
await part('Arm-cast',212,836,659,48,54,'Costume',0,264)
await part('Shovel',222,232,223,115,489,'Arm-grip',-11,1060)
await part('Flame',181,174,49,81,234,'Shovel',0,250)
await part('Arm-grip',367,290,622,293,74,'Costume',0,189)
await part('Head',415,535,255,192,339,'Costume',0,360)
await part('Hair-front',627,417,55,306,266,'Head',0,456)
`+b.slice(b.indexOf('const arm='))
b=b.replace("arm.swaps=","arm.throwPivot=[54,114]\narm.swaps=").replace('Stoker.psd','Stoker-v3.psd')
fs.writeFileSync('build.js',b)
for(let n of ['animate','bakeRig','board','verify'])fs.copyFileSync(n+'.js',n+'-base.js')

