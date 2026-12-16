const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))

function draw(mode,f,preview=false){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const idle=mode==='Idle', atk=mode==='Attack',cat=mode==='Catalyst',cloud=mode==='ToxicCloud',hit=mode==='Hit'
const wave=idle?sin(f*pi/8):0
const wind=atk?pulse(0,3,3,6):cloud?pulse(0,4,4,8):0
const thrust=atk?pulse(3,7,7,15):0
const toss=cloud?pulse(3,9,10,16):0
const magic=cat?pulse(1,7,9,15):0,open=cat&&f>=2&&f<14
const recoil=hit?pulse(0,3,4,14):0
const tail=idle?0:hit?-pulse(2,6,7,16):pulse(4,10,11,16)
const lean=-5*wind+9*thrust-9*toss+2*magic-13*recoil
const nod=.55*wave+4*thrust-4*toss+7*magic-4*recoil
const counter=-(lean+nod)*.9
const m={
 root:[0,0,0],Costume:[-12*wind+39*thrust+10*toss-42*recoil,23*wind+22*thrust-19*toss+15*magic+21*recoil,lean],
 Head:[0,0,nod],Hair:[0,0,0],Back:[0,0,0],
 'Locks-left':[0,0,counter+1.35*wave+7*tail+3*magic],
 'Locks-right':[0,0,counter-1.25*wave-4*tail-5*magic],
 'Coat-left':[0,0,1.75*wave+12*tail+12*toss+19*recoil],
 'Coat-right':[0,0,-1.45*wave-18*thrust-9*tail-6*toss],
 Belt:[0,0,1.6*wave-6*tail+7*recoil],
 Near:[0,0,open?12-7*magic:1.8*wave-21*wind+25*thrust-24*toss+25*recoil],
 Far:[0,0,open?-7+5*magic:-1.1*wave+9*wind+10*thrust-79*toss-32*recoil],
 'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face=(idle&&f>=11&&f<12)||magic>.2?'Blink':recoil>.14?'Hit':thrust>.48||toss>.47?'Cast':cat&&f>=12&&f<15?'Smile':'Head'
function apply(name){
let p=P[name];if(p)apply(p.parent)
const [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]
ctx.translate(cx+x,cy+y);ctx.rotate(a*D);if(m[name][3])ctx.scale(m[name][3],m[name][3]);ctx.translate(-cx,-cy)
}
const scale=.833;ctx.translate(720,792);ctx.scale(scale,scale);ctx.translate(-720,-720)
for(let part of rig.layers){
ctx.save()
let n=part.name
apply(n)
if(open&&(n==='Near'||n==='Far')){
 const a=rig.extra['Cast'+n];ctx.drawImage(art[a.name],a.left,a.top)
}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()
}
function orbit(n,x,y,a,w,h){
ctx.save();ctx.translate(x,y);ctx.rotate(a*D)
ctx.drawImage(art[n],-w/2,-h/2,w,h)
ctx.restore()
}
const v=open?1:0,ripple=sin((f-2)*pi/6)
orbit('Violet',480-magic*185,606-magic*(230+34*ripple),-37*magic,145*v,218*v)
orbit('Ruby',1065+magic*131,785-magic*(387-46*ripple),33*magic,136*v,206*v)
const size=cat?pulse(2,7,9,14):0
orbit('Seal',762,844-19*magic,0,697*size,247*size)
return preview?c:c.toBuffer('image/png')
}
async function load(){
for(let p of Object.values(rig.extra))art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)


}
module.exports={draw,load}
async function main(){
await load()
const modes={Idle:150,Attack:45,Catalyst:55,ToxicCloud:65,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='Catalyst'?9:mode==='ToxicCloud'?11:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1280,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
if(require.main===module)main().catch(e=>{console.error(e);process.exit(1)})












