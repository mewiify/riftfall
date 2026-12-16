const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a,ids}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
let b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
for(let r=0;r<h;r++)for(let c=0;c<w;c++){
 let at=(r+y)*im.width+c+x
 if(ids[at]===b.i) continue
 let close=false
 for(let u=-2;u<=2;u++)for(let v=-2;v<=2;v++)if(ids[at+u*im.width+v]===b.i)close=true
 if(!close)p.data[4*(r*w+c)+3]=0
}
parts[name]=PNG.sync.write(p)
}}
async function render(){
await cut('head',['Hood','Hair-front','Head'])
await cut('body',['Costume','Leg-left','Leg-right','Arm-cast','Arm-grip'])
await cut('props',['Cape','Flute','Dew'])
save('pack/Spells/Dew.png',parts.Dew)
for(let [sheet,x,y,folder,labels] of [['poses',681,566,'Poses',['Attack','Ability','Hit','Rest']],['fx',656,502,'Spells',['Projectile','Volley','Splash','Mark']]]){
 const meta=await sharp('src/'+sheet+'.png').metadata()
 for(let [i,name] of labels.entries()){
 const left=i%2*x,top=(i>>1)*y,buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?meta.width-x:x,height:top?meta.height-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:25}).png().toBuffer()
 await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).toFile('pack/'+folder+'/'+name+'.png')
 }}
fs.copyFileSync("pack/Concepts/Tracker-Dart-Frog-v3.png","pack/Poses/Idle.png")
let layers=[],rig={width:W,height:H,origin:[720,1337],layers:[]}
async function part(name,width,left,top,px,py,parent,angle=0,height=null){
let m=await sharp(parts[name]).metadata(),h=height||Math.round(m.height/m.width*width)
let src=await sharp(parts[name]).resize(width,h,{fit:'fill'}).png().toBuffer()
let {data:input,info}=await sharp(src).rotate(angle,{background:'#00000000'}).png().toBuffer({resolveWithObject:true})
let dx=px-width/2,dy=py-h/2,rad=angle*Math.PI/180;
let ax=Math.round(info.width/2+dx*Math.cos(rad)-dy*Math.sin(rad)),ay=Math.round(info.height/2+dx*Math.sin(rad)+dy*Math.cos(rad))
left+=px-ax;top+=py-ay
if(name==='Fingers'){
 const {createCanvas,loadImage}=require('@napi-rs/canvas')
 const c=createCanvas(438,245),g=c.getContext('2d')
 g.drawImage(await loadImage(parts['Arm-grip']),0,0)
 g.globalCompositeOperation='destination-in'
 g.beginPath();g.moveTo(0,40);g.lineTo(108,40);g.lineTo(117,90)
 g.quadraticCurveTo(106,106,87,101)
 g.bezierCurveTo(85,116,76,130,65,124)
 g.bezierCurveTo(76,140,72,152,59,153)
 g.bezierCurveTo(70,169,62,177,56,177)
 g.bezierCurveTo(61,192,52,200,35,201)
 g.lineTo(0,201);g.closePath();g.fill()
 input=await sharp(c.toBuffer('image/png')).resize(width,h,{fit:'fill'}).extract({left:0,top:29,width:94,height:141}).png().toBuffer()
 top+=29; ay-=29;info.width=94;info.height=141
}
let file='Parts/'+name+'.png'
save(dir+file,input)
layers.push({name,left,top,input})
rig.layers.push({name,file,z:layers.length,parent,left,top,width:info.width,height:info.height,pivot:[ax,ay],canvasPivot:[left+ax,top+ay]})
}

await part('Cape',761,342,682,381,37,'Costume',0,395)
await part('Leg-left',212,458,999,165,44,'root',0,338)
await part('Leg-right',174,742,999,63,44,'root',0,338)
await part('Arm-grip',328,330,680,278,63,'Costume',0,196)
await part('Flute',1160,188,747,180,38,'Arm-grip',-42,220)
parts.Fingers=parts['Arm-grip']
await part('Fingers',328,330,680,278,63,'Arm-grip',0,196)
await part('Dew',53,1033,488,15,125,'Arm-cast',9,177)
await part('Arm-cast',282,838,569,32,149,'Costume',0,252)
await part('Hood',754,294,41,427,599,'Head',0,665)
await part('Costume',439,492,608,228,394,'root',0,460)
await part('Head',434,501,250,219,390,'Costume',0,382)
await part('Hair-front',590,434,216,285,90,'Head',0,406)
await cut('faces',['Cast','Blink','Hit'])
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Hit']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}

const {createCanvas,loadImage}=require('@napi-rs/canvas')
// The visible upper lip is part of the hood. Occlude the hair crown, leaving side locks in front.
{
const hood=layers.find(p=>p.name==='Hood')
const x=151,y=125,w=565,h=304
const c=createCanvas(w,h),g=c.getContext('2d')
g.translate(-x,-y)
g.beginPath()
g.moveTo(170,221)
g.lineTo(355,135)
g.lineTo(547,136)
g.lineTo(674,247)
g.lineTo(707,387)
g.lineTo(672,373)
g.quadraticCurveTo(659,337,635,304)
g.bezierCurveTo(591,243,537,194,475,200)
g.bezierCurveTo(438,200,360,235,306,270)
g.quadraticCurveTo(274,291,253,322)
g.lineTo(226,364)
g.lineTo(174,331)
g.lineTo(170,221)
g.closePath();g.clip()
g.drawImage(await loadImage(hood.input),0,0)
const name='Hood-rim',left=hood.left+x,top=hood.top+y,input=c.toBuffer('image/png'),file='Parts/'+name+'.png'
save(dir+file,input)
layers.push({name,left,top,input})
rig.layers.push({name,file,z:layers.length,parent:'Hood',left,top,width:w,height:h,pivot:[427-x,599-y],canvasPivot:[721,640]})
}
// The two curling locks emerge over the piping and follow the fringe.
{
const hair=layers.find(p=>p.name==='Hair-front'),x=54,y=78,w=536,h=167
const c=createCanvas(w,h),g=c.getContext('2d')
g.translate(-x,-y)
g.beginPath()
g.moveTo(65,94)
g.lineTo(81,95)
g.bezierCurveTo(80,122,111,146,165,125)
g.lineTo(216,103)
g.lineTo(226,188)
g.lineTo(112,216)
g.lineTo(64,216)
g.closePath()
g.moveTo(428,119)
g.lineTo(466,149)
g.bezierCurveTo(510,167,571,180,567,130)
g.lineTo(587,122)
g.lineTo(588,241)
g.lineTo(466,227)
g.closePath();g.clip()
g.drawImage(await loadImage(hair.input),0,0)
const name='Side-locks',left=hair.left+x,top=hair.top+y,input=c.toBuffer('image/png'),file='Parts/'+name+'.png'
save(dir+file,input)
layers.push({name,left,top,input})
rig.layers.push({name,file,z:layers.length,parent:'Hair-front',left,top,width:w,height:h,pivot:[285-x,90-y],canvasPivot:[719,306]})
}
rig.arms={}
for(const [name,x,y,w,h,pw,ph,pivot,cutPath] of [
 ['Point',392,209,176,160,342,310,[46,176],[[10,291],[48,269],[82,235],[120,186],[144,160],[173,148],[206,126],[323,64],[480,88],[496,155],[465,302],[285,365],[144,370],[21,335]]],
 ['Reach',990,90,172,193,358,400,[65,300],[[78,467],[82,405],[95,352],[127,270],[154,250],[175,242],[188,123],[190,60],[341,48],[455,72],[470,233],[292,327],[289,419],[179,443],[121,514]]]
]){
const c=createCanvas(w*3,h*3),g=c.getContext('2d')
g.beginPath();for(let pt of cutPath)g.lineTo(...pt);g.closePath();g.clip()
g.drawImage(await loadImage('src/poses.png'),x,y,w,h,0,0,w*3,h*3)
let file='Parts/'+name+'.png'
await sharp(c.toBuffer('image/png')).resize(pw,ph,{fit:'fill'}).toFile(dir+file)
rig.arms[name]={file,width:pw,height:ph,pivot,canvasPivot:[870,718],parent:'Costume'}
}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Tracker-v3.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})


