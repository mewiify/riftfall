const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const idle=mode==='Idle',act=mode==='Attack',forge=mode==='Forge',fire=mode==='Empowered',t=f*pi/8
const rock=idle?sin(t):0,hit=mode==='Hit'?pulse(0,2,3,12):0
const wind=act?pulse(0,4,4,7):forge?pulse(0,4,4.5,8):fire?pulse(0,4,4,8):0
const drive=act?pulse(4,7,7.35,15.6):0,cry=fire?pulse(4,8,10,15.9):0,drop=forge?pulse(4.5,8,9,15.8):0
const lean=-8*wind+17*drive-3*cry+14*drop-12*hit
const elbow=1.7*rock-15*wind-42*drive+29*cry-70*drop-16*hit
const swing=act?pulse(1,7,7.4,15.7):0
const heat=fire?pulse(4,8,10,15.9):0
const m={
root:[0,0,0],
Costume:[-24*wind+93*drive+32*cry+74*drop-35*hit,25*wind+59*drive+10*cry+70*drop+30*hit,lean],
Head:[0,0,1.1*rock+4*wind-8*drive-9*cry+6*drop-5*hit],
Back:[0,0,0],Hair:[0,0,0],
Sleeve:[0,0,-2*rock-18*wind+27*drive-27*cry+35*drop+14*hit],
Grip:[0,0,elbow],
Hammer:[0,0,-173*swing-17*wind+36*drop-119*heat-2*hit-lean-elbow+.7*rock],
'Leg-left':[0,0,0],'Leg-right':[0,0,0],Furnace:[0,0,0]
}
let face='Head'
if(idle&&f>=11&&f<12.3||drop>.55)face='Blink'
if(cry>.3||drive>.63)face='Cast'
if(hit>.22)face='Hit'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)
function effect(n,x,y,w,h,r,k){ctx.save();ctx.translate(x,y);ctx.rotate(r*D);ctx.drawImage(art[n],-w*k/2,-h*k/2,w*k,h*k);ctx.restore()}
effect('Flame',770,1360-607*cry,1460,1214,0,cry)
effect('Spiral',793,704,1330,1010,f*12,forge?pulse(2,7,8,13):0)
effect('Sweep',700,734,1390,1060,26-20*(f-7),act?pulse(4.8,7,7.5,11):0)
const anvil=forge?pulse(.2,4,10,14.8):0
for(let part of rig.layers){
ctx.save()
let n=part.name
apply(n)
if(n==='Hammer'){
 const k=1-.35*swing-.26*drop-.35*wind*(forge?1:0)-.245*heat
 ctx.drawImage(art.Hammer,part.canvasPivot[0]-part.pivot[0]*k,part.canvasPivot[1]-part.pivot[1]*k,part.width*k,part.height*k)
}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()
if(n==='Costume')effect('Anvil',1110,1345-136*anvil,507,272,0,anvil)
}
const boom=forge?pulse(7.4,8.1,8.8,11.8):0
effect('Burst',1100,1080-165*boom,608,330,0,boom)
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers){
art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(p.swaps||{}))art[name]=await loadImage('pack/Rig/'+file)
}
for(let n of Object.keys(rig.effects))art[n]=await loadImage('pack/Rig/'+rig.effects[n])
const modes={Idle:150,Attack:45,Forge:50,Empowered:55,Hit:30}
let info={columns:4,rows:4,frameSize:256,frames:16,order:'row-major',anchor:[.5,.90625],clips:{}}
let contact=[]
for(let [mode,delay] of Object.entries(modes)){
let frames=[],raw=[],edges=[255,255,0,0]
for(let i=0;i<16;i++){
const buf=draw(mode,i)
const small=await sharp(buf).resize(256).png().toBuffer()
const im=require('pngjs').PNG.sync.read(small)
for(let j=0;j<65536;j++)if(im.data[j*4+3]>90){
let x=j%256,y=j>>8;edges=[Math.min(x,edges[0]),Math.min(y,edges[1]),Math.max(x,edges[2]),Math.max(y,edges[3])]}
frames.push({input:small,left:i%4*256,top:(i>>2)*256})
if([0,3,7,10,14].includes(i))contact.push({input:small,left:contact.length%5*256,top:Math.floor(contact.length/5)*256})
raw.push(await sharp(buf).resize(576).ensureAlpha().raw().toBuffer())
}
console.log(mode,edges)
const blank=(width,height,background)=>sharp({create:{width,height,channels:4,background}})
await blank(1024,1024,'#00000000').composite(frames).png().toFile(dir+mode+'.png')
await sharp(Buffer.concat(raw),{raw:{width:576,height:576*16,pageHeight:576,channels:4}}).webp({quality:92,effort:3,loop:0,delay:Array(16).fill(delay)}).toFile(dir+mode+'.webp')
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:(mode==='Forge'||mode==='Empowered')?9:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1280,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})

