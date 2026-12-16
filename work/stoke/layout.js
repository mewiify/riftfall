const fs=require('fs'),read=f=>fs.readFileSync('../ward/'+f+'.js','utf8'),write=(f,s)=>fs.writeFileSync(f+'.js',s)
let b=read('board').replaceAll('Warden','Stoker').replaceAll('#266275','#aa4226').replace('#dfeaec','#faead4').replace('Epic','Common').replace('GUARDIAN','FURNACE CREW').replace("'Hair','Head','Helmet'","'Hair-back','Head','Hair-front'").replace("'Attack','Taunt','Bulwark','Hit'","'Attack','Empowered','Hit','Cheer'").replace("'Shield bash','Taunt','Bulwark','Hit reaction'","'Coal toss','Double damage','Hit reaction','Cheer'").replace("'Idle','Attack','Taunt','Bulwark','Hit'","'Idle','Attack','Empowered','Hit'")
b=b.slice(0,b.indexOf("let badges="))+`
const fire=await loadImage('pack/Spells/Fireball.png'),coal=await loadImage('pack/Spells/Coal.png')
for(let i=0;i<48;i++){
const c=createCanvas(960,960),ct=c.getContext('2d')
for(let j=0;j<4;j++){
const index=[Math.floor(i/3),i-10,Math.floor((i-6)/1.3),Math.floor((i-14)/.9)][j]
ct.save();ct.translate(j%2*480,Math.floor(j/2)*480)
ct.beginPath();ct.rect(0,0,480,480);ct.clip()
ct.fillStyle=(j===1||j===2)?'#faead4':'#fffaf1';ct.fillRect(0,0,480,480)
ct.drawImage(sprites[j][index>=0&&index<16?index:0],-18,-26,480,480)
if(j===1&&index>=7&&index<12)ct.drawImage(coal,340+32*(index-7),198-10*Math.sin((index-7)*.8),80,36)
if(j===2&&index>=8&&index<13)ct.drawImage(fire,337+31*(index-8),133-7*(index-8),107,51)
ct.textAlign='center';ct.fillStyle=ink;ct.font='26px Italic';ct.fillText(['Idle','Coal toss','Double damage','Hit reaction'][j],240,450);ct.restore()
}
frames.push(c.getContext('2d').getImageData(0,0,960,960).data)
}
await sharp(Buffer.concat(frames.map(x=>Buffer.from(x.buffer))),{raw:{width:960,height:960*48,pageHeight:960,channels:4}}).webp({quality:90,loop:0,effort:2,delay:Array(48).fill(50)}).toFile('pack/Stoker-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
`
write('board',b)
let v=read('verify').replaceAll('Warden','Stoker').replace('frames.length,80','frames.length,64').replace('let arm=ps[2],shield=ps[8],body=ps[3],face=ps[6]','let arm=ps[9],shield=ps[7],body=ps[5],face=ps[10]').replace('body,270,54','body,197,27').replace('arm,214,382','arm,52,78').replace('shield,300,345','shield,...layers[7].pivot').replace('640 overlap','512 overlap').replace('page:18','page:13')
write('verify',v)
