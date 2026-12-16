const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const idle=mode==='Idle',act=mode==='Attack',glide=mode==='Glide',t=f*pi/8
const rock=idle?sin(t):0,hit=mode==='Hit'?pulse(0,2,3,12):0
const wind=act?pulse(0,3.8,4.2,7):glide?pulse(0,3.4,3.5,6.8):0
const drive=act?pulse(4,7.1,7.6,15):0,slide=glide?pulse(3.4,7,9.4,16):0
const lean=-9*wind+15*drive+17*slide-13*hit
const push=drive+slide
const grip=act&&f>=3.6&&f<11.5,reach=glide&&f>=4.2&&f<12.4
const elbow=1.4*rock+23*wind-28*drive+12*slide-12*hit
const shaft=1.8*rock-44*wind-20*drive-8*hit
const m={
root:[(glide?-35:0)*wind+92*slide,0,0],
Costume:[-17*wind+43*drive+12*slide-35*hit,20*wind+66*drive+94*slide+18*hit,lean],
Head:[0,0,.83*rock+4*wind-7*drive-4*slide-5*hit],
'Hair-front':[0,0,0],'Hair-back':[0,0,1.2*rock-4*wind+7*push-5*hit],
Mask:[0,0,0],Blocker:[0,0,elbow],Stick:[0,0,shaft-lean-elbow],
Catcher:[0,0,-2*rock+18*wind-32*slide-19*hit],
'Leg-left':[-110*slide,3*slide,19*slide],'Leg-right':[-31*slide,-4*slide,-10*slide]
}
let face='Head'
if(idle&&f>=10.8&&f<12.1)face='Blink'
if(wind>.58||push>.47)face='Cast'
if(hit>.2)face='Hit'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)
function effect(n,x,y,w,h,r,k){ctx.save();ctx.translate(x,y);ctx.rotate(r*D);ctx.drawImage(art[n],-w*k/2,-h*k/2,w*k,h*k);ctx.restore()}
effect('Skates',744,1353-403*slide,1328,806,0,slide)
function locate(n,x,y){
ctx.save();apply(n);let pt=ctx.getTransform().transformPoint({x,y});ctx.restore()
return ctx.getTransform().inverse().transformPoint(pt)
}
for(let part of rig.layers){
ctx.save()
let n=part.name
if(n==='Catcher'&&grip){
// Solve the second arm from its shoulder to a point on the taped shaft.
const a=locate(n,...part.canvasPivot),b=locate('Stick',P.Stick.left+468,P.Stick.top+563)
const angle=Math.atan2(b.y-a.y,b.x-a.x)-Math.atan2(113,240)
const size=Math.hypot(b.x-a.x,b.y-a.y)/Math.hypot(113,240)
ctx.translate(a.x,a.y);ctx.rotate(angle);ctx.drawImage(art.Grip,-77*size,-73*size,372*size,254*size)
}else{
apply(n)
if(n==='Blocker'&&reach){
ctx.drawImage(art.Reach,part.canvasPivot[0]-333,part.canvasPivot[1]-136)
}else if(n==='Stick'&&reach){
ctx.drawImage(art.Stick,part.canvasPivot[0],part.canvasPivot[1],0,0)
}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
}
ctx.restore()
}
const sweep=act?pulse(5,7,8,11.5):0
effect('Sweep',744,1056,1140,365,6*(f-7),sweep)
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers){
art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(p.swaps||{}))art[name]=await loadImage('pack/Rig/'+file)
}
for(let n of ['Sweep','Skates'])art[n]=await loadImage('pack/Spells/'+n+'.png')
const modes={Idle:150,Attack:45,Glide:50,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:(mode==='Attack'||mode==='Glide')?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1024,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})


