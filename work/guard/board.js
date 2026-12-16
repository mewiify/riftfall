const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#705383',gold='#c98a35',vellum='#fffaf3'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
for(let e of exp){
let overlays=layers.filter(l=>['Hair-back','Head','Hair-front'].includes(l.name)).map(l=>({input:'pack/Rig/'+(l.swaps?.[e]||l.file),left:l.left-367,top:l.top-6}))
await sharp({create:{width:670,height:670,channels:4,background:'#00000000'}}).composite(overlays).png().toFile('pack/Portraits/'+e+'.png')
}
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#ece6f3';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Guard',70,266,140,'Display',ink)
text('Common',1028,188,44,'Italic',ember,'right')
text('FRONTLINE',1028,250,28,'Sans',ink,'right',5)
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
await draw('pack/Poses/'+['Attack','Protect','Hit','Brace'][i]+'.png',center-176,890,352)
text(['Shield bash','Protect','Hit reaction','Brace'][i],center,1310,34,'Italic',ink,'center')
}
fs.writeFileSync('pack/Guard-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/Guard-Sheet.png').resize(1350).toFile('board.png')

const clips=['Idle','Attack','Protect','Hit'],frames=[]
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


const fire=await loadImage('pack/Spells/Protect.png'),coal=await loadImage('pack/Spells/Impact.png')
for(let i=0;i<48;i++){
const c=createCanvas(960,960),ct=c.getContext('2d')
for(let j=0;j<4;j++){
const index=[Math.floor(i/3),Math.floor((i-10)/.9),Math.floor((i-6)/1.2),Math.floor((i-14)/.6)][j]
ct.save();ct.translate(j%2*480,Math.floor(j/2)*480)
ct.beginPath();ct.rect(0,0,480,480);ct.clip()
ct.fillStyle=(j===1||j===2)?'#ece6f3':'#fffaf3';ct.fillRect(0,0,480,480)
ct.drawImage(sprites[j][index>=0&&index<16?index:0],0,-26,480,480)
if(j===1&&index>=7&&index<11){ct.globalAlpha=1-(index-7)/4;ct.drawImage(coal,367,159,110,110)}
if(j===2&&index>=8&&index<15){ct.globalAlpha=Math.min(1,(15-index)/4);ct.drawImage(fire,154,141,222,222)}
ct.globalAlpha=1
ct.textAlign='center';ct.fillStyle=ink;ct.font='26px Italic';ct.fillText(['Idle','Shield bash','Protect','Hit reaction'][j],240,450);ct.restore()
}
frames.push(c.getContext('2d').getImageData(0,0,960,960).data)
}
await sharp(Buffer.concat(frames.map(x=>Buffer.from(x.buffer))),{raw:{width:960,height:960*48,pageHeight:960,channels:4}}).webp({quality:90,loop:0,effort:2,delay:Array(48).fill(50)}).toFile('pack/Guard-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})


