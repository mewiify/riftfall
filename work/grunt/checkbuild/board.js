const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#76493b',gold='#c98a35',vellum='#fffaf3'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#ede3db';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Grunt',70,266,132,'Display',ink)
text('Enemy',1028,188,44,'Italic',ember,'right')
text('FRONTLINE',1028,250,28,'Sans',ink,'right',5)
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
for(let i=0;i<3;i++){
let center=1418+475*i
await draw('pack/Poses/'+['Attack','Lunge','Hit'][i]+'.png',center-220,823,440)
text(['Slash','Lunge','Hit reaction'][i],center,1310,34,'Italic',ink,'center')
}
fs.writeFileSync('pack/Grunt-v1-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/Grunt-v1-Sheet.png').resize(1080).toFile('sheet.png')
const m=require('./motion');await m.load()
const durations=Array.from({length:48},(_,i)=>Math.round((i+1)*1000/24)-Math.round(i*1000/24)),boards=[]
const anim='pack/Animation/',meta={fps:24,sheet:[4,4],cell:256,anchor:[1126/2048,1812/2048],clips:{}}
for(let [n,len] of Object.entries(m.clips)){
 const clip=[],cells=[],dir=anim+n+'/'
 fs.mkdirSync(dir,{recursive:true})
 for(let i=0;i<len;i++){
 let buf=m.draw(n,i,1024).toBuffer('image/png')
 fs.writeFileSync(dir+String(i).padStart(2,'0')+'.png',buf)
 clip.push(await sharp(buf).resize(640).raw().toBuffer())
 }
 const indices=Array.from({length:16},(_,i)=>Math.round(i*(len-1)/15))
 if(len===36)indices[3]=7
 for(let [i,f] of indices.entries())cells.push({input:await sharp(dir+String(f).padStart(2,'0')+'.png').resize(256).png().toBuffer(),left:i%4*256,top:(i>>2)*256})
 await sharp({create:{width:1024,height:1024,channels:4,background:'#00000000'}}).composite(cells).toFile(anim+n+'.png')
 await sharp(Buffer.concat(clip),{raw:{width:640,height:640*len,pageHeight:640,channels:4}}).webp({quality:94,effort:2,delay:durations.slice(0,len),loop:0}).toFile(anim+n+'.webp')
 meta.clips[n]={frames:len,sheetSourceIndices:indices,impactIndex:len===36?7:null,loop:n==='Idle'}
}
fs.writeFileSync(anim+'clips.json',JSON.stringify(meta,null,2))
for(let i=0;i<48;i++){
 let v=createCanvas(864,864),k=v.getContext('2d')
 for(let [j,n] of Object.keys(m.clips).entries()){
 let x=(j%2)*432,y=(j>>1)*432
 k.fillStyle=['#f4e7d8','#dfd4d1','#dfd4d1','#f4e7d8'][j];k.fillRect(x,y,432,432)
 let f=i-[0,4,9,19][j]
 k.drawImage(m.draw(n,f<0||f>=m.clips[n]?0:f,432),x,y-12)
 k.fillStyle=ink;k.font='23px Italic';k.textAlign='center';k.fillText(['Idle','Slash','Lunge','Hit reaction'][j],x+216,y+406)
 }
 boards.push(Buffer.from(k.getImageData(0,0,864,864).data.buffer))
}
await sharp(Buffer.concat(boards),{raw:{width:864,height:864*48,pageHeight:864,channels:4}}).webp({quality:94,loop:0,effort:2,delay:durations}).toFile('pack/Grunt-v1-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
