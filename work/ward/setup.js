const fs=require('fs'),read=f=>fs.readFileSync(f+'.js','utf8'),write=(f,s)=>fs.writeFileSync(f+'.js',s)
let b=read('pregrip').replace(/let b=a\[j\];.*?const x=/,'const b=a[j];const x=').replace(/if\(name==='Hood'[\s\S]*?parts\[name\]=/,'parts[name]=')
b=b.slice(0,b.indexOf("await cut('hair'"))+`
await cut('head',['Helmet','Head','Hair'])
await cut('body',['Costume','Arm-fist','Arm-shield','Leg-right','Leg-left'])
await cut('faces',['Cast','Hit','Blink','Smile'])
for(const [sheet,files,x,y] of [['poses',['Attack','Taunt','Bulwark','Hit'],625,640],['fx',['Shield','Taunt','Bulwark','Impact'],585,620]]){
 for(let [i,name] of files.entries()){
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?1254-x:x,height:top?1254-y:y}).png().toBuffer()
 parts[sheet+name]=await sharp(buf).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer()
 save('pack/'+(sheet==='fx'?'Spells':'Poses')+'/'+name+'.png',parts[sheet+name])
 }}
parts.Shield=await sharp(parts.fxShield).trim({threshold:30}).png().toBuffer()
`+b.slice(b.indexOf('let layers='))
b=b.slice(0,b.indexOf("await part('Cape'"))+`
await part('Leg-left',255,404,1000,160,60,'root',0,337)
await part('Leg-right',255,777,1000,95,60,'root',0,337)
await part('Arm-shield',309,881,525,103,155,'Costume',0,466)
await part('Costume',540,450,587,270,413,'root',0,533)
await part('Arm-fist',313,253,504,198,159,'Costume',0,478)
await part('Hair',576,432,231,288,355,'Head',0,434)
await part('Head',521,460,282,260,369,'Costume',0,418)
await part('Helmet',738,345,44,375,488,'Head',0,559)
await part('Shield',486,795,562,300,345,'Arm-shield',0,580)
`+b.slice(b.indexOf('const head=rig.layers'))
write('build',b.replace("['Blink','Cast','Hit']","['Blink','Cast','Hit','Smile']").replace('Tracker.psd','Warden.psd'))
write('icons',read('icons').replaceAll('TrackerArt','WardenArt').replace("'Mark','Volley','Splash','Projectile'","'Shield','Taunt','Bulwark','Impact'"))
