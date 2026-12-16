const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
function draw(mode,f){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const act=mode==='Attack',power=mode==='Regen',idle=mode==='Idle',t=f*pi/8
const throwNow=(act&&f>=5.8&&f<11.7)||(power&&f>=4&&f<13)
const wind=(act||power)?pulse(0,3.6,3.6,7):0
const toss=act?pulse(3.6,7,8,16):power?pulse(3,7,10,16):0
const hit=mode==='Hit'?pulse(0,2,3,11):0
const rock=idle?sin(t):0
const lean=-5*wind+(power?1:8)*toss-10*hit
const m={
root:[0,0,0],
Costume:[-10*wind+23*toss-22*hit,19*wind+11*toss+15*hit,lean],
Head:[0,0,.9*rock-(power?-6:3)*toss+2*wind-5*hit],
'Hair-front':[0,0,.38*rock],'Hair-back':[0,0,1.7*rock+4*toss-3*hit],
Cape:[0,0,1.9*rock+9*toss-5*hit],
'Arm-grip':[0,0,throwNow?(power?-37:-5)*toss:2*rock+17*wind-7*toss-19*hit],
'Arm-rest':[0,0,-2*rock+13*wind+(power?46:-41)*toss-32*hit],
'Leg-left':[0,0,0],'Leg-right':[0,-16*hit,-16*hit]
}
let face='Head'
if(idle&&f>=11&&f<12.2)face='Blink'
if(toss>.23)face=power?'Blink':'Cast'
if(hit>.11)face=hit>.58?'Hit':'Startled'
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
if(n==='Arm-grip'&&throwNow){
 ctx.drawImage(art.Throw,part.canvasPivot[0]-310,part.canvasPivot[1]-70)
}else{
 ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
}
ctx.restore()
}
// Keep the effect slots in one stable order even while hidden.
const bloom=power?pulse(4,7,10,13):act?pulse(5.8,6.8,9,11.7):0
for(let [i,d] of [-1,1,-1,1].entries()){
 const side=i<2,scale=bloom*(power?1:side?.93:0),phase=t+i*1.9
 const x=735+d*(side?466:380)+20*sin(phase), y=(side?491:777)+41*sin(phase+1.6)
 ctx.save();ctx.translate(x,y);ctx.rotate((power?8:20)*d*D+sin(phase)*.14)
 ctx.drawImage(art.Potion,-60*scale,-88*scale,120*scale,176*scale);ctx.restore()
}
const seal=power?pulse(3.5,7,10,14):0
ctx.drawImage(art.Seal,746-434*seal,892-141*seal,868*seal,282*seal)
return c.toBuffer('image/png')
}
async function main(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)

art.Throw=await loadImage('pack/Rig/Parts/Throw.png')
for(let n of ['Potion','Seal'])art[n]=await loadImage('pack/Spells/'+n+'.png')
const modes={Idle:150,Attack:45,Regen:55,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='Regen'?9:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1024,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
main().catch(e=>{console.error(e);process.exit(1)})

