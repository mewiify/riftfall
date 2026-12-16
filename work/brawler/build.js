const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a,ids}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces') a.sort((p,q)=>Math.floor(p.u/512)-Math.floor(q.u/512)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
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


await cut('head',['Cast','Hit','Blink','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Shoulder-left','Shoulder-right'])
await cut('arms',['Punch','Forearm','SlamFist','Upper','Raise','Arm-far'])
await cut('cloth',['Cape','Smile','Plume'])
fs.copyFileSync('pack/Concepts/Brawler-v1.png','pack/Poses/Idle.png')
for(let sheet of ['poses','fx']){
const names=sheet==='poses'?['Attack','Fury','Slam','Hit']:['Sweep','Halo','Rupture','Knuckle']
for(let [i,n] of names.entries()){
const b=await sharp('src/'+sheet+'.png').extract({left:i%2*768,top:i>1?505:0,width:768,height:i>1?519:505}).png().toBuffer()
await sharp(b).trim({threshold:15}).toFile('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+n+'.png')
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




await part('Cape',617,271,532,410,48,'Costume',0,705)
await part('Leg-left',251,476,967,153,66,'root',0,370)
await part('Leg-right',248,862,967,88,62,'root',0,370)
await part('Arm-far',214,927,643,53,68,'Costume',0,393)
await part('Shoulder-right',188,877,580,87,86,'Costume',0,178)
await part('Costume',558,537,492,263,414,'root',0,658)
await part('Upper',157,508,605,92,60,'Costume',0,225)
await part('Shoulder-left',286,450,514,150,151,'Upper',0,243)
await part('Plume',405,424,74,370,152,'Head',0,456)
await part('Head',429,607,183,199,344,'Costume',0,374)
await part('Forearm',216,486,721,78,86,'Upper',0,298)
const arm=rig.layers.find(p=>p.name==='Forearm')
arm.swaps={};arm.pivots={}
for(let [n,w,h,x,y] of [['Punch',447,248,88,123],['Raise',192,365,83,298],['SlamFist',246,490,106,76]]){
arm.swaps[n]='Parts/'+n+'.png';arm.pivots[n]=[x,y]
await sharp(parts[n]).resize(w,h,{fit:'fill'}).toFile(dir+arm.swaps[n])
}
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Smile','Hit']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}
rig.effects={Sweep:'../Spells/Sweep.png',Halo:'../Spells/Halo.png',Rupture:'../Spells/Rupture.png'}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Brawler-v1.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})






