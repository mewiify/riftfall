const fs=require('fs'),read=n=>fs.readFileSync('../guard/'+n+'.js','utf8'),write=(n,s)=>fs.writeFileSync(n+'.js',s)
write('bakeRig',read('bakeRig').replaceAll('GuardArt','PyreArt').replace("'Protect'","'Flare','Detonate'").replace('frames.length!==10','frames.length!==rig.layers.length').replace("i<64","i<48").replace("draw(mode,i/4)","draw(mode,i/3)"))
write('icons',read('icons').replaceAll('GuardArt','PyreArt').replace("'Shield','Protect','Impact'","'Palm','Flare','Detonate','Projectile'"))
let board=read('board').replaceAll('Guard-','Pyre-v2-').replaceAll("'Guard'","'Pyre'").replace('Common','Legendary').replace('FRONTLINE','FIRE MAGE').replaceAll('#ece6f3','#f9e7d8').replaceAll('#705383','#a33b28').replace("'Attack','Protect','Hit','Brace'","'Attack','Flare','Detonate','Hit'").replace("'Shield bash','Protect','Hit reaction','Brace'","'Fireball','Flare','Detonate','Hit reaction'").replace("'Idle','Attack','Protect','Hit'","'Idle','Attack','Flare','Detonate','Hit'").replace(/let overlays=[\s\S]*?\.toFile\('pack\/Portraits/,`let overlays=layers.filter(l=>['Hair-back','Costume','Head','Hair-front','Crown'].includes(l.name)).map(l=>({input:'pack/Rig/'+(l.swaps?.[e]||l.file),left:l.left,top:l.top}))
let img=await sharp({create:{width:1440,height:1440,channels:4,background:'#00000000'}}).composite(overlays).png().toBuffer()
await sharp(img).extract({left:376,top:0,width:685,height:685}).toFile('pack/Portraits`)
board=board.slice(0,board.indexOf('const fire='))+`
const names=['Idle','Fireball','Flare','Detonate','Hit reaction']
const effects=await Promise.all(['Projectile','Flare','Detonate'].map(x=>loadImage('pack/Spells/'+x+'.png')))
const W=1080,H=736
for(let i=0;i<48;i++){
const c=createCanvas(W,H),ct=c.getContext('2d')
for(let j=0;j<6;j++){
ct.save();ct.translate(j%3*360,Math.floor(j/3)*368)
ct.beginPath();ct.rect(0,0,360,368);ct.clip()
ct.fillStyle=j%2===0?'#fff7eb':'#f6e4d4';ct.fillRect(0,0,360,368)
ct.textAlign='center'
if(j===0){
ct.fillStyle='#362332';ct.fillRect(0,0,360,368)
ct.fillStyle='#edbd8f';ct.font='15px Sans';ct.letterSpacing='5px';ct.fillText('RIFTFALL',180,91)
ct.letterSpacing='0px';ct.fillStyle='#fff0da';ct.font='78px Display';ct.fillText('Pyre',180,188)
ct.fillStyle='#edbd8f';ct.font='23px Italic';ct.fillText('Legendary fire mage',180,246)
for(let k=0;k<3;k++)ct.drawImage(effects[k],87+k*64,270,58,58)
}else{
const n=j-1,ms=i*50-[0,300,570,850,1320][n],delay=manifest.clips[clips[n]].frameMs
const frame=Math.floor(ms/delay)
ct.drawImage(sprites[n][frame>=0&&frame<16?frame:0],n===1?-22:0,-10,360,360)
const cue=manifest.clips[clips[n]].releaseFrame
if(cue&&frame>=cue-1&&frame<cue+6){
const t=frame-cue+1
ct.globalAlpha=Math.min(1,(7-t)/3)
if(n===1) ct.drawImage(effects[0],242+19*t,101,68,68)
else {let w=75+t*10;ct.drawImage(effects[n-1],281-w/2,131-w/2,w,w)}
ct.globalAlpha=1
}
ct.fillStyle=ink;ct.font='24px Italic';ct.fillText(names[n],180,345)
}
ct.restore()
}
frames.push(Buffer.from(ct.getImageData(0,0,W,H).data.buffer))
}
await sharp(Buffer.concat(frames),{raw:{width:W,height:H*48,pageHeight:H,channels:4}}).webp({quality:91,loop:0,effort:2,delay:Array(48).fill(50)}).toFile('pack/Pyre-v2-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
`
write('board',board)
