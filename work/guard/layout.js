const fs=require('fs'),r=(d,n)=>fs.readFileSync('../'+d+'/'+n+'.js','utf8'),save=(n,s)=>fs.writeFileSync(n+'.js',s)
let build=r('ward','build').replace(/if\(name==='Helmet'\).*\n/,'').replace(/await cut\('head'[\s\S]*?let layers=/,`
await cut('head',['Hair-front','Hair-back','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-fist','Arm-shield'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('fx',['Cape','Ward','Shield'])
for(const [sheet,files,x,y] of [['poses',['Attack','Protect','Hit','Brace'],673,610],['fx',['Kite','Mantle','Protect','Impact'],612,614]]){
 for(let [i,name] of files.entries()){
 if(i<2&&sheet==='fx') continue
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?1254-x:x,height:top?1254-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:8}).png().toBuffer()
 save('pack/'+(sheet==='fx'?'Spells':'Poses')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
 }}
save('pack/Spells/Shield.png',parts.Shield)
let layers=`).replace(/await part\('Leg-left'[\s\S]*?const head=/,`
await part('Cape',924,242,493,440,72,'Costume',3,754)
await part('Leg-left',260,464,908,164,82,'root',0,429)
await part('Leg-right',269,739,908,88,82,'root',0,429)
await part('Arm-shield',261,846,490,84,100,'Costume',0,386)
await part('Costume',465,495,433,225,535,'root',0,634)
await part('Arm-fist',252,339,471,160,103,'Costume',-4,504)
await part('Hair-back',516,449,85,262,330,'Head',0,406)
await part('Head',423,510,148,210,333,'Costume',0,357)
await part('Hair-front',591,402,65,305,272,'Head',0,358)
await part('Shield',414,749,443,297,378,'Arm-shield',0,764)
const head=`).replaceAll('Warden','Guard')
save('build',build)
save('bakeRig',r('stoke','bakeRig').replaceAll('Stoker','Guard').replaceAll('Empowered','Protect').replace(/art.Throw=.*\n/,''))
save('icons',r('stoke','icons').replaceAll('Stoker','Guard').replace("'Smoke','Coal','Fireball','Flame'","'Shield','Impact','Protect','Shield'"))
save('verify',r('stoke','verify').replaceAll('Stoker','Guard').replace("'Cast','Hit','Blink'","'Cast','Hit','Blink','Smile'").replace(/let arm=ps[\s\S]*?assert\(\[/,`let arm=ps[3],shield=ps[9],body=ps[4],face=ps[7]
let collar=project(body,223,55),grip=project(arm,200,331),q=project(shield,...layers[9].pivot)
assert([`))
