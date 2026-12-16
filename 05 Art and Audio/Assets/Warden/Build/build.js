const sharp=require('sharp'),fs=require('fs'),psd=require('./psd'),cc=require('./check'),{PNG}=require('pngjs')
const parts={}, W=1440, H=1440,dir='pack/Rig/',save=fs.writeFileSync;
const rect={width:W,height:H,channels:4,background:'#00000000'}
async function cut(sheet,labels){
const {im,a}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
if(sheet==='faces') a.sort((p,q)=>Math.floor(p.u/600)-Math.floor(q.u/600)||p.l-q.l);const b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
if(name==='Helmet')for(let row=590;row<h;row++)p.data.fill(0,(row*w+w-28)*4,(row+1)*w*4)
parts[name]=PNG.sync.write(p)
}}
async function render(){

await cut('head',['Helmet','Head','Hair'])
await cut('body',['Costume','Arm-fist','Arm-shield','Leg-right','Leg-left'])
await cut('faces',['Smile','Blink','Cast','Hit'])
for(const [sheet,files,x,y] of [['poses',['Attack','Taunt','Bulwark','Hit'],625,640],['fx',['Shield','Taunt','Bulwark','Impact'],585,620]]){
 for(let [i,name] of files.entries()){
 const left=i%2?x:0,top=i>=2?y:0
 const buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?1254-x:x,height:top?1254-y:y}).png().toBuffer()
 parts[sheet+name]=await sharp(buf).resize(640,640,{fit:'contain',background:'#00000000'}).png().toBuffer()
 save('pack/'+(sheet==='fx'?'Spells':'Poses')+'/'+name+'.png',parts[sheet+name])
 }}
parts.Shield=await sharp(parts.fxShield).trim({threshold:30}).png().toBuffer()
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


await part('Leg-left',255,404,1000,160,60,'root',0,337)
await part('Leg-right',255,777,1000,95,60,'root',0,337)
await part('Arm-shield',309,881,525,103,155,'Costume',0,466)
await part('Costume',540,450,587,270,413,'root',0,533)
await part('Arm-fist',313,253,504,198,159,'Costume',0,478)
await part('Hair',576,432,231,288,355,'Head',0,434)
await part('Head',521,460,282,260,369,'Costume',0,418)
await part('Helmet',738,345,68,375,488,'Head',0,559)
await part('Shield',486,795,562,300,345,'Arm-shield',0,580)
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
psd(dir+'Warden.psd',layers,composite)
}
render().catch(e=>{console.error(e);process.exit(1)})


