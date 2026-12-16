const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const act=mode==='Attack',power=mode==='Protect',idle=mode==='Idle', t=f*pi/8
const wind=act?pulse(0,4,4,7):0
const bash=act?pulse(4,7,8,15):0
const brace=power?pulse(0,7,10,16):0
const hit=mode==='Hit'?pulse(0,2,3,12):0
const rock=idle?sin(t):0
const lean=-5*wind+10*bash-10*hit+3*brace
const grip=1.2*rock+16*wind-42*bash+43*brace-13*hit
const m={
root:[0,0,0],
Costume:[-26*wind+45*bash-30*hit,22*wind+26*bash+20*hit+34*brace,lean],
Head:[0,0,.85*rock-4*bash+4*wind-5*hit+2*brace],
'Hair-front':[0,0,.5*rock-2*bash+1.8*hit],'Hair-back':[0,0,.5*rock+1.4*bash-1.5*hit],
Cape:[0,0,2*rock+17*bash-5*wind+5*brace+6*hit],
'Arm-fist':[0,0,-1.7*rock-21*wind+38*bash-46*brace+24*hit],
'Arm-shield':[0,-28*brace,grip],Shield:[0,0,-lean-grip+.6*rock+2*bash+10*brace+14*hit],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f===11)face='Blink'
if(brace>.59||bash>.55)face='Cast'
if(hit>.2)face='Hit'
if(power&&f>=12&&f<15)face='Smile'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.86;ctx.translate(720,777);ctx.scale(scale,scale);ctx.translate(-720,-720)
for(let part of rig.layers){
ctx.save()
let n=part.name
apply(n)
ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()
}
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

const modes={Idle:150,Attack:45,Protect:60,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='Protect'?9:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1024,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})



