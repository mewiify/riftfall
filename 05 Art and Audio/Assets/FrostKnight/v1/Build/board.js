const fs=require('fs'),sharp=require('sharp'),{createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas')
const {"layers":layers}=require('./pack/Rig/layout.json')
for(let [name,file] of Object.entries({Display:'georgiab',Text:'georgia',Sans:'segoeuib',Italic:'georgiai'})) GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
const ink='#382338',ember='#466299',gold='#c98a35',vellum='#fffaf3'
async function run(){
const exp=['Smile','Blink','Cast','Hit']
const c=createCanvas(2700,1500),ctx=c.getContext('2d')
ctx.fillStyle=vellum;ctx.fillRect(0,0,c.width,c.height)
ctx.fillStyle='#dee7fa';ctx.fillRect(0,0,1110,1500)
const text=(s,x,y,size,f='Sans',col=ink,align='left',gap=0)=>{ctx.fillStyle=col;ctx.font=size+'px '+f;ctx.textAlign=align;ctx.letterSpacing=gap+'px';ctx.fillText(s,x,y)}
const line=(x,y,X,Y,color='#cdad84',w=2)=>{ctx.strokeStyle=color;ctx.lineWidth=w;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(X,Y);ctx.stroke()}
const draw=async(path,x,y,w)=>{const img=await loadImage(await sharp(path).resize(w,w,{fit:'contain',background:'#00000000'}).png().toBuffer());ctx.drawImage(img,x,y)}
text('RIFTFALL',78,100,31,'Sans',ember,'left',8);line(355,88,1038,88)
text('Frost Knight',70,240,94,'Display',ink)
text('Legendary',1028,188,37,'Italic',ember,'right')
text('EITHER ROW',1028,245,24,'Sans',ink,'right',5)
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
await draw('pack/Poses/'+['Attack','GlacierCut','IceArmor','Hit'][i]+'.png',center-177,834,354)
text(['Attack','Glacier Cut','Ice Armor','Hit reaction'][i],center,1240,34,'Italic',ink,'center')
}
fs.writeFileSync('pack/FrostKnight-v1-Sheet.png',c.toBuffer('image/png'))
await sharp('pack/FrostKnight-v1-Sheet.png').resize(1080).toFile('sheet.png')
const m=require('./motion');await m.load()
const durations=Array.from({length:48},(_,i)=>Math.round((i+1)*1000/24)-Math.round(i*1000/24)),boards=[]
const anim='pack/Animation/',meta={fps:24,sheet:[4,4],cell:256,anchor:[1197/2400,1981/2400],clips:{}}
for(let [n,len] of Object.entries(m.clips)){
 const clip=[],cells=[],dir=anim+n+'/'
 fs.mkdirSync(dir,{recursive:true})
 for(let i=0;i<len;i++){
 let buf=m.draw(n,i,1024).toBuffer('image/png')
 fs.writeFileSync(dir+String(i).padStart(2,'0')+'.png',buf)
 clip.push(await sharp(buf).resize(640).raw().toBuffer())
 }
 const indices=Array.from({length:16},(_,i)=>Math.round(i*(len-1)/15))
 let cue={Attack:7,GlacierCut:12,IceArmor:10}[n]??null
 if(cue)indices[Math.round(cue*15/35)]=cue
 for(let [i,f] of indices.entries())cells.push({input:await sharp(dir+String(f).padStart(2,'0')+'.png').resize(256).png().toBuffer(),left:i%4*256,top:(i>>2)*256})
 await sharp({create:{width:1024,height:1024,channels:4,background:'#00000000'}}).composite(cells).toFile(anim+n+'.png')
 await sharp(Buffer.concat(clip),{raw:{width:640,height:640*len,pageHeight:640,channels:4}}).webp({quality:94,effort:2,delay:durations.slice(0,len),loop:0}).toFile(anim+n+'.webp')
 meta.clips[n]={frames:len,sheetSourceIndices:indices,impactIndex:cue,loop:n==='Idle'}
}
fs.writeFileSync(anim+'clips.json',JSON.stringify(meta,null,2))
for(let i=0;i<48;i++){
 let v=createCanvas(1296,864),k=v.getContext('2d')
 for(let [j,n] of Object.keys(m.clips).entries()){
 let x=(j%3)*432,y=Math.floor(j/3)*432
 k.fillStyle=j%2?'#dedff5':'#f5f4ff';k.fillRect(x,y,432,432)
 let f=i-[0,4,7,9,19][j]
 k.drawImage(m.draw(n,f<0||f>=m.clips[n]?0:f,432),x,y-12)
 k.fillStyle=ink;k.font='23px Italic';k.textAlign='center';k.fillText(['Idle','Attack','Glacier Cut','Ice Armor','Hit reaction'][j],x+216,y+406)
 }
 k.fillStyle='#211c30';k.fillRect(864,432,432,432);k.fillStyle='#8beaff';k.font='18px Sans';k.fillText('R I F T F A L L',1080,569);k.fillStyle='#f6faff';k.font='bold 47px Display';k.fillText('Frost Knight',1080,648);k.font='20px Text';k.fillText('Legendary   /   Either row',1080,706)
 boards.push(Buffer.from(k.getImageData(0,0,1296,864).data.buffer))
}
await sharp(Buffer.concat(boards),{raw:{width:1296,height:864*48,pageHeight:864,channels:4}}).webp({quality:94,loop:0,effort:2,delay:durations}).toFile('pack/FrostKnight-v1-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
