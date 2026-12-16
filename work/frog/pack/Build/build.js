const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
let b=a[j];if(name==='Splash')b={l:1240,r:1570,u:580,b:890};if(name==='Volley')b={l:1280,r:1590,u:299,b:550};if(name==='Hair-front')b={...b,b:520};const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
if(name==='Hood')for(let r=0;r<305;r++)for(let c=w-19;c<w;c++)p.data[4*(r*w+c)+3]=0
if(name==='Flute')for(let r=0;r<h;r++)for(let c=0;c<w;c++)if(c>82&&(r<170||r>350))p.data[4*(r*w+c)+3]=0
parts[name]=PNG.sync.write(p)
}}
async function render(){
await cut('hair',['Hood','Hair-front','Head'])
await cut('body',['Costume','Arm-cast','Arm-grip','Leg-right','Leg-left'])
await cut('props',['Cape','Flute','Splash','Volley','Dew'])
for(let name of ['Splash','Volley','Dew']) save('pack/Spells/'+name+'.png',parts[name])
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
 const c=createCanvas(info.width,info.height),g=c.getContext('2d')
 g.drawImage(await loadImage(input),0,0)
 g.globalCompositeOperation='destination-in'
 g.beginPath()
 g.moveTo(33,181); g.lineTo(32,177)
 g.bezierCurveTo(42,176,45,166,41,162)
 g.bezierCurveTo(47,159,49,152,46,145)
 g.bezierCurveTo(55,145,58,135,53,127)
 g.lineTo(56,124)
 g.bezierCurveTo(63,126,69,120,72,116)
 g.bezierCurveTo(80,119,86,113,88,105)
 g.lineTo(90,72);g.lineTo(0,72);g.lineTo(0,181)
 g.closePath();g.fill()
 input=await sharp(c.toBuffer('image/png')).extract({left:0,top:72,width:91,height:110}).png().toBuffer()
 top+=72; ay-=72;info.width=91;info.height=110
}
let file='Parts/'+name+'.png'
save(dir+file,input)
layers.push({name,left,top,input})
rig.layers.push({name,file,z:layers.length,parent,left,top,width:info.width,height:info.height,pivot:[ax,ay],canvasPivot:[left+ax,top+ay]})
}

await part('Cape',710,365,684,355,40,'Costume',0,412)
await part('Leg-left',175,525,1021,130,48,'root',0,316)
await part('Leg-right',172,743,1021,55,48,'root',0,316)
await part('Arm-grip',297,324,702,242,58,'Costume',0,220)
await part('Flute',165,341,-202,36,1040,'Arm-grip',45,1195)
parts.Fingers=parts['Arm-grip']
await part('Fingers',297,324,702,242,58,'Arm-grip',0,220)
await part('Dew',38,1065,548,19,151,'Arm-cast',31,182)
await part('Arm-cast',280,841,647,51,116,'Costume',0,245)
await part('Hood',754,343,73,377,615,'Head',0,667)
await part('Costume',386,527,651,193,369,'root',0,461)
await part('Head',456,492,295,228,390,'Costume',0,385)
await part('Hair-front',614,413,267,307,89,'Head',0,363)
await cut('faces',['Cast','Hit','Blink'])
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
psd(dir+'Tracker.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})

