const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a,ids}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
a.length=labels.length; a.sort((p,q)=>Math.floor(p.u/600)-Math.floor(q.u/600)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
for(let i=0;i<w*h;i++){let other=ids[(y+Math.floor(i/w))*im.width+x+i%w];if((other&&other!==b.i)||(!other&&p.data[i*4+3]<30))p.data[4*i+3]=0}
parts[name]=PNG.sync.write(p)
}}
async function render(){



await cut('head',['Hair','Head','Back'])
await cut('body',['Near','Costume','Far','Leg-left','Leg-right'])
await cut('faces',['Smile','Blink','Cast','Hit'])
await cut('cloth',['Locks-left','Locks-right','Coat-left','Belt','Coat-right'])
await cut('cast',['CastNear','CastFar','Violet','Ruby'])
for(let [sheet,files,x,y] of [['poses',['Attack','Catalyst','ToxicCloud','Hit'],627,627],['fx',['Catalyst','ToxicCloud','Splash','Heal'],627,627]]){
 const meta=await sharp('src/'+sheet+'.png').metadata()
 for(let [i,name] of files.entries()){
 if(!name)continue
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?meta.width-x:x,height:top?meta.height-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:22}).png().toBuffer()
 save('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+name+'.png',await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer())
 }}

let layers=[],rig={width:W,height:H,origin:[720,1337],layers:[]}
async function part(name,width,left,top,px,py,parent,angle=0,height=null){
let m=await sharp(parts[name]).metadata(),h=height||Math.round(m.height/m.width*width)
let src=await sharp(parts[name]).resize(width,h,{fit:'fill'}).png().toBuffer()
let {data:input,info}=await sharp(src).rotate(angle,{background:'#00000000'}).png().toBuffer({resolveWithObject:true})
let dx=px-width/2,dy=py-h/2,rad=angle*Math.PI/180;
let ax=Math.round(info.width/2+dx*Math.cos(rad)-dy*Math.sin(rad)),ay=Math.round(info.height/2+dx*Math.sin(rad)+dy*Math.cos(rad))
left-=74;left+=px-ax;top+=py-ay
let file='Parts/'+name+'.png'
save(dir+file,input)
layers.push({name,left,top,input})
rig.layers.push({name,file,z:layers.length,parent,left,top,width:info.width,height:info.height,pivot:[ax,ay],canvasPivot:[left+ax,top+ay]})
}




await part('Locks-left',654,219,249,525,105,'Head',0,970)
await part('Locks-right',408,873,288,62,86,'Head',0,914)
await part('Leg-left',234,558,855,170,52,'root',0,482)
await part('Leg-right',226,795,855,70,52,'root',0,471)
await part('Coat-left',417,355,687,375,27,'Costume',0,430)
await part('Coat-right',240,885,682,30,28,'Costume',0,516)
await part('Costume',482,600,474,214,301,'root',0,625)
await part('Back',612,463,125,332,354,'Head',0,476)
await part('Head',382,613,204,175,325,'Costume',0,361)
await part('Hair',732,407,36,388,410,'Head',0,563)
await part('Belt',367,679,737,188,17,'Costume',0,211)
await part('Far',292,911,562,45,49,'Costume',0,327)
await part('Near',312,468,498,263,81,'Costume',0,320)
rig.extra={}
for(let [name,width,height,x,y] of [['CastNear',319,269,731-62,579-55],['CastFar',310,266,956-252,611-52],['Violet',145,218,0,0],['Ruby',136,206,0,0],['Seal',560,560,0,0]]){
const file='Parts/'+name+'.png'
await sharp(name==='Seal'?'pack/Spells/Catalyst.png':parts[name]).resize(width,height,{fit:'fill'}).toFile(dir+file)
rig.extra[name]={name,file,width,height,left:x-74,top:y}
}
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
psd(dir+'Alchemist-v1.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})










