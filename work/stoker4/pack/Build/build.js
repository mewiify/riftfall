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


await cut('hair',['Back','Hair','Head'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('body',['Costume','Leg-right','Leg-left','Grip','Sleeve'])
await cut('gear',['Furnace','Anvil','Hammer','Reach'])
save(dir+'Parts/Anvil.png',parts.Anvil)
save(dir+'Parts/Reach.png',parts.Reach)
fs.copyFileSync('pack/Concepts/Stoker-v4.png','pack/Poses/Idle.png')
for(let sheet of ['poses','fx']){
const names=sheet==='poses'?['Attack','Forge','Empowered','Hit']:['Sweep','Spiral','Flame','Burst']
for(let [i,n] of names.entries()){
const b=await sharp('src/'+sheet+'.png').extract({left:i%2*768,top:i>1?481:0,width:768,height:i>1?543:481}).png().toBuffer()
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





await part('Furnace',433,140,850,216,469,'root',0,480)
await part('Leg-left',251,461,921,170,60,'root',0,416)
await part('Leg-right',279,859,925,80,60,'root',0,406)
await part('Sleeve',229,902,587,50,68,'Costume',0,374)
await part('Costume',588,518,491,282,330,'root',0,710)
await part('Hammer',1096,171,295,286,243,'Grip',-10,459)
await part('Back',560,451,58,340,442,'Head',0,493)
await part('Head',461,553,186,238,314,'Costume',0,365)
await part('Hair',670,421,20,370,480,'Head',0,414)
await part('Grip',327,376,465,266,147,'Costume',0,276)
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Smile','Hit']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}
rig.effects={Sweep:'../Spells/Sweep.png',Spiral:'../Spells/Spiral.png',Flame:'../Spells/Flame.png',Burst:'../Spells/Burst.png',Anvil:'Parts/Anvil.png'}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Stoker-v4.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})






