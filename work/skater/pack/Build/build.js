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


await cut('faces',['Head','Blink','Cast','Hit'])
await cut('body',['Costume','Leg-left','Leg-right','Catcher','Blocker'])
await cut('hair',['Hair-back','Hair-front','Mask'])
await cut('gear',['Smile','Reach','Grip','Stick'])
fs.copyFileSync('pack/Concepts/Skater-v1.png','pack/Poses/Idle.png')
for(let sheet of ['poses','fx']){
const names=sheet==='poses'?['Attack','Glide','Windup','Hit']:['Sweep','Chill','Skates','Puck']
const boxes=sheet==='poses'?[[0,0,822,512],[822,0,714,512],[0,512,775,512],[775,512,761,512]]:[[0,0,900,495],[900,0,636,570],[0,507,760,517],[765,610,771,414]]
for(let [i,n] of names.entries()){
const [left,top,width,height]=boxes[i]
const b=await sharp('src/'+sheet+'.png').extract({left,top,width,height}).png().toBuffer()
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




await part('Hair-back',770,397,48,397,445,'Head',0,579)
await part('Leg-left',391,380,831,239,83,'root',0,506)
await part('Leg-right',302,753,831,82,81,'root',0,506)
await part('Costume',440,552,470,204,436,'root',0,576)
await part('Head',345,624,195,166,302,'Costume',0,329)
await part('Hair-front',625,486,135,309,272,'Head',0,402)
await part('Mask',460,563,102,231,181,'Head',0,248)
await part('Stick',795,314,484,274,323,'Blocker',0,669)
await part('Catcher',311,866,546,71,78,'Costume',0,412)
await part('Blocker',288,440,514,177,75,'Costume',0,415)
const arm=rig.layers.find(p=>p.name==='Catcher')
arm.swaps={};arm.pivots={}
for(let [n,w,h,x,y] of [['Reach',408,273,75,136],['Grip',372,254,77,73]]){
arm.swaps[n]='Parts/'+n+'.png';arm.pivots[n]=[n==='Reach'?333:x,y]
await sharp(parts[n]).flop(n==='Reach').resize(w,h,{fit:'fill'}).toFile(dir+arm.swaps[n])
}
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Smile','Hit']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}
const near=rig.layers.find(p=>p.name==='Blocker');near.swaps={Reach:arm.swaps.Reach};near.pivots={Reach:[333,136]};delete arm.swaps.Reach;delete arm.pivots.Reach;rig.contacts={Stick:[274,323],Blocker:[148,293],secondOnStick:[468,563],Grip:[317,186]};rig.effects={Sweep:'../Spells/Sweep.png',Skates:'../Spells/Skates.png'}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Skater-v1.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})






