const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#764188',gold='#c98a35',vellum='#fffaf1'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
for(let e of exp){
let overlays=layers.filter(l=>['Hood','Head','Hair-front','Hood-rim','Side-locks'].includes(l.name)).map(l=>({input:'pack/Rig/'+(l.swaps?.[e]||l.file),left:l.left-268,top:l.top+14}))
await sharp({create:{width:800,height:800,channels:4,background:'#00000000'}}).composite(overlays).png().toFile('pack/Portraits/'+e+'.png')
}
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#ebe1f0';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Tracker',70,266,155,'Display',ink)
text('Rare',1028,188,44,'Italic',ember,'right')
text('DART FROG',1028,250,28,'Sans',ink,'right',5)
await draw('pack/Poses/Idle.png',15,306,1110)
text('01',1192,102,30,'Sans',ember)
text('Expressions',1280,108,55,'Text');line(1620,91,2618,91)
for(let i=0;i<4;i++){
let center=1360+360*i
await draw('pack/Portraits/'+exp[i]+'.png',center-166,174,332)
text(['Smile','Blink','Cast','Hit'][i],center,568,34,'Italic',ink,'center')
}
text('02',1192,741,30,'Sans',ember)
text('Battle poses',1280,747,55,'Text');line(1620,729,2618,729)
for(let i=0;i<3;i++){
let center=1412+494*i
await draw('pack/Poses/'+['Attack','Ability','Hit'][i]+'.png',center-240,830,480)
text(['Dew shot','Volley','Hit reaction'][i],center,1390,37,'Italic',ink,'center')
}
fs.writeFileSync('pack/Tracker-v3-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/Tracker-v3-Sheet.png').resize(1350).toFile('board.png')
const clips=['Idle','Attack','Ability','Hit'],frames=[]
const manifest=require('./pack/Animation/clips.json')
const stacks=await Promise.all(clips.map(async n=>{
const im=sharp('pack/Animation/'+n+'.webp',{animated:true})
const {delay}=await im.metadata(),raw=await im.ensureAlpha().raw().toBuffer()
const bytes=576*576*4,expanded=[]
for(let [k,d] of delay.entries())for(let j=0;j<Math.round(d/manifest.clips[n].frameMs);j++)expanded.push(raw.subarray(k*bytes,(k+1)*bytes))
return Buffer.concat(expanded)
}))
const projectile=await loadImage('pack/Spells/Projectile.png'),fire=await loadImage('pack/Spells/Volley.png')
let sprites=stacks.map(stack=>Array.from({length:16},(_,i)=>{let can=createCanvas(576,576),ctx=can.getContext('2d'),d=ctx.createImageData(576,576);d.data.set(stack.subarray(i*576*576*4,(i+1)*576*576*4));ctx.putImageData(d,0,0);return can}))
for(let i=0;i<48;i++){
const frame=createCanvas(960,960),ct=frame.getContext('2d')
ct.fillStyle='#fff8ed';ct.fillRect(0,0,960,960)
ct.fillStyle='#ede3f2';ct.fillRect(480,0,480,480);ct.fillRect(0,480,480,480)
for(let j=0;j<4;j++){
let x=480*(j%2),y=480*(j>>1),idx=Math.floor((i*50-[0,400,240,1110][j])/manifest.clips[clips[j]].frameMs)
ct.save();ct.translate(x,y);ct.beginPath();ct.rect(0,0,480,480);ct.clip()
ct.drawImage(sprites[j][idx>=0&&idx<16?idx:0],-6,-21,480,480)
if(j===1&&idx>=7&&idx<=12)ct.drawImage(projectile,350+29*(idx-7),191-8*Math.sin((idx-7)*.9),73,73)
if(j===2&&i>=18&&i<=24)ct.drawImage(fire,328+22*(i-18),101-20*(i-18),105,82)
ct.textAlign='center';ct.fillStyle=ink;ct.font='24px Italic';ct.fillText(['Idle','Dew shot','Volley','Hit reaction'][j],240,452)
ct.restore()
}
frames.push(Buffer.from(ct.getImageData(0,0,960,960).data.buffer))
}
await sharp(Buffer.concat(frames),{raw:{width:960,height:960*48,pageHeight:960,channels:4}}).webp({quality:88,loop:0,effort:3,delay:Array(48).fill(50)}).toFile('pack/Tracker-v3-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
