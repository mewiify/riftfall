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



await cut('head',['Helmet','Hair','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-fist','Arm-shield'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('fx',['Barrier','Cape','Bull','Shield'])
await cut('extras',['Raised'])
for(let [sheet,files,x,y] of [['poses',['Attack','Taunt','Bulwark','Hit'],612,628],['fx',[null,null,'Taunt','Bulwark'],631,649],['extras',[null,'Impact'],940,786]]){
 const meta=await sharp('src/'+sheet+'.png').metadata()
 for(let [i,name] of files.entries()){
 if(!name)continue
 if(sheet==="poses"&&i<2)x=632;else if(sheet==="poses")x=609;const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?meta.width-x:x,height:top?meta.height-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:22}).png().toBuffer()
 save('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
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




await part('Cape',940,175,514,566,64,'Costume',0,751)
await part('Leg-left',315,427,850,190,73,'root',0,489)
await part('Leg-right',318,754,853,104,63,'root',0,481)
await part('Arm-shield',315,828,363,107,155,'Costume',0,474)
await part('Costume',481,504,424,233,419,'root',0,609)
await part('Arm-fist',321,359,335,188,174,'Costume',0,563)
await part('Hair',476,511,151,249,294,'Head',0,366)
await part('Head',341,586,191,172,282,'Costume',0,335)
await part('Helmet',559,486,38,277,295,'Head',0,393)
await part('Shield',457,766,361,309,402,'Arm-shield',0,898)
rig.raised={file:'Parts/Raised.png',parent:'Costume',canvasPivot:[547,509],pivot:[375,167],width:499,height:398}
await sharp(parts.Raised).resize(rig.raised.width,rig.raised.height,{fit:'fill'}).toFile(dir+rig.raised.file)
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
psd(dir+'Warden-v3.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})







