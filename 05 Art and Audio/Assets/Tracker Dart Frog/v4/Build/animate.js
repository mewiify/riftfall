const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const idle=mode==='Idle',act=mode==='Attack',cast=mode==='Ability',t=f*pi/8
const rock=idle?sin(t):0,hit=mode==='Hit'?pulse(0,2,3,12.5):0
const wind=act?pulse(0,3.4,3.4,7):0
const drive=act?pulse(3.4,7,7.6,15.6):0
const charge=cast?pulse(0,5,7,10.6):0,release=cast?pulse(7,10.85,11.5,16):0
const push=drive+release
const lag=act?pulse(5,8.5,9,16):cast?pulse(7.5,11,12,16):0
const lean=-8*wind+13*drive+3*charge+9*release-11*hit
const palm=2.6*rock-37*wind-8*drive-110*charge+1*release-29*hit
const far=2*rock+21*wind-12*drive+50*charge-44*release-28*hit
const m={
root:[0,0,0],
Costume:[-29*wind+40*drive+25*release-26*hit,20*wind+40*drive+38*charge-12*release+19*hit,lean],
Head:[0,0,1*rock+4*wind-6*drive+6*charge-9*release-6*hit],
Back:[0,0,1.7*rock-4*wind+4*lag-6*hit],Hair:[0,0,.4*rock+.65*lag],
Lining:[0,0,1.6*rock+13*lag-4*wind+6*hit],
'Coat-left':[0,0,2.5*rock+10*lag+5*charge-6*wind-8*hit],
'Coat-right':[0,0,-2*rock-20*lag-4*charge-9*hit],
Far:[0,0,far],Palm:[0,0,palm],
Orb:[0,0,2*rock-lean-palm+6*wind-10*hit],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f>=11&&f<12.15||charge>.5)face='Blink'
if(push>.57)face='Cast'
if(hit>.22)face='Hit'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)
function effect(n,x,y,w,h,r,k){ctx.save();ctx.translate(x,y);ctx.rotate(r*D);ctx.drawImage(art[n],-w*k/2,-h*k/2,w*k,h*k);ctx.restore()}
const ring=cast?pulse(1,5,7,11):0
effect('Ring',747,748,1420,1220,-55+f*12,ring)
const fountain=cast?pulse(6.2,10.6,11,14.6):0
effect('Fountain',735,1360-536*fountain,1520,1072,0,fountain)
const extended=act&&f>=5.6&&f<10.9||cast&&f>=9.4&&f<13.4
const size=(act?1-pulse(3.5,5.6,10.9,15.7):cast?1-pulse(7.6,9.4,13.4,16):1)*(1-.29*charge-.42*hit+.025*rock)
for(let part of rig.layers){
ctx.save()
let n=part.name
if(n==='Far'&&extended&&cast||n==='Palm'&&extended){
 const swap=n==='Palm'?'Throw':f>=10.85&&f<12.9?'CastArm':'Lift'
 apply('Costume')
 ctx.translate(...part.canvasPivot);ctx.rotate(D*(n==='Palm'?palm:swap==='CastArm'?-17:9))
 const [x,y]=part.pivots[swap]
 ctx.drawImage(art[swap],-x,-y)
}else{
apply(n)
if(n==='Orb'){
const [x,y]=part.canvasPivot
ctx.drawImage(art[n],x-part.pivot[0]*size,y-part.pivot[1]*size,part.width*size,part.height*size)
}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
}
ctx.restore()
}
const splash=act?pulse(4.1,7,7.6,11.3):0
effect('Sweep',631+116*(f-7),873,1080,586,5-12*(f-7),splash)
let vial=cast?pulse(6,9,11.1,13.6):0
effect('Vial',362-151*vial,873-383*vial,142,214,-31-f*2,vial)
effect('Vial',960+394*vial,834-448*vial,132,198,-26+f*3,vial)
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers){
art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(p.swaps||{}))art[name]=await loadImage('pack/Rig/'+file)
}
for(let n of Object.keys(rig.effects))art[n]=await loadImage('pack/Rig/'+rig.effects[n])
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

