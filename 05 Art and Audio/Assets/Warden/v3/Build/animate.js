const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const t=f*pi/8, idle=mode==='Idle', taunt=mode==='Taunt'
const breath=idle?sin(t):0, bash=mode==='Attack'?pulse(4,7,8,15):0
const prep=mode==='Attack'?pulse(0,4,4,7):0
const brace=mode==='Bulwark'?pulse(0,8,10,16):0
const roar=taunt?pulse(1,7,10,16):0
const raise=taunt?pulse(2,7,10,15):0
const raised=taunt&&f>=4.666&&f<12.667
const dip=taunt?pulse(0,2,2,5):0
const hit=mode==='Hit'?pulse(0,2,3,11):0
const follow=mode==='Attack'?pulse(5,9,9,16):mode==='Hit'?-pulse(2,4,4,14):0
const lean=-5*prep+13*bash-12*hit+4*brace-6*roar
const grip=1.15*breath+15*prep-35*bash+52*brace-21*hit-13*roar
const fist=raised?(-56+85*raise):(-1.6*breath-16*prep+56*bash-40*brace+29*hit+66*raise-12*dip)
const m={
root:[0,0,0],
Costume:[-21*prep+39*bash-32*hit,18*prep+43*bash+23*hit+56*brace-14*roar+14*dip,lean],
Head:[0,0,.75*breath-2*bash+3*prep-7*hit+5*brace-9*roar],
Hair:[0,0,.55*breath+2*follow],Helmet:[0,0,0],
Cape:[0,-32*brace-18*hit-13*bash,1.9*breath+9*follow-5*prep+4*brace+9*roar+8*hit],
'Arm-fist':[0,0,fist],
'Arm-shield':[-27*brace,7*brace+20*bash,grip],
Shield:[0,0,-lean-grip+.7*breath+-7*bash-9*brace+17*hit],
'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face='Head'
if(idle&&f>=11&&f<12)face='Blink'
if(roar>.61||bash>.65)face='Cast'
if(hit>.2)face='Hit'
if(taunt&&f>=12&&f<15)face='Smile'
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
if(n==='Arm-fist'&&raised){
 const r=rig.raised
 ctx.drawImage(art.Raised,r.canvasPivot[0]-r.pivot[0],r.canvasPivot[1]-r.pivot[1])
}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()
}
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

art.Raised=await loadImage('pack/Rig/'+rig.raised.file)
const modes={Idle:150,Attack:45,Taunt:60,Bulwark:55,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='Taunt'?9:mode==='Bulwark'?9:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1280,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})








