const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a,ids}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces') a.splice(4);if(sheet==='faces') a.sort((p,q)=>Math.floor(p.u/512)-Math.floor(q.u/512)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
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
await cut('body',['Costume','Leg-right','Leg-left'])
await cut('arms',['Palm','CastArm','Lift','Far'])
await cut('coat',['Lining','Coat-left','Coat-right','Orb'])
fs.copyFileSync('pack/Concepts/Tracker-v4.png','pack/Poses/Idle.png')
for(let sheet of ['poses','fx','icons']){
const names=sheet==='poses'?['Attack','Ability','Charge','Hit']:sheet==='fx'?['Sweep','Fountain','Ring','Impact']:['Drop','Vial','Poison','Projectile']
for(let [i,n] of names.entries()){
const mid=sheet==='icons'?550:768,row=sheet==='icons'?650:sheet==='poses'?478:458
const left=i%2*mid,top=i>1?row:0
const b=await sharp('src/'+sheet+'.png').extract({left,top,width:i%2?(sheet==='icons'?1263:1536)-left:mid,height:i>1?(sheet==='icons'?1246:1024)-top:row}).png().toBuffer()
const p=PNG.sync.read(b)
for(let j=0;j<p.data.length;j+=4){
let [r,g,b,a]=p.data.subarray(j,j+4)
if(sheet==='fx')p.data[j+3]=Math.max(0,Math.min(255,(a-178)*4))
if(a<24)p.data[j+3]=0
}
await sharp(PNG.sync.write(p)).trim({threshold:15}).toFile('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+n+'.png')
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





await part('Lining',769,347,820,413,36,'Costume',0,307)
await part('Leg-left',295,445,920,226,56,'root',0,417)
await part('Leg-right',212,790,923,74,52,'root',0,413)
await part('Back',668,430,146,356,412,'Head',0,612)
await part('Costume',333,607,537,166,308,'root',0,458)
await part('Coat-left',381,329,770,341,57,'Costume',0,397)
await part('Coat-right',310,864,776,46,57,'Costume',0,398)
await part('Head',436,558,199,228,359,'Costume',0,385)
await part('Hair',672,439,29,347,529,'Head',0,538)
await part('Far',218,823,606,51,53,'Costume',0,327)
await part('Orb',275,282,409,145,275,'Palm',0,389)
await part('Palm',384,338,589,334,65,'Costume',0,226)
const far=rig.layers.find(p=>p.name==='Far')
far.swaps={};far.pivots={}
for(const [n,w,h,x,y] of [['CastArm',414,168,56,77],['Lift',354,248,45,93]]){
 far.swaps[n]='Parts/'+n+'.png';far.pivots[n]=[x,y]
 await sharp(parts[n]).resize(w,h,{fit:'fill'}).toFile(dir+far.swaps[n])
}
const near=rig.layers.find(p=>p.name==='Palm')
near.swaps={Throw:'Parts/Throw.png'};near.pivots={Throw:[360,77]}
await sharp(parts.CastArm).flop().resize(414,168,{fit:'fill'}).toFile(dir+near.swaps.Throw)
const head=rig.layers.find(p=>p.name==='Head')
head.swaps={}
for(const exp of ['Blink','Cast','Smile','Hit']){
const dest='Faces/'+exp+'.png'
await sharp(parts[exp]).resize(head.width,head.height,{fit:'fill'}).toFile(dir+dest)
head.swaps[exp]=dest
}
rig.effects={Sweep:'../Spells/Sweep.png',Fountain:'../Spells/Fountain.png',Ring:'../Spells/Ring.png',Vial:'../Spells/Vial.png'}
save(dir+'layout.json',JSON.stringify(rig,null,2))
const composite=await sharp({create:rect}).composite(layers.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
save(dir+'Assembled.png',composite)
await sharp(composite).flatten({background:'#fffbf3'}).resize(800).toFile('test.png')
psd(dir+'Tracker-v4.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})






