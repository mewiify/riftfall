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


await cut('head',['Hair-back','Hair-front','Head'])
await cut('body',['Costume','Leg-right','Leg-left','Arm-grip','Arm-rest'])
await cut('faces',['Blink','Cast','Startled','Hit'])
await cut('props',['Cape','Throw','Potion','Jewel'])
fs.copyFileSync('pack/Concepts/Herbalist-v1.png','pack/Poses/Idle.png')
for(let name of ['Potion','Jewel'])save('pack/Spells/'+name+'.png',parts[name])
// Remove the translucent background haze before packing individual effect regions.
const fx=PNG.sync.read(fs.readFileSync('src/fx.png'))
for(let i=3;i<fx.data.length;i+=4)fx.data[i]=Math.round(Math.max(0,Math.min(255,(fx.data[i]-177)*3.5)))
const clean=PNG.sync.write(fx)
for(let [n,left,top,width,height] of [['Seal',0,0,890,467],['Ivy',891,0,645,490],['Regen',0,471,570,553],['Dew',580,540,956,484]]){
parts[n]=await sharp(clean).extract({left,top,width,height}).png().toBuffer().then(b=>sharp(b).trim({threshold:12}).png().toBuffer())
save('pack/Spells/'+n+'.png',parts[n])
}
for(let [i,n] of ['Prepare','Attack','Regen','Hit'].entries()){
await sharp('src/poses.png').extract({left:i%2*768,top:i>1?471:0,width:768,height:i>1?553:471}).png().toBuffer().then(b=>sharp(b).trim({threshold:12}).toFile('pack/Poses/'+n+'.png'))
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




await part('Cape',872,275,560,447,120,'Costume',0,660)
await part('Leg-left',225,491,936,135,44,'root',0,401)
await part('Leg-right',220,768,936,76,44,'root',0,401)
await part('Hair-back',810,299,47,442,510,'Head',0,875)
await part('Arm-rest',234,884,633,60,57,'Costume',0,300)
await part('Costume',546,493,539,250,422,'root',0,590)
await part('Arm-grip',273,438,592,210,73,'Costume',0,249)
await part('Head',375,551,217,193,354,'Costume',0,370)
await part('Hair-front',614,448,140,311,302,'Head',0,459)
const arm=rig.layers.find(p=>p.name==='Arm-grip')
arm.throwPivot=[310,70]
arm.swaps={Throw:'Parts/Throw.png'}
await sharp(parts.Throw).resize(363,201,{fit:'fill'}).toFile(dir+arm.swaps.Throw)
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Startled','Hit']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}
rig.effects={Potion:'../Spells/Potion.png',Seal:'../Spells/Seal.png'}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Herbalist-v1.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})




