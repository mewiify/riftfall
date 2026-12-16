const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#77519b',gold='#c98a35',vellum='#fffaf3'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
for(let e of exp){
let overlays=layers.filter(l=>['Back','Head','Hair'].includes(l.name)).map(l=>({input:'pack/Rig/'+(l.swaps?.[e]||l.file),left:l.left,top:l.top}))
let img=await sharp({create:{width:1440,height:1440,channels:4,background:'#00000000'}}).composite(overlays).png().toBuffer()
await sharp(img).extract({left:307,top:0,width:780,height:780}).toFile('pack/Portraits/'+e+'.png')
}
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#ede5f5';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Alchemist',70,266,108,'Display',ink)
text('Legendary',1028,188,44,'Italic',ember,'right')
text('BACK ROW',1028,250,28,'Sans',ink,'right',5)
await draw('pack/Poses/Idle.png',15,320,1080)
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
await draw('pack/Poses/'+['Attack','Catalyst','ToxicCloud','Hit'][i]+'.png',center-169,890,338)
text(['Attack','Catalyst','Toxic Cloud','Hit reaction'][i],center,1310,34,'Italic',ink,'center')
}
fs.writeFileSync('pack/Alchemist-v1-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/Alchemist-v1-Sheet.png').resize(1350).toFile('board.png')

const clips=['Idle','Attack','Catalyst','ToxicCloud','Hit'],frames=[]
// WebP combines held frames. Restore the exact frame count from the delay table.
const manifest=require('./pack/Animation/clips.json')
const anim=require('./animate')
await anim.load()
const names=['Idle','Attack','Catalyst','Toxic Cloud','Hit reaction']
const effects=await Promise.all(['Splash','Catalyst','ToxicCloud','Heal'].map(x=>loadImage('pack/Spells/'+x+'.png')))
const W=1080,H=736
for(let i=0;i<60;i++){
const c=createCanvas(W,H),ct=c.getContext('2d')
for(let j=0;j<6;j++){
ct.save();ct.translate(j%3*360,Math.floor(j/3)*368)
ct.beginPath();ct.rect(0,0,360,368);ct.clip()
ct.fillStyle=j%2===0?'#fff7eb':'#eae3f4';ct.fillRect(0,0,360,368)
ct.textAlign='center'
if(j===0){
ct.fillStyle='#202438';ct.fillRect(0,0,360,368)
ct.fillStyle='#edbd8f';ct.font='15px Sans';ct.letterSpacing='5px';ct.fillText('RIFTFALL',180,91)
ct.letterSpacing='0px';ct.fillStyle='#fff0da';ct.font='49px Display';ct.fillText('Alchemist',180,188)
ct.fillStyle='#edbd8f';ct.font='23px Italic';ct.fillText('Legendary back row',180,246)
for(let k=0;k<3;k++)ct.drawImage(effects[k],87+k*64,270,58,58)
}else{
const n=j-1,ms=i*40-[0,270,525,690,1320][n],delay=manifest.clips[clips[n]].frameMs
const frame=ms/delay
const active=frame>=0&&frame<16
ct.imageSmoothingQuality='high'
ct.drawImage(anim.draw(clips[n],active?frame:0,true),-3,-10,360,360)
const cue=manifest.clips[clips[n]].releaseFrame
if(cue&&ms>=0){
 const time=ms-(cue-1)*delay
 if(time>=0&&time<460){
 const t=time/460,w=(n===3?190:110)*(0.6+t),x=n===1?53:n===3?280:170
 ct.save();ct.globalAlpha=Math.min(1,1.6-1.6*t);ct.drawImage(effects[n===1?0:n===3?2:3],x-w/2,(n===2?207:120)-42*t-w/2,w,w);ct.restore()
 }
}
ct.fillStyle=ink;ct.font='24px Italic';ct.fillText(names[n],180,345)
}
ct.restore()
}
frames.push(Buffer.from(ct.getImageData(0,0,W,H).data.buffer))
}
await sharp(Buffer.concat(frames),{raw:{width:W,height:H*60,pageHeight:H,channels:4}}).webp({quality:91,loop:0,effort:2,delay:Array(60).fill(40)}).toFile('pack/Alchemist-v1-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})





