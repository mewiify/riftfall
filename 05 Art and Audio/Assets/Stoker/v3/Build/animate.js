const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const act=mode==='Attack',power=mode==='Empowered', idle=mode==='Idle', t=f*pi/8
const throwNow=(act&&f>=6&&f<12)||(power&&f>=7&&f<13)
const wind=(act||power)?pulse(0,4,4,8):0
const toss=act?pulse(4,7,8,16):power?pulse(4,8,10,16):0
const hit=mode==='Hit'?pulse(0,2,3,11):0
const hop=power?pulse(4,8,9,14):0
const rock=idle?sin(t):0
const lean=-4*wind+(power?3:7)*toss-8*hit
const grip=1.15*rock-5*wind+9*toss-7*hit
const m={
root:[0,-113*hop,0],
Costume:[-18*wind+32*toss-25*hit,18*wind+10*toss+14*hit,lean],
Head:[0,0,0.85*rock-(power?5:2)*toss+2*wind-4*hit],
'Hair-front':[0,0,.6*rock],'Hair-back':[0,0,1.2*rock+2*toss-2*hit],
Boiler:[0,0,-.45*lean],Smoke:[2*sin(t),-3+3*Math.cos(t),6*sin(t)+4*wind],
'Arm-grip':[-24*toss,0,grip],Shovel:[0,0,-lean-grip-1.3*rock+3*toss+3*hit],
Flame:[0,0,7*sin(3*t)+4*wind-6*hop],
'Arm-cast':[0,0,throwNow?(power?-20:-7)+17*(1-toss):-19*wind-12*toss+20*hit],
'Leg-left':[0,0,26*hop],'Leg-right':[0,-25*hit-36*hop,-31*hop-21*hit]
}
let face='Head'
if(idle&&f>=11&&f<12.4)face='Blink'
if(toss>.32)face='Cast'
if(hit>.2)face='Hit'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)
for(let part of rig.layers){
ctx.save()
let n=part.name
apply(n)
if(n==='Arm-cast'&&throwNow){
 ctx.drawImage(art.Throw,part.canvasPivot[0]-54,part.canvasPivot[1]-114)
}else{
 if(n==='Flame'||n==='Smoke'){
 const [x,y]=part.canvasPivot
 const size=n==='Flame'?1+.09*sin(3*t)+.18*hop:1+.07*sin(t)+.12*wind
 ctx.translate(x,y);ctx.scale(size,size);ctx.translate(-x,-y)
 }
 ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
}
ctx.restore()
}
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

art.Throw=await loadImage('pack/Rig/Parts/Throw.png')
const modes={Idle:150,Attack:45,Empowered:55,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='Empowered'?9:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1024,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})

