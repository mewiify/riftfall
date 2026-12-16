const fs=require('fs'),{createCanvas,loadImage,Path2D}=require('@napi-rs/canvas'),sharp=require('sharp')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180
const clips={Idle:48,Attack:36,Lunge:36,Hit:12},order=rig.layers.map(p=>p.name),clamp=x=>Math.max(0,Math.min(1,x)),ease=x=>.5-.5*Math.cos(Math.PI*clamp(x))
function key(mode,f){
 let idle=mode==='Idle',a=mode==='Attack',b=mode==='Lunge',hit=mode==='Hit'
 const pul=(l,m,n,r)=>ease((f-l)/(m-l))-ease((f-n)/(r-n))
 let t=f/47*2*Math.PI,w=idle?Math.sin(t):0,h=hit?pul(0,2,3,11):0
 let wind=a||b?pul(0,4,4,7):0,reach=a||b?pul(4,7,9,22):0,settle=a||b?pul(12,21,21,35):0
 let delay=a||b?pul(5,10,12,27):0,arc=a?pul(6,7,8,13):0,dash=b?pul(5,7,9,14):0
 const step=a||b?pul(3,7,18,27):0,foot=a||b?pul(3,5,5,7)+pul(18,22,22,27):0
 const dx=wind*46-reach*(b?102:123)+h*68+settle*14,dy=wind*38+reach*(b?27:73)+h*30+settle*14
 const lean=wind*10-reach*(b?24:17)+h*16+settle*3
 const arm=wind*-40+reach*(b?86:67)-h*24+settle*11+w*1.5
 const fore=wind*-36+reach*(b?112:89)-h*16+settle*4+2*w
 const sword=wind*(a?-99:13)+reach*(b?31:25)+arc*14-h*12+settle*8+1.7*w
 const controls={Body:[dx,dy,lean],Head:[0,0,.95*w+4*wind+reach*6+h*10-3*settle],
 Scarf:[0,0,.8*w+delay*2-3*h],Hair:[0,0,0],Back:[0,0,0],Sash:[0,0,1.8*w-21*delay+8*wind+19*h],
 Upper:[0,0,arm-lean],Cuff:[0,0,fore-arm],Grip:[0,0,sword-fore],
 Far:[0,0,-1.5*w+wind*26-reach*(b?60:41)+h*28-delay*9],
 LegL:[-(b?147:146)*step,-foot*44,wind*5+reach*3-2*h],
 LegR:[-26*reach,24*reach,wind*5-reach*17+6*h],
 CapeR:[0,0,1.7*w+6*wind-9*delay+h*6],CapeL:[0,0,-1.3*w+8*wind+delay*9-14*h]}
 const cache={root:{a:0,map:(x,y)=>[x,y]}}
 function resolve(n){
 if(cache[n])return cache[n]
 const p=P[n],parent=resolve(p.parent),[u,v]=p.canvasPivot,[x,y,r]=controls[n],a=parent.a+r,[i,j]=parent.map(u+x,v+y),co=Math.cos(a*D),si=Math.sin(a*D)
 return cache[n]={a,map:(x,y)=>[i+(x-u)*co-(y-v)*si,j+(y-v)*co+(x-u)*si]}
 }
 const face=h>.16?'Hit':idle&&f>=34&&f<37?'Blink':reach>.55?'Cast':b&&f>=20&&f<27?'Smile':'Head'
 let out=rig.layers.map(p=>{let z=resolve(p.name),[x,y]=z.map(p.left+p.width/2,p.top+p.height/2)
 return [p.name==='Head'?face:p.name,x,y,p.width,p.height,z.a]})
 let [x,y]=resolve('Grip').map(319,1212)
 out.push(['Sweep',x+374,y-84,865*arc,554*arc,(f-7)*-8],['Streak',x+343,y,852*dash,201*dash,0],['Flash',x,y,(arc+dash)*248,(arc+dash)*248,f*6])
 return out.map(p=>p.map(a=>typeof a==='string'?a:Math.round(a*100)/100))
}
function vfx(){
for(let n of ['Sweep','Streak','Flash']){
 const c=createCanvas(768,768),k=c.getContext('2d')
 function shape(d,col){k.fillStyle=col;k.fill(new Path2D(d))}
 if(n==='Sweep'){
 shape('M99 29Q-32 240 242 437Q377 525 737 572Q308 626 125 484L158 533Q-76 328 99 29Z','#f9bd7977')
 shape('M104 34Q-16 277 248 431L190 380Q375 520 746 569Q257 590 99 401L126 457Q-54 267 104 34Z','#fff3dc')
 shape('M60 171Q24 555 734 568Q126 578 65 338L89 421Q9 313 60 171Z','#ffffff')
 shape('M126 535Q316 660 661 614Q288 718 126 535Z','#fff4d1')
 }else if(n==='Streak'){
 shape('M21 384L702 127L423 327L750 292L250 395L657 579Z','#ffefcfb8')
 shape('M9 384L651 290L358 354L704 418Z','#fff')
 shape('M181 478L592 533L732 634Z','#fff2e4')
 }else{
 k.translate(384,384)
 for(let i=0;i<9;i++){k.rotate(2*Math.PI/9);let len=i%2?273:359;shape('M-17 -32L'+len+' 0L-17 32Z','#ebb275');shape('M0 -22L'+len*.79+' 0L0 22Z','#fff7db')}
 shape('M0 -346Q20 -20 348 0Q20 21 0 364Q-20 20 -364 0Q-20 -20 0 -346Z','#ffffff')
 }
 fs.writeFileSync('pack/Spells/'+n+'.png',c.toBuffer('image/png'))
}}
async function load(){
 vfx()
 for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
 for(let [n,file] of Object.entries(P.Head.swaps))art[n]=await loadImage('pack/Rig/'+file)
 for(let n of ['Flash','Streak','Sweep'])art[n]=await loadImage('pack/Spells/'+n+'.png')
}
function draw(mode,f,size=768){
 let c=createCanvas(size,size),ctx=c.getContext('2d')
 ctx.imageSmoothingQuality='high';ctx.scale(size/2048,size/2048);ctx.translate(494,475)
 for(let [n,x,y,w,h,r] of key(mode,f)){
 if(w<=0||h<=0)continue
 ctx.save();ctx.translate(x,y);ctx.rotate(r*D);ctx.drawImage(art[n],-w/2,-h/2,w,h);ctx.restore()
 }
 return c
}
module.exports={key,load,draw,clips,order}
async function run(){
await load()
let board=createCanvas(1536,1024),ct=board.getContext('2d')
ct.fillStyle='#ffefde';ct.fillRect(0,0,1536,1024)
const info={fps:24,origin:[632,1337],exportOrigin:[1126,1812],layers:order.concat('Sweep','Streak','Flash'),motion:{}}
for(let [j,[n,count]] of Object.entries(clips).entries()){
 let list=info.motion[n]=[]
 for(let f=0;f<count;f++)list.push(key(n,f))
 for(let [i,t] of (n==='Hit'?[0,2,3,5,7,10]:[0,4,6,7,10,17]).entries())ct.drawImage(draw(n,t,256),i*256,j*256)
}
fs.writeFileSync('pack/Rig/motion.json',JSON.stringify(info));fs.writeFileSync('key.png',board.toBuffer('image/png'))
}
if(require.main===module)run()
