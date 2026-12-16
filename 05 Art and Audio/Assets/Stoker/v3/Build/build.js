const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a,ids}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces') a.sort((p,q)=>Math.floor(p.u/600)-Math.floor(q.u/600)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
for(let r=0;r<h;r++)for(let c=0;c<w;c++){
let index=(r+y)*im.width+c+x
if(ids[index]===b.i)continue
let adjacent=false
for(let u=-2;u<=2;u++)for(let v=-2;v<=2;v++)if(ids[index+u*im.width+v]===b.i)adjacent=true
if(!adjacent)p.data[4*(r*w+c)+3]=0
}
parts[name]=PNG.sync.write(p)
}}
async function render(){


await cut('head',['Hair-back','Hair-front','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-grip','Arm-cast'])
await cut('faces',['Blink','Cast','Hit','Throw'])
await cut('props',['Boiler','Shovel','Fireball','Smoke','Flame','Coal'])
fs.copyFileSync('pack/Concepts/Stoker-v3.png','pack/Poses/Idle.png')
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



await part('Smoke',231,1076,134,51,168,'Boiler',0,186)
await part('Boiler',696,503,288,303,494,'Costume',0,655)
await part('Shovel',222,232,223,115,489,'Arm-grip',-11,1060)
await part('Leg-left',230,481,988,149,54,'root',0,349)
await part('Leg-right',232,778,988,68,54,'root',0,349)
await part('Hair-back',537,421,96,280,416,'Head',0,552)
await part('Costume',471,478,578,232,403,'root',0,492)
await part('Arm-cast',208,821,651,48,54,'Costume',0,264)
await part('Flame',181,174,49,81,234,'Shovel',0,250)
await part('Arm-grip',367,290,622,293,74,'Costume',0,189)
await part('Head',415,529,255,192,339,'Costume',0,360)
await part('Hair-front',627,412,50,306,266,'Head',0,456)
const arm=rig.layers.find(p=>p.name==='Arm-cast')
arm.throwPivot=[54,114]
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
psd(dir+'Stoker-v3.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})




