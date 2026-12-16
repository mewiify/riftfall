const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces') a.sort((p,q)=>Math.floor(p.u/600)-Math.floor(q.u/600)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
if(name==='Costume')for(let row=0;row<170;row++)p.data.fill(0,(row*w+w-41)*4,(row+1)*w*4)
parts[name]=PNG.sync.write(p)
}}
async function render(){


await cut('head',['Hair-back','Hair-front','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-grip','Arm-cast'])
await cut('faces',['Blink','Cast','Hit','Throw'])
await cut('props',['Boiler','Shovel','Fireball','Flame'])
for(const [n,left,top,width,height] of [['Smoke',1105,335,340,230],['Coal',1080,580,355,159],['Fireball',986,745,495,241]]){
parts[n]=await sharp('src/props.png').extract({left,top,width,height}).png().toBuffer()
}
for(let name of ['Flame','Smoke','Coal','Fireball'])save('pack/Spells/'+name+'.png',parts[name])
for(let [i,n] of ['Attack','Empowered','Hit','Cheer'].entries()){
 await sharp('src/poses.png').extract({left:i%2*627,top:(i>>1)*627,width:627,height:627}).toFile('pack/Poses/'+n+'.png')
}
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



await part('Boiler',690,455,310,304,509,'Costume',0,655)
await part('Smoke',226,1007,171,71,155,'Boiler',0,155)
await part('Leg-left',185,529,994,120,45,'root',0,343)
await part('Leg-right',205,750,994,74,45,'root',0,343)
await part('Hair-back',610,424,117,305,399,'Head',0,529)
await part('Costume',397,528,602,198,392,'root',0,502)
await part('Arm-cast',212,851,663,48,54,'Costume',0,258)
await part('Shovel',209,254,132,105,592,'Arm-grip',-10,1090)
await part('Flame',147,175,74,74,188,'Shovel',0,204)
await part('Arm-grip',351,307,646,293,74,'Costume',0,148)
await part('Head',449,511,281,219,344,'Costume',0,370)
await part('Hair-front',662,399,80,331,269,'Head',0,486)
const arm=rig.layers.find(p=>p.name==='Arm-cast')
arm.swaps={Throw:'Parts/Throw.png'}
await sharp(parts.Throw).resize(395,186,{fit:'fill'}).toFile(dir+arm.swaps.Throw)
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Hit']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Stoker.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})


