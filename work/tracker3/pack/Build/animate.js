const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'
const q=f/16*2*pi,b=sin(q),act=mode==='Attack',cast=mode==='Ability',hit=mode==='Hit',idle=mode==='Idle'
const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const wind=act?pulse(0,3,3,7):cast?pulse(0,5,5,9):0
const push=act?pulse(3,7,8,16):0,blast=cast?pulse(5,10,11,16):0
const hurt=hit?pulse(0,2.5,3,11):0,settle=hit?pulse(7,11,11,16):cast?pulse(11,13.5,13.5,16):0
const air=idle?b:0,drag=idle?sin(q-.75):0
const turn=-3*wind+7.8*push-2*blast-8*hurt+2*settle
const head=.75*air+1.3*wind-3.1*push-1.5*blast-2*hurt+1*settle
const larm=1.15*drag-7*wind+11*push+9*blast-10*hurt
const rarm=1.8*air+(cast?28:-6)*wind+34*push-14*blast+31*hurt+4*settle
const bend=idle?2.9*drag:act?-11*pulse(4,9,9,16):cast?8*pulse(4,11,11,16):10*pulse(1,5,5,14)
const m={
root:[0,0,0],
Costume:[-15*wind+22*push-25*hurt,18*wind+9*push-14*blast+17*settle+10*hurt,turn],
Head:[0,0,head],Cape:[0,0,bend],Hood:[0,0,0],'Hood-rim':[0,0,0],'Side-locks':[0,0,0], 'Hair-front':[0,0,.55*drag+.85*push+1.4*hurt-.95*blast],
'Arm-grip':[0,0,larm], 'Arm-cast':[0,0,rarm],
Fingers:[0,0,0],Dew:[0,0,1.2*drag+21*push-7*blast],Flute:[0,0,-larm-turn+.5*drag+3*wind+8*push+6*blast+4*hurt],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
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
const alternate=act&&f>=6.34&&f<11.34?'Point':cast&&f>=8.34&&f<13?'Reach':null
if(n==='Arm-cast'&&alternate){
const part=rig.arms[alternate]
apply('Costume')
ctx.translate(...part.canvasPivot)
ctx.rotate((alternate==='Point'?rarm-40:rarm+31)*D)
ctx.drawImage(art[alternate],-part.pivot[0],-part.pivot[1])
}else if(n==='Dew'){
apply(n)
const size=act?1-pulse(5.5,6.34,11.5,15):cast?1-pulse(7,8.34,13,16):hit?1-pulse(0,2,8,14):1
const [x,y]=part.canvasPivot
ctx.translate(x,y);ctx.scale(Math.max(.002,size),Math.max(.002,size));ctx.translate(-x,-y)
ctx.drawImage(art[n],part.left,part.top)
}else{apply(n);ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)}
ctx.restore()
}
return c.toBuffer('image/png')
}
async function main(){
for(let [n,p] of Object.entries(rig.arms))art[n]=await loadImage('pack/Rig/'+p.file)
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

const modes={Idle:150,Attack:45,Ability:60,Hit:30}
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


