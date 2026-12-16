const {createCanvas,loadImage}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180,sin=Math.sin,pi=Math.PI
const dir='pack/Animation/',trim=v=>Math.max(0,Math.min(v,1)),ease=x=>.5-.5*Math.cos(pi*trim(x))
Object.assign(P.Gloves,P.Gloves.runtime)
function draw(mode,f,preview=false){
const c=createCanvas(1440,1440),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high'


const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))
const idle=mode==='Idle', atk=mode==='Attack',line=mode==='LineUp',big=mode==='LongShot',hit=mode==='Hit'
const t=f*pi/8,wave=idle?sin(t):0
const lift=atk?pulse(0,5,7,15):line?pulse(0,7,9,16):big?pulse(0,8,11,16):0
const rush=atk?pulse(4,7,7,10):line?pulse(7,9,9,12):big?pulse(8,11,11,14):0
const lag=idle?0:hit?-pulse(2,5,6,15):pulse(2,9,10,16)
const stagger=hit?pulse(0,3,4,13):0
const lean=lift*(big?-6:line?7:5)-5*rush-13*stagger
const bend=lift*(big?0:line?41:22)+12*rush+22*stagger
const turn=30-lean+wave*.7-lift*(big?10:line?30:23)-4*rush-13*stagger
const m={
 root:[0,0,0],Costume:[lift*(big?8:21)-27*rush-36*stagger,bend,lean],
 Head:[0,0,.7*wave+lift*(big?-4:line?6:2)-4*stagger],
 Hair:[0,0,.7*wave+lag*2],Back:[0,0,.5*wave+lag*3],
 'Cape-left':[0,0,2.5*wave+lag*(big?10:17)+lift*(big?2:3)+stagger*15],
 'Cape-right':[0,0,-1.9*wave-11*lag-7*lift-20*stagger],
 Owl:[0,0,-2.1*wave+lift*(big?-4:line?7:4)-5*rush+11*stagger],
 Gloves:[wave*1.5+lift*(big?18:54)-26*rush,3*wave-lift*(big?41:64)-11*rush-26*stagger,turn],
 'Leg-left':[0,0,0],'Leg-right':[0,0,0]
}
let face=idle&&f>=11&&f<12?'Blink':stagger>.14?'Hit':lift>.49?'Cast':big&&f>=13&&f<15?'Smile':'Head'
for(const [n,{cuff,hand}] of Object.entries(rig.joints)){
 const p=P[n],g=P.Gloves,[x,y]=g.canvasPivot,[u,v]=p.canvasPivot
 const dx=hand[0]-g.pivot[0],dy=hand[1]-g.pivot[1],c=Math.cos(turn*D),s=sin(turn*D)
 const tx=x+m.Gloves[0]+dx*c-dy*s,ty=y+m.Gloves[1]+dx*s+dy*c
 const a=cuff[0]-p.pivot[0],b=cuff[1]-p.pivot[1]
 const angle=Math.atan2(ty-v,tx-u)-Math.atan2(b,a)
 const scale=Math.min(1.2,Math.max(.72,Math.hypot(tx-u,ty-v)/Math.hypot(a,b)))
 m[n]=[tx-u-scale*(a*Math.cos(angle)-b*sin(angle)),ty-v-scale*(a*sin(angle)+b*Math.cos(angle)),angle/D,scale]
}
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
ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)
ctx.restore()
}
return preview?c:c.toBuffer('image/png')
}
async function load(){
for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
for(let [name,file] of Object.entries(P.Head.swaps))art[name]=await loadImage('pack/Rig/'+file)


}
module.exports={draw,load}
async function main(){
await load()
const modes={Idle:150,Attack:45,LineUp:55,LongShot:65,Hit:30}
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
info.clips[mode]={sheet:mode+'.png',frameMs:delay,loop:mode==='Idle',releaseFrame:mode==='LineUp'?9:mode==='LongShot'?11:mode==='Attack'?8:null}
}
fs.writeFileSync(dir+'clips.json',JSON.stringify(info,null,2))
await sharp({create:{width:1280,height:1280,channels:4,background:'#fff9ef'}}).composite(contact).png().toFile('check.png')
}
if(require.main===module)main().catch(e=>{console.error(e);process.exit(1)})











