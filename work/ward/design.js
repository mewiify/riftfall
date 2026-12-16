const fs=require('fs')
let s=fs.readFileSync('board.js','utf8').replaceAll('Tracker','Warden').replace('Rare','Epic').replace('DART FROG','GUARDIAN').replace('155,\'Display','140,\'Display').replaceAll('#764188','#266275').replace('#ebe1f0','#dfeaec').replace("['Hood','Head','Hair-front']","['Hair','Head','Helmet']").replace('i<3;i++','i<4;i++').replace('1412+494*i','1360+360*i').replace("'Attack','Ability','Hit'","'Attack','Taunt','Bulwark','Hit'").replace('center-240,830,480','center-176,890,352').replace("'Dew shot','Volley','Hit reaction'","'Shield bash','Taunt','Bulwark','Hit reaction'").replace('1390,37','1310,34')
s=s.slice(0,s.indexOf('const clips='))+`
const clips=['Idle','Attack','Taunt','Bulwark','Hit'],frames=[]
const stacks=await Promise.all(clips.map(n=>sharp('pack/Animation/'+n+'.webp',{animated:true}).raw().toBuffer()))
`+s.slice(s.indexOf('let sprites='),s.indexOf('for(let i=0;i<48;i++'))+`
let badges=await Promise.all(['Shield','Impact','Taunt','Bulwark'].map(n=>loadImage('pack/Spells/'+n+'.png')))
for(let i=0;i<48;i++){
const c=createCanvas(1200,800),ct=c.getContext('2d')
ct.fillStyle='#21212f';ct.fillRect(0,0,1200,800)
ct.fillStyle='#99ecf0';ct.font='18px Sans';ct.textAlign='center'
ct.fillText('R I F T F A L L',200,75)
ct.drawImage(badges[0],115,94,170,170)
ct.fillStyle='#fff5de';ct.font='52px Display';ct.fillText('Warden',200,321)
for(let j=0;j<5;j++){
let index=[Math.floor(i/3),i-10,Math.floor((i-6)/1.3),Math.floor((i-8)/1.3),Math.floor((i-14)/.9)][j]
ct.save();ct.translate((j+1)%3*400,Math.floor((j+1)/3)*400)
ct.fillStyle=j%2?'#e5edef':'#fff7ec';ct.fillRect(0,0,400,400)
ct.drawImage(sprites[j][index>=0&&index<16?index:0],0,-22,400,400)
if(j>0&&j<4&&index>=6&&index<11){
let size=52+(index-6)*7;ct.globalAlpha=(11-index)/5;ct.drawImage(badges[j],j===2?26:313,j===1?175:38,size,size);ct.globalAlpha=1
}
ct.fillStyle=ink;ct.font='24px Italic';ct.fillText(['Idle','Shield bash','Taunt','Bulwark','Hit reaction'][j],200,372);ct.restore()
}
frames.push(c.getContext('2d').getImageData(0,0,1200,800).data)
}
await sharp(Buffer.concat(frames),{raw:{width:1200,height:800*48,pageHeight:800,channels:4}}).webp({quality:87,loop:0,effort:2,delay:Array(48).fill(50)}).toFile('pack/Warden-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
`
fs.writeFileSync('board.js',s)
