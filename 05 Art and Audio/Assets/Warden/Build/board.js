const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#266275',gold='#c98a35',vellum='#fffaf1'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
for(let e of exp){
let overlays=layers.filter(l=>['Hair','Head','Helmet'].includes(l.name)).map(l=>({input:'pack/Rig/'+(l.swaps?.[e]||l.file),left:l.left-320,top:l.top-29}))
await sharp({create:{width:800,height:800,channels:4,background:'#00000000'}}).composite(overlays).png().toFile('pack/Portraits/'+e+'.png')
}
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#dfeaec';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Warden',70,266,140,'Display',ink)
text('Epic',1028,188,44,'Italic',ember,'right')
text('GUARDIAN',1028,250,28,'Sans',ink,'right',5)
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
await draw('pack/Poses/'+['Attack','Taunt','Bulwark','Hit'][i]+'.png',center-176,890,352)
text(['Shield bash','Taunt','Bulwark','Hit reaction'][i],center,1310,34,'Italic',ink,'center')
}
fs.writeFileSync('pack/Warden-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/Warden-Sheet.png').resize(1350).toFile('board.png')

const clips=['Idle','Attack','Taunt','Bulwark','Hit'],frames=[]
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
await sharp(Buffer.concat(frames.map(x=>Buffer.from(x.buffer))),{raw:{width:1200,height:800*48,pageHeight:800,channels:4}}).webp({quality:87,loop:0,effort:2,delay:Array(48).fill(50)}).toFile('pack/Warden-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})

