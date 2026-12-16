const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'
const q=f/16*2*pi, w=sin(q), b=sin(q-.9),fx=sin(3*q),act=mode==='Attack',cast=mode==='Ability',hit=mode==='Hit',idle=mode==='Idle'
const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const wind=act?pulse(0,3,3,8):cast?pulse(0,4,4,7):0
const push=act?pulse(3,8,8,16):0,blast=cast?pulse(4,8,10,14):0
const hurt=hit?pulse(0,2,3,10):0,settle=hit?pulse(7,10,10,15):cast?pulse(11,14,14,16):0
const jump=cast&&f>4&&f<14?144*(1-((f-9)/5)**2):0
const float=idle?w:0,drag=idle?b:0
const turn=1.2*float-(act?2.5:4)*wind+6.5*push+1*blast-9*hurt+3*settle
const head=-8-1.6*drag+(act?2:4)*wind-4.5*push-6*blast-4*hurt+1*settle
const larm=2*drag-14*wind+16*push+18*blast-27*hurt
const rarm=2*float+-14*wind+11*push-17*blast+28*hurt+8*settle
const bend=idle?2.8*b:act?-9*pulse(5,8,9,15):cast?7*pulse(5,10,11,16):10*pulse(1,4,5,12)
const m={
root:[0,-jump,0],
Costume:[-(act?11:17)*wind+24*push-27*hurt,8*float+(act?16:30)*wind+10*push+31*settle+5*hurt,turn],
Head:[0,0,head],
Cape:[0,0,bend],Hood:[0,0,.45*drag], 'Hair-front':[0,0,.55*drag],
'Arm-grip':[0,0,larm], 'Arm-cast':[0,0,rarm],
Fingers:[0,0,0],Dew:[0,0,3*drag+48*push],Flute:[0,0,-larm-turn+1.6*drag+7*wind+9*push+10*blast+4*hurt],
'Leg-left':[0,0,27*blast-5*hurt],'Leg-right':[0,0,-32*blast-30*hurt]
}
let face='Head'
if(idle&&f>=11&&f<12)face='Blink'
if((act&&f>=2&&f<13)||(cast&&f>=4&&f<12))face='Cast'
if(hit&&f>0&&f<9)face='Hit'
if((cast&&wind>.75)||(hit&&f>=9&&f<11))face='Blink'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)
for(let part of rig.layers){
ctx.save()
let n=part.name
if(n==='Dew'){
apply(n)
const size=act?1-pulse(6,7,12,16):cast?1-pulse(10,11,13,16):hit?1-pulse(0,2,8,14):1
const [x,y]=part.canvasPivot
ctx.translate(x,y);ctx.scale(size,size);ctx.translate(-x,-y)
ctx.drawImage(art[n],part.left,part.top)
}else{apply(n);ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)}
ctx.restore()
}
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

const modes={Idle:150,Attack:50,Ability:90,Hit:45}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='Ability'?12:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1024,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})

