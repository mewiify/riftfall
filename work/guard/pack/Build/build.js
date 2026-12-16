const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces') a.sort((p,q)=>Math.floor(p.u/600)-Math.floor(q.u/600)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
parts[name]=PNG.sync.write(p)
}}
async function render(){


await cut('head',['Hair-front','Hair-back','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-fist','Arm-shield'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('fx',['Cape','Ward','Shield'])
for(const [sheet,files,x,y] of [['poses',['Attack','Protect','Hit','Brace'],673,610],['fx',['Kite','Mantle','Protect','Impact'],612,614]]){
 for(let [i,name] of files.entries()){
 if(i<2&&sheet==='fx') continue
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?1254-x:x,height:top?1254-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:8}).png().toBuffer()
 save('pack/'+(sheet==='fx'?'Spells':'Poses')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
 }}
save('pack/Spells/Shield.png',parts.Shield)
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



await part('Cape',924,242,493,440,72,'Costume',3,754)
await part('Leg-left',260,464,908,164,82,'root',0,429)
await part('Leg-right',269,739,908,88,82,'root',0,429)
await part('Arm-shield',261,846,490,84,100,'Costume',0,386)
await part('Costume',465,495,460,225,508,'root',0,607)
await part('Arm-fist',252,339,491,160,103,'Costume',-4,504)
await part('Hair-back',500,457,49,254,377,'Head',0,454)
await part('Head',416,512,127,208,381,'Costume',0,406)
await part('Hair-front',567,410,18,296,302,'Head',0,393)
await part('Shield',414,749,443,297,378,'Arm-shield',0,764)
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
psd(dir+'Guard.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})




