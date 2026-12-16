const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#a33b28',gold='#c98a35',vellum='#fffaf3'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
for(let e of exp){
let overlays=layers.filter(l=>['Hair-back','Costume','Head','Hair-front','Crown'].includes(l.name)).map(l=>({input:'pack/Rig/'+(l.swaps?.[e]||l.file),left:l.left,top:l.top}))
let img=await sharp({create:{width:1440,height:1440,channels:4,background:'#00000000'}}).composite(overlays).png().toBuffer()
await sharp(img).extract({left:376,top:0,width:685,height:685}).toFile('pack/Portraits/'+e+'.png')
}
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#f9e7d8';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Pyre',70,266,140,'Display',ink)
text('Legendary',1028,188,44,'Italic',ember,'right')
text('FIRE MAGE',1028,250,28,'Sans',ink,'right',5)
await draw('pack/Poses/Idle.png',-20,298,1150)
text('01',1192,102,30,'Sans',ember)
text('Expressions',1280,108,55,'Text');line(1620,91,2618,91)
for(let i=0;i<4;i++){
let center=1360+360*i
await draw('pack/Portraits/'+exp[i]+'.png',center-166,174,332)
text(['Smile','Blink','Cast','Hit'][i],center,568,34,'Italic',ink,'center')
}
text('02',1192,741,30,'Sans',ember)
text('Battle poses',1280,747,55,'Text');line(1620,729,2618,729)
for(let i=0;i<4;i++){
let center=1360+360*i
await draw('pack/Poses/'+['Attack','Flare','Detonate','Hit'][i]+'.png',center-176,890,352)
text(['Fireball','Flare','Detonate','Hit reaction'][i],center,1310,34,'Italic',ink,'center')
}
fs.writeFileSync('pack/Pyre-v2-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/Pyre-v2-Sheet.png').resize(1350).toFile('board.png')

const clips=['Idle','Attack','Flare','Detonate','Hit'],frames=[]
// WebP combines held frames. Restore the exact frame count from the delay table.
const manifest=require('./pack/Animation/clips.json')
const stacks=await Promise.all(clips.map(async n=>{
 const im=sharp('pack/Animation/'+n+'.webp',{animated:true})
 const {delay}=await im.metadata(),raw=await im.ensureAlpha().raw().toBuffer()
 const bytes=576*576*4,expanded=[]
 for(let [i,ms] of delay.entries()){
  const count=Math.round(ms/manifest.clips[n].frameMs)
  for(let j=0;j<count;j++)expanded.push(raw.subarray(i*bytes,(i+1)*bytes))
 }
 if(expanded.length!==16)throw Error('Unexpected timing '+n)
 return Buffer.concat(expanded)
}))
let sprites=stacks.map(stack=>Array.from({length:16},(_,i)=>{let can=createCanvas(576,576),ctx=can.getContext('2d'),d=ctx.createImageData(576,576);d.data.set(stack.subarray(i*576*576*4,(i+1)*576*576*4));ctx.putImageData(d,0,0);return can}))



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
if(n===1) ct.drawImage(effects[0],231+18*t,139,68,68)
else {let w=75+t*10;ct.drawImage(effects[n-1],(n===2?271:292)-w/2,(n===2?95:167)-w/2,w,w)}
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

