const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a,ids}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces') a.sort((p,q)=>Math.floor(p.u/600)-Math.floor(q.u/600)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
// A rectangular staff slot overlaps the tips of the back hair on the gear atlas.
// Route pixels to the nearest connected sprite before exporting the layers.
if(sheet==='gear'||sheet==='body')for(let v=0;v<h;v++)for(let u=0;u<w;u++){
let index=(v+y)*im.width+u+x
if(!p.data[4*(v*w+u)+3])continue
let keep=ids[index]===b.i
if(!ids[index])for(let dy=-3;dy<=3&&!keep;dy++)for(let dx=-3;dx<=3;dx++)if(ids[index+dy*im.width+dx]===b.i){keep=true;break}
if(!keep)p.data.fill(0,4*(v*w+u),4*(v*w+u+1))
}
parts[name]=PNG.sync.write(p)
}}
async function render(){



await cut('head',['Hair-front','Head','Crown'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-grip','Arm-cast'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('gear',['Hair-back','Cape','Staff'])
for(const [sheet,files,x,y] of [['poses',['Attack','Flare','Detonate','Hit'],626,622],['fx',['Palm','Projectile','Flare','Detonate'],602,610]]){
 for(let [i,name] of files.entries()){
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?1254-x:x,height:top?1254-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:20}).png().toBuffer()
 if(name==='Palm')parts.Palm=out
 save('pack/'+(sheet==='fx'?'Spells':'Poses')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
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




await part('Hair-back',1050,190,172,534,246,'Head',0,958)
await part('Cape',845,299,563,428,76,'Costume',0,604)
await part('Leg-left',205,520,894,136,85,'root',0,443)
await part('Leg-right',210,763,894,61,85,'root',0,443)
await part('Arm-cast',337,851,538,70,145,'Costume',0,278)
await part('Staff',259,221,82,146,593,'Arm-grip',-7,1230)
await part('Arm-grip',320,317,615,259,103,'Costume',0,249)
await part('Costume',486,478,519,242,414,'root',0,503)
await part('Head',367,534,191,192,345,'Costume',0,384)
await part('Hair-front',652,417,135,344,225,'Head',0,345)
await part('Crown',157,692,26,79,163,'Hair-front',0,176)
await part('Palm',120,1051,386,58,150,'Arm-cast',0,160)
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
psd(dir+'Pyre-v2.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})






