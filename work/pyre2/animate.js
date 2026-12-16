const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const basic=mode==='Attack', flare=mode==='Flare', det=mode==='Detonate',idle=mode==='Idle',t=f*pi/8
const prep=basic?pulse(0,3,3,7):flare?pulse(0,3,3,8):det?pulse(0,5,5,9):0
const send=basic?pulse(3,7,8,15):0
const lift=flare?pulse(3,8,10,16):0
const strike=det?pulse(5,9,10,16):0
const hit=mode==='Hit'?pulse(0,2,3,12):0
const bounce=det?pulse(10,12,12,16):0
const lag=basic?pulse(5,9,9,16):flare?pulse(5,10,10,16):det?pulse(7,11,11,16):mode==='Hit'?-pulse(2,4,4,14):0
const breath=idle?sin(t):0, up=det?prep:0
const lean=-4*prep+8*send-3*lift+10*strike-10*hit-2*bounce
const grip=-1.8*breath+6*prep+21*up-12*send+46*lift-8*strike+16*hit
const palm=2*breath+18*prep+10*send-10*lift+24*strike+23*hit-7*bounce
const head=1.2*breath+1*prep-3*send-4*lift-3*strike-5*hit+2*bounce
const m={
root:[0,0,0],
Costume:[-18*prep+37*send+37*strike-22*hit,14*prep+9*send-13*lift+40*strike+8*hit-7*bounce,lean],
Head:[0,0,head],
'Hair-front':[0,0,.65*breath+1.3*lag-1.8*strike],
'Hair-back':[0,0,-head*.5+2.2*breath+4*lag-3*hit],
Cape:[0,0,1.7*breath+8*lag-3*prep],
'Arm-grip':[0,0,grip],Staff:[0,0,-grip-lean-1.3*breath-6*prep-4*send-15*lift-9*strike-8*hit],
'Arm-cast':[20*send+10*strike,0,palm],Palm:[0,-4*sin(t*2),-palm-lean+6*sin(t*3)],
Crown:[0,0,5*sin(t*2)-head*.5+4*lag],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f>=11&&f<12)face='Blink'
if(send>.48||strike>.32||up>.74)face='Cast'
if(lift>.32)face='Smile'
if(hit>.22)face='Hit'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.833;ctx.translate(720,792);ctx.scale(scale,scale);ctx.translate(-720,-720)
for(let part of rig.layers){
ctx.save()
let n=part.name
apply(n)
if(n==='Palm'||n==='Crown'){
 const [x,y]=part.canvasPivot
 const scale=n==='Crown'?1+.055*sin(3*t)+.1*lift+.08*up:1+.08*sin(3*t)+.27*prep+.35*lift-.87*(basic?pulse(6,7,9,15):0)-.34*hit+.42*strike
 ctx.translate(x,y);ctx.scale(scale,scale);ctx.translate(-x,-y)
}
ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()
}
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

const modes={Idle:150,Attack:45,Flare:60,Detonate:55,Hit:30}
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
if([0,4,7,10,14].includes(i))contact.push({input:small,left:contact.length%5*256,top:Math.floor(contact.length/5)*256})
raw.push(await sharp(buf).resize(576).ensureAlpha().raw().toBuffer())
}
console.log(mode,edges)
const blank=(width,height,background)=>sharp({create:{width,height,channels:4,background}})
await blank(1024,1024,'#00000000').composite(frames).png().toFile(dir+mode+'.png')
await sharp(Buffer.concat(raw),{raw:{width:576,height:576*16,pageHeight:576,channels:4}}).webp({quality:92,effort:3,loop:0,delay:Array(16).fill(delay)}).toFile(dir+mode+'.webp')
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='Flare'?9:mode==='Detonate'?10:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1280,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})




