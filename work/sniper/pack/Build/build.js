const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces'||sheet==='head') a.sort((p,q)=>Math.floor(p.u/600)-Math.floor(q.u/600)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
if(sheet==='cloth')for(let i=3;i<p.data.length;i+=4)p.data[i]=Math.max(0,Math.min(255,(p.data[i]-90)*1.55))
parts[name]=PNG.sync.write(p)
}}
async function render(){



await cut('head',['Hair','Back','Head','Owl'])
await cut('body',['Costume','Leg-right','Leg-left','Near','Far'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('cloth',['Gloves','Cape-left','Cape-right'])
for(let [sheet,files,x,y] of [['poses',['Attack','LineUp','LongShot','Hit'],625,597],['fx',['LineUp','LongShot','Feather','Impact'],590,611]]){
 const meta=await sharp('src/'+sheet+'.png').metadata()
 for(let [i,name] of files.entries()){
 if(!name)continue
 if(sheet==="fx" && i>1)x=610;const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?meta.width-x:x,height:top?meta.height-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:22}).png().toBuffer()
 save('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
 }}

let layers=[],rig={width:W,height:H,origin:[720,1337],layers:[]}
async function part(name,width,left,top,px,py,parent,angle=0,height=null){
let m=await sharp(parts[name]).metadata(),h=height||Math.round(m.height/m.width*width)
let src=await sharp(parts[name]).resize(width,h,{fit:'fill'}).png().toBuffer()
let {data:input,info}=await sharp(src).rotate(angle,{background:'#00000000'}).png().toBuffer({resolveWithObject:true})
let dx=px-width/2,dy=py-h/2,rad=angle*Math.PI/180;
let ax=Math.round(info.width/2+dx*Math.cos(rad)-dy*Math.sin(rad)),ay=Math.round(info.height/2+dx*Math.sin(rad)+dy*Math.cos(rad))
left+=px-ax;top+=py-ay
let file='Parts/'+name+'.png'
save(dir+file,input)
layers.push({name,left,top,input})
rig.layers.push({name,file,z:layers.length,parent,left,top,width:info.width,height:info.height,pivot:[ax,ay],canvasPivot:[left+ax,top+ay]})
}




await part('Cape-left',524,87,540,431,69,'Costume',0,641)
await part('Cape-right',381,750,555,50,70,'Costume',0,627)
await part('Leg-left',250,421,830,160,60,'root',0,510)
await part('Leg-right',257,706,831,71,56,'root',0,505)
await part('Far',237,773,575,62,55,'Costume',0,372)
await part('Costume',441,477,479,221,398,'root',0,531)
await part('Near',282,357,526,157,63,'Costume',0,284)
await part('Back',550,408,94,312,385,'Head',0,465)
await part('Head',378,546,224,166,315,'Costume',0,379)
await part('Hair',643,374,37,349,395,'Head',0,450)
await part('Owl',250,349,279,164,293,'Costume',0,374)
await part('Gloves',921,431,587,185,170,'Costume',30,212)
rig.joints={Near:{cuff:[248,239],hand:[185,170]},Far:{cuff:[204,330],hand:[517,163]}}
await sharp(parts.Gloves).resize(921,212,{fit:'fill'}).toFile(dir+'Parts/Hands.png')
rig.layers.at(-1).runtime={file:'Parts/Hands.png',pivot:[185,170],width:921,height:212,left:431,top:587,angle:30}
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Hit','Smile']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Sniper-v1.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})









