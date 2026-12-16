const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'

const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
// The armor stays planted in idle. Only the head and arms breathe.
const breath=mode==='Idle'?sin(f*pi/8):0
const hit=mode==='Hit'?pulse(0,2,3,11):0
const prep=mode==='Attack'?pulse(0,4,4,7):0
const bash=mode==='Attack'?pulse(4,7,8,16):0
const roar=mode==='Taunt'?pulse(0,6,9,16):0
const guard=mode==='Bulwark'?pulse(0,6,10,16):0
const shake=roar*sin(f*1.6)
const lean=7*bash-4*prep-7*hit-2*roar+3*guard
const m={
root:[0,0,0],
Costume:[-23*prep+49*bash-35*hit,14*prep+11*bash-10*roar+33*guard+13*hit,lean],
Head:[0,0,1.1*breath-4*roar+2*bash-3*hit+1],
Hair:[0,0,.8*breath],Helmet:[0,0,0],
'Arm-fist':[0,0,.65*breath+94*roar+3*shake-20*prep+15*bash-21*guard+28*hit],
'Arm-shield':[-72*guard-27*prep,-104*guard-20*bash,.55*breath+10*prep-17*bash+12*guard-10*hit+7*roar],
Shield:[0,0,-8*prep+9*bash-14*guard+23*hit+3*roar],
'Leg-left':[0,0,3*bash],'Leg-right':[0,-35*hit,-21*hit]
}
let face='Head'
if(mode==='Idle'&&f===11)face='Blink'
if(roar>.58)face='Cast'
if(hit>.27)face='Hit'
if(prep>.7)face='Blink'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)
}
const scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)
for(let part of rig.layers){
ctx.save()
let n=part.name
{apply(n);ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)}
ctx.restore()
}
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

const modes={Idle:150,Attack:50,Taunt:65,Bulwark:65,Hit:45}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:['Taunt','Bulwark'].includes(mode)?7:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1280,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})

