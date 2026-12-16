const fs=require('fs'),read=f=>fs.readFileSync('../ward/'+f+'.js','utf8'),write=(f,s)=>fs.writeFileSync(f+'.js',s)
let b=read('build').replace(/if\(name==='Helmet'.*\n/,'')
b=b.slice(0,b.indexOf("await cut('head'"))+`
await cut('head',['Hair-back','Hair-front','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-grip','Arm-cast'])
await cut('faces',['Blink','Cast','Hit','Throw'])
await cut('props',['Boiler','Shovel','Fireball','Flame'])
for(const [n,left,top,width,height] of [['Smoke',1105,335,340,230],['Coal',1080,580,355,159],['Fireball',986,745,495,241]]){
parts[n]=await sharp('src/props.png').extract({left,top,width,height}).png().toBuffer()
}
for(let name of ['Flame','Smoke','Coal','Fireball'])save('pack/Spells/'+name+'.png',parts[name])
for(let [i,n] of ['Attack','Empowered','Hit','Cheer'].entries()){
 await sharp('src/poses.png').extract({left:i%2*627,top:(i>>1)*627,width:627,height:627}).toFile('pack/Poses/'+n+'.png')
}
`+b.slice(b.indexOf('let layers='))
b=b.slice(0,b.indexOf("await part('Leg-left'"))+`
await part('Boiler',627,465,310,304,509,'Costume',0,655)
await part('Smoke',226,956,171,71,155,'Boiler',0,155)
await part('Leg-left',185,529,994,120,45,'root',0,343)
await part('Leg-right',205,750,994,74,45,'root',0,343)
await part('Hair-back',610,424,117,305,399,'Head',0,529)
await part('Costume',397,528,602,198,392,'root',0,502)
await part('Arm-cast',212,851,663,48,54,'Costume',0,258)
await part('Shovel',209,310,185,105,592,'Arm-grip',-10,1090)
await part('Flame',147,231,75,74,188,'Shovel',0,204)
await part('Arm-grip',356,363,699,293,74,'Costume',0,148)
await part('Head',449,511,281,219,344,'Costume',0,370)
await part('Hair-front',662,399,62,331,269,'Head',0,486)
const arm=rig.layers.find(p=>p.name==='Arm-cast')
arm.swaps={Throw:'Parts/Throw.png'}
await sharp(parts.Throw).resize(395,186,{fit:'fill'}).toFile(dir+arm.swaps.Throw)
`+b.slice(b.indexOf('const head='))
write('build',b.replace("['Blink','Cast','Hit','Smile']","['Blink','Cast','Hit']").replace('Warden.psd','Stoker.psd'))
write('icons',read('icons').replaceAll('WardenArt','StokerArt').replace("'Shield','Taunt','Bulwark','Impact'","'Smoke','Coal','Fireball','Flame'"))
write('bakeRig',read('bakeRig').replaceAll('WardenArt','StokerArt').replace("'Taunt','Bulwark'","'Empowered'").replace('function scene()', "art.Throw={name:'Throw',file:'pack/Rig/Parts/Throw.png',width:395,height:186}\nfunction scene()"))
