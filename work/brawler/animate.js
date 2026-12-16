const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const idle=mode==='Idle',act=mode==='Attack',fury=mode==='Fury',slam=mode==='Slam',t=f*pi/8
const rock=idle?sin(t):0,hit=mode==='Hit'?pulse(0,2,3,12):0
const wind=act?pulse(0,4,4,7):fury?pulse(0,4,5,8):slam?pulse(0,4.2,5,8):0
const drive=act?pulse(4,7,7.4,14.7):0,cry=fury?pulse(4,8,9.4,15.8):0,drop=slam?pulse(5,8,9.3,15.8):0
const push=drive+cry+drop,lean=-9*wind+16*drive-6*cry+23*drop-12*hit
const lift=slam?wind:0,elbow=4*rock+29*wind-103*drive+28*cry-54*drop-23*hit
const fist=(act&&f>=5.4&&f<10.7)?'Punch':(fury&&f>=4.5&&f<12.4)||(slam&&f>=2.3&&f<6.3)?'Raise':(slam&&f>=6.3&&f<12.5)?'SlamFist':'Forearm'
const wrist=fist==='Punch'?-6-19*(1-drive):fist==='Raise'?-28-24*lift:fist==='SlamFist'?-7*drop:lean+.45*elbow-27*wind+9*hit
const m={
root:[0,0,0],
Costume:[-35*wind+83*drive-18*cry+66*drop-40*hit,21*wind+39*drive-14*cry+169*drop+19*hit,lean],
Head:[0,0,1.1*rock+4*wind-8*drive-9*cry+2*drop-6*hit],
Plume:[0,0,3*rock-10*wind+17*drive+10*cry+17*drop-13*hit],
Cape:[0,0,2.2*rock-1*wind+10*drive+11*cry+8*drop+1*hit],
'Arm-far':[0,0,-1.8*rock-20*wind-37*drive-39*cry-44*drop+18*hit],
'Shoulder-right':[0,0,-4*wind-8*push+4*hit],
Upper:[0,0,elbow],
'Shoulder-left':[0,0,-.85*elbow],
Forearm:[0,0,wrist-lean-elbow],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f>=11&&f<12.3)face='Blink'
if(cry>.19||drive>.66||lift>.78)face='Cast'
if(hit>.22)face='Hit'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)
function effect(n,x,y,w,h,r,k){ctx.save();ctx.translate(x,y);ctx.rotate(r*D);ctx.drawImage(art[n],-w*k/2,-h*k/2,w*k,h*k);ctx.restore()}
effect('Halo',745,672,1220,1210,f*15,cry)
effect('Sweep',757,807,1230,1000,-19+17*(f-7),act?pulse(4.8,7,7.2,10.9):0)
for(let part of rig.layers){
ctx.save()
let n=part.name
apply(n)
if(n==='Forearm'&&fist!==n){
 const [x,y]=part.pivots[fist]
 ctx.drawImage(art[fist],part.canvasPivot[0]-x,part.canvasPivot[1]-y)
}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()
}

const boom=slam?pulse(7.3,8.3,9.7,13):0
effect('Rupture',785,1360-215*boom,1170,430,0,boom)
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers){
art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(p.swaps||{}))art[name]=await loadImage('pack/Rig/'+file)
}
for(let n of ['Halo','Sweep','Rupture'])art[n]=await loadImage('pack/Spells/'+n+'.png')
const modes={Idle:150,Attack:45,Fury:50,Slam:55,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:(mode==='Fury'||mode==='Slam')?9:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1280,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})

