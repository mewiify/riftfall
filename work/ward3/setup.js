const fs=require('fs')
for(let n of ['build','board','verify']){
let s=fs.readFileSync('../ward2/'+n+'.js','utf8').replaceAll('Warden-v2','Warden-v3')
if(n==='build')s=s.replace("'Leg-right','Arm-fist','Leg-left'","'Leg-right','Leg-left','Arm-fist'").replace("['Shield','Cape']","['Barrier','Cape','Bull','Shield']").replace('635,633','612,628').replace("614,599","631,649").replace("889,887","940,786").replace('const left=i%2?x:0','if(sheet==="poses"&&i<2)x=632;else if(sheet==="poses")x=609;const left=i%2?x:0').replace(/await part\('Cape'[\s\S]*?await sharp\(parts.Raised/, `await part('Cape',940,175,514,566,64,'Costume',0,751)
await part('Leg-left',315,427,850,190,73,'root',0,489)
await part('Leg-right',318,754,853,104,63,'root',0,481)
await part('Arm-shield',315,828,363,107,155,'Costume',0,474)
await part('Costume',481,504,424,233,419,'root',0,609)
await part('Arm-fist',321,359,335,188,174,'Costume',0,563)
await part('Hair',476,511,151,249,294,'Head',0,366)
await part('Head',341,586,185,172,288,'Costume',0,338)
await part('Helmet',559,482,38,277,295,'Head',0,417)
await part('Shield',457,766,361,309,402,'Arm-shield',0,898)
rig.raised={file:'Parts/Raised.png',parent:'Costume',canvasPivot:[547,509],pivot:[375,167],width:499,height:398}
await sharp(parts.Raised`)
if(n==='board')s=s.replace('332,top:0,width:776,height:776','444,top:0,width:630,height:630').replace("GUARDIAN","FRONTLINE").replace("Epic guardian","Epic frontline")
if(n==='verify')s=s.replace("277,48","253,62").replace('261,389','247,400').replaceAll('192,75','170,83')
fs.writeFileSync(n+'.js',s)}
fs.writeFileSync("rigCompare.js",fs.readFileSync("../tracker4/rigCompare.js","utf8").replaceAll("Tracker-v4","Warden-v3").replaceAll("Tracker","Warden").replaceAll("TRACKER","WARDEN").replace("RARE    /    BACK ROW","EPIC    /    FRONTLINE").replace("DESIGN 04","DESIGN 03").replace("cce296","86e2e7"))

