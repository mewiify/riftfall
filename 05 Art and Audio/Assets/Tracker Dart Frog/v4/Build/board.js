const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#5c663d',gold='#c98a35',vellum='#fffaf1'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
for(let e of exp){
let overlays=layers.filter(l=>['Costume','Head','Back','Hair','Far'].includes(l.name)).map(l=>({input:'pack/Rig/'+(l.swaps?.[e]||l.file),left:l.left-319,top:l.top}))
await sharp({create:{width:880,height:1300,channels:4,background:'#00000000'}}).composite(overlays).png().toBuffer().then(b=>sharp(b).extract({left:0,top:0,width:880,height:702}).toFile('pack/Portraits/'+e+'.png'))
}
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#e2e7d6';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Tracker',66,253,137,'Display',ink)
text('Rare',1048,188,44,'Italic',ember,'right')
text('BACK ROW',1028,250,28,'Sans',ink,'right',5)
await draw('pack/Rig/Assembled.png',-20,298,1150)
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
await draw('pack/Poses/'+['Attack','Charge','Ability','Hit'][i]+'.png',center-176,890,352)
text(['Poison sweep','Charge','Volley','Hit reaction'][i],center,1310,34,'Italic',ink,'center')
}
fs.writeFileSync('pack/Tracker-v4-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/Tracker-v4-Sheet.png').resize(1350).toFile('board.png')

const clips=['Idle','Attack','Ability','Hit'],frames=[]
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



for(let i=0;i<48;i++){

const c=createCanvas(980,1070),ct=c.getContext('2d')
ct.fillStyle='#2c2235';ct.fillRect(0,0,980,1070)
ct.fillStyle='#d3e9a3';ct.font='19px Sans';ct.letterSpacing='4px';ct.fillText('RIFTFALL',45,54)
ct.letterSpacing='0px';ct.font='46px Display';ct.fillStyle='#fff5e6';ct.textAlign='center';ct.fillText('Tracker',490,59)
ct.textAlign='right';ct.fillStyle='#d3e9a3';ct.font='21px Italic';ct.fillText('Rare   /   Back row',934,54)
for(let j=0;j<4;j++){
const index=Math.floor((i*50-[0,310,675,1320][j])/manifest.clips[clips[j]].frameMs)
ct.save();ct.translate(j%2*490,90+Math.floor(j/2)*490)
ct.beginPath();ct.rect(0,0,490,490);ct.clip()
ct.fillStyle=(j===1||j===2)?'#e2e7d6':'#fffaf1';ct.fillRect(0,0,490,490)
ct.drawImage(sprites[j][index>=0&&index<16?index:0],-5,-23,500,500)
ct.textAlign='center';ct.fillStyle=ink;ct.font='29px Italic';ct.fillText(['Idle','Poison sweep','Volley','Hit reaction'][j],245,463);ct.restore()
}
frames.push(c.getContext('2d').getImageData(0,0,980,1070).data)
}
await sharp(Buffer.concat(frames.map(x=>Buffer.from(x.buffer))),{raw:{width:980,height:1070*48,pageHeight:1070,channels:4}}).webp({quality:90,loop:0,effort:2,delay:Array(48).fill(50)}).toFile('pack/Tracker-v4-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
