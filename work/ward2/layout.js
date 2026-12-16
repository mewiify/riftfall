const fs=require('fs')
let s=fs.readFileSync('../guard/build.js','utf8').replace(/await cut\('head'[\s\S]*?let layers=/,`
await cut('head',['Helmet','Hair','Head'])
await cut('body',['Costume','Leg-right','Arm-fist','Leg-left','Arm-shield'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('fx',['Shield','Cape'])
await cut('extras',['Raised'])
for(const [sheet,files,x,y] of [['poses',['Attack','Taunt','Bulwark','Hit'],635,633],['fx',[null,null,'Taunt','Bulwark'],614,599],['extras',[null,'Impact'],889,887]]){
 const meta=await sharp('src/'+sheet+'.png').metadata()
 for(let [i,name] of files.entries()){
 if(!name)continue
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?meta.width-x:x,height:top?meta.height-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:22}).png().toBuffer()
 save('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
 }}
save('pack/Spells/Shield.png',parts.Shield)
let layers=`).replace(/await part\('Cape'[\s\S]*?const head=/,`
await part('Cape',921,197,546,477,77,'Costume',4,716)
await part('Leg-left',317,343,912,192,74,'root',0,425)
await part('Leg-right',331,733,912,108,74,'root',0,425)
await part('Arm-shield',330,840,451,101,139,'Costume',0,457)
await part('Costume',519,457,504,263,444,'root',0,565)
await part('Arm-fist',329,274,420,208,170,'Costume',0,538)
await part('Hair',505,471,176,259,277,'Head',0,389)
await part('Head',380,524,189,202,353,'Costume',0,407)
await part('Helmet',704,357,31,354,314,'Head',0,498)
await part('Shield',474,777,528,324,312,'Arm-shield',0,617)
rig.raised={file:'Parts/Raised.png',parent:'Costume',canvasPivot:[482,590],pivot:[371,195],width:486,height:385}
await sharp(parts.Raised).resize(rig.raised.width,rig.raised.height,{fit:'fill'}).toFile(dir+rig.raised.file)
const head=`).replace('Guard.psd','Warden-v2.psd')
fs.writeFileSync('build.js',s)
