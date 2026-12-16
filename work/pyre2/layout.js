const fs=require('fs')
let s=fs.readFileSync('../guard/build.js','utf8').replace('const {im,a}', 'const {im,a,ids}').replace('parts[name]=PNG.sync.write(p)',`// A rectangular staff slot overlaps the tips of the back hair on the gear atlas.
// Route pixels to the nearest connected sprite before exporting the layers.
if(sheet==='gear')for(let v=0;v<h;v++)for(let u=0;u<w;u++){
let index=(v+y)*im.width+u+x
if(!p.data[4*(v*w+u)+3])continue
let keep=ids[index]===b.i
if(!ids[index])for(let dy=-3;dy<=3&&!keep;dy++)for(let dx=-3;dx<=3;dx++)if(ids[index+dy*im.width+dx]===b.i){keep=true;break}
if(!keep)p.data.fill(0,4*(v*w+u),4*(v*w+u+1))
}
parts[name]=PNG.sync.write(p)`).replace(/await cut\('head'[\s\S]*?let layers=/,`
await cut('head',['Hair-front','Head','Crown'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-grip','Arm-cast'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('gear',['Hair-back','Cape','Staff'])
for(const [sheet,files,x,y] of [['poses',['Attack','Flare','Detonate','Hit'],626,622],['fx',['Palm','Projectile','Flare','Detonate'],602,610]]){
 for(let [i,name] of files.entries()){
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?1254-x:x,height:top?1254-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:20}).png().toBuffer()
 if(name==='Palm')parts.Palm=out
 save('pack/'+(sheet==='fx'?'Spells':'Poses')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
 }}
let layers=`).replace(/await part\('Cape'[\s\S]*?const head=/,`
await part('Hair-back',1050,190,172,534,246,'Head',0,958)
await part('Cape',845,299,563,428,76,'Costume',0,604)
await part('Leg-left',205,520,894,136,85,'root',0,443)
await part('Leg-right',210,763,894,61,85,'root',0,443)
await part('Arm-cast',337,829,538,70,145,'Costume',0,278)
await part('Staff',259,244,82,146,593,'Arm-grip',-7,1230)
await part('Arm-grip',297,340,615,236,103,'Costume',0,249)
await part('Costume',486,478,519,242,414,'root',0,503)
await part('Head',389,557,182,183,354,'Costume',0,392)
await part('Hair-front',626,395,150,340,225,'Head',0,386)
await part('Crown',157,653,26,79,163,'Hair-front',0,176)
await part('Palm',120,1029,395,58,150,'Arm-cast',0,160)
const head=`).replace('Guard.psd','Pyre-v2.psd')
fs.writeFileSync('build.js',s)
