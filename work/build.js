const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
parts[name]=PNG.sync.write(p)
}}
async function render(){
await cut('hair',['Hair-back','Hair-front','Head'])
await cut('body',['Costume','Arm-cast','Arm-grip','Leg-right','Leg-left'])
await cut('props',['Detonation','Staff','Projectile','Palm-flame'])
for(let name of ['Detonation','Projectile','Palm-flame']) save('pack/Spells/'+name+'.png',parts[name])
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
await part('Hair-back',920,252,218,460,300,'Head',0,925)
await part('Leg-left',146,581,981,101,35,'root')
await part('Leg-right',146,738,981,46,35,'root')
await part('Staff',286,195,76,171,719,'Arm-grip',-10)
await part('Arm-grip',285,333,735,222,77,'Costume')
await part('Arm-cast',323,837,685,54,112,'Costume')
await part('Costume',447,496,635,224,239,'root')
await part('Head',409,514,300,205,348,'Costume')
await part('Hair-front',633,407,46,314,271,'Head')
await part('Palm-flame',125,1060,525,63,145,'Arm-cast')
await cut('faces',['Blink','Cast','Hit'])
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
psd(dir+'Pyre.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})

