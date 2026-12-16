const fs=require('fs'),{createCanvas,loadImage,Path2D}=require('@napi-rs/canvas'),sharp=require('sharp')
const rig=require('./pack/Rig/layout.json'), P=Object.fromEntries(rig.layers.map(p=>[p.name,p])),art={},D=Math.PI/180
const clips={Idle:48,Attack:36,GlacierCut:36,IceArmor:36,Hit:12},order=rig.layers.map(p=>p.name),clamp=x=>Math.max(0,Math.min(1,x)),ease=x=>.5-.5*Math.cos(Math.PI*clamp(x))
const fx=['Sweep','Ice','Flash','Wall','Halo']
function key(mode,f){
 const idle=mode==='Idle',a=mode==='Attack',b=mode==='GlacierCut',shield=mode==='IceArmor',hit=mode==='Hit'
 const pul=(l,m,n,r)=>ease((f-l)/(m-l))-ease((f-n)/(r-n))
 let t=f/47*2*Math.PI,w=idle?Math.sin(t):0,h=hit?pul(0,2,3,11):0
 let i=b?12:7
 let wind=a||b?pul(0,i-3,i-3,i):0,reach=a||b?pul(i-3,i,i+2,i+14):0,settle=a||b?pul(i+5,i+14,i+14,35):0
 let delay=a||b?pul(i-1,i+3,i+5,i+18):0,arc=a||b?pul(i-1,i,i+1,i+6):0
 const step=a||b?pul(i-4,i,i+8,i+18):0,foot=a||b?pul(i-4,i-2,i-2,i)+pul(i+8,i+13,i+13,i+18):0
 const ward=shield?pul(0,10,22,35):0,wall=shield?pul(5,10,22,32):0,pre=shield?pul(0,4,4,10):0
 const dx=-wind*47+reach*(b?164:111)-h*65-settle*8-ward*20,dy=wind*29+reach*(b?66:38)+h*23+settle*19+61*ward-18*pre
 const lean=-wind*9+reach*(b?21:14)-h*18-settle*2+ward*7
 let arm=wind*(b?59:44)-reach*(b?99:102)+h*24-settle*9+w*1.35-94*ward+12*pre
 const lift=(a||b)?pul(i+3,i+7,i+8,i+14):0
 let sword=wind*(b?44:36)-reach*(b?130:113)+h*16-settle*2+1.5*w-31*lift-46*ward+8*pre
 const carry= (a||b)?pul(i+4,i+10,i+13,i+22):0
 arm-=carry*88+ (shield?pul(2,6,26,34)*22:0) + (a&&f===6?13:0)
 sword+=carry*13+(shield?25*pul(2,5,6,10)+31*pul(22,27,31,35):0)
 const controls={Body:[dx,dy,lean],Head:[0,0,1.2*w-3*wind-6*reach-10*h+6*ward+3*settle],
 Lining:[0,0,1.6*w+10*delay],Skirt:[0,0,2*w+17*delay-8*wind-18*h],
 Upper:[0,0,arm-lean],Grip:[0,0,sword-arm],Pauldron:[0,0,arm*.11-lean*.2],
 Far:[0,0,-1.5*w-28*wind+reach*(b?53:33)-h*31-delay*8+ward*27],
 LegL:[0,0,wind*-4+reach*(b?19:11)+h*-5+ward*5],
 LegR:[(b?192:137)*step,-foot*65,wind*-3-reach*5-3*h-4*ward],
 CapeR:[0,-32*reach,2*w+6*wind-18*delay-20*reach+h*-14-12*ward],CapeL:[0,0,-2*w+5*wind+delay*9+9*h+8*ward]}
 const cache={root:{a:0,map:(x,y)=>[x,y]}}
 function resolve(n){
 if(cache[n])return cache[n]
 const p=P[n],parent=resolve(p.parent),[u,v]=p.canvasPivot,[x,y,r]=controls[n],a=parent.a+r,[i,j]=parent.map(u+x,v+y),co=Math.cos(a*D),si=Math.sin(a*D)
 return cache[n]={a,map:(x,y)=>[i+(x-u)*co-(y-v)*si,j+(y-v)*co+(x-u)*si]}
 }

 const face=h>.16?'Hit':idle&&f>=34&&f<37?'Blink':reach>.47||wall>.5?'Cast':b&&f>=24&&f<29?'Smile':'Head'
 let out=rig.layers.map(p=>{let z=resolve(p.name),[x,y]=z.map(p.left+p.width/2,p.top+p.height/2)
 return [p.name==='Head'?face:p.name,x,y,p.width,p.height,z.a]})

 let [x,y]=resolve('Grip').map(132,1302)
 const burst=shield?pul(8,10,11,18):arc, charge=b?pul(3,9,11,13):0
 const [hx,hy]=resolve('Grip').map(487,941)
 out.push(['Sweep',x-460,y+(b?218:145),arc*(b?1060:1060),arc*(b?598:578),(f-i)*-6+(b?-7:0)],['Ice',x-83,y-3,arc*(b?514:0),arc*(b?493:0),0],['Flash',shield?1001:x,shield?1134:y,burst*(b?290:233),burst*(b?290:233),f*7],['Wall',893,1346-478*wall,1060*wall,955*wall,0],['Halo',b?hx:864,b?hy:885,(charge+wall)*719,(charge+wall)*715,5*f])
  return out.map(p=>p.map(a=>typeof a==='string'?a:Math.round(a*100)/100))
}
function vfx(){
for(let n of fx){
 const c=createCanvas(768,768),k=c.getContext('2d')
 function shape(d,col){k.fillStyle=col;k.fill(new Path2D(d))}
 function crystal(x,y,w,h,a){
 k.save();k.translate(x,y);k.rotate(D*a);k.scale(w/100,h/420)
 const gradient=(a,b)=>{let g=k.createLinearGradient(0,-410,0,-5);g.addColorStop(0,a);g.addColorStop(1,b);return g}
 shape('M0 0 L-53 -91 -35 -302 7 -420 54 -190 48 -48Z',gradient('#e4ffffed','#72bfff84'))
 shape('M0 0 L-42 -91 -30 -301 7 -415 16 -201Z',gradient('#31b6ff88','#232491c9'))
 shape('M0 0 L16 -201 7 -415 50 -189 40 -54Z',gradient('#b2edffb0','#526dd69a'))
 shape('M0 0 L-17 -143 16 -201 41 -54Z',gradient('#3556ce','#5060d88c'))
 shape('M-33 -298 L7 -420 52 -191 11 -263 17 -190 0 -318Z','#efffff')
 shape('M0 0 L-42 -91 19 -172 -28 -93Z','#beeaff')
 shape('M-39 -98L-15 -184 6 -410 -1 -278 -24 -90Z','#b8ffff75')
 shape('M-12 -185L-30 -296 -40 -145 12 -240Z','#ffffff44')
 shape('M9 -403L40 -166 14 -239Z','#ecffffc9')
 shape('M-39 -93L-4 -161 38 -69 0 -8Z','#72dfff65')
 shape('M-24 -43L12 -187 3 -82Z','#eaffff78')
 shape('M-52 -90L-35 -302 6 -419 -28 -294 -47 -85Z','#e3ffff')
 k.restore()
 }
 if(n==='Sweep'){
 k.translate(0,768); k.scale(1,-1)
 shape('M99 29Q-32 240 242 437Q377 525 737 572Q308 626 125 484L158 533Q-76 328 99 29Z','#286af298')
 shape('M104 34Q-16 277 248 431L190 380Q375 520 746 569Q257 590 99 401L126 457Q-54 267 104 34Z','#71deff')
 shape('M60 171Q24 555 734 568Q126 578 65 338L89 421Q9 313 60 171Z','#ffffff')
 shape('M126 535Q316 660 661 614Q288 718 126 535Z','#b5eaff')

 }else if(n==='Wall'){
 shape('M42 670 Q380 846 716 613 Q365 761 42 624Z','#a8faff')
 shape('M615 681Q457 449 720 145L678 617Z','#75c9fc77')
 for(let j of [0,1,2]){crystal(520+j*57,702-j*28,145,674-j*118,7+7*j);crystal(174-j*24,693,87,421-j*115,-21-8*j)}
 for(let j=0;j<11;j++){let x=90+j*56,y=287+142*Math.sin(17*j);shape('M'+x+' '+y+'l7 -21 7 18 -8 13Z','#a6efffcc')}
 for(let j=0;j<8;j++)crystal(200+j*49,735-2*(j-4)**2,66,68+55*Math.sin(j*1.5)**2,12*j-45)
 }else if(n==='Ice'){
 for(let j=0;j<9;j++)crystal(381,390,28+23*(j%2),276+66*Math.cos(j*7),j*40)
 }else if(n==='Halo'){
 k.translate(384,384)
 for(let i=0;i<6;i++){
 k.rotate(Math.PI/3);shape('M0 -366L11 -311 0 -268 -11 -311Z','#c5ffff')
 shape('M6 -311 Q159 -315 262 -166 L225 -196 Q165 -302 6 -311Z','#75eaff')
 shape('M5 -288 L240 -149 180 -166Z','#51a1ed')
 }
 }else{
 k.translate(384,384)
 for(let i=0;i<9;i++){k.rotate(2*Math.PI/9);let len=i%2?273:359;shape('M-17 -32L'+len+' 0L-17 32Z','#61aaff');shape('M0 -22L'+len*.79+' 0L0 22Z','#bfffff')}
 shape('M0 -346Q20 -20 348 0Q20 21 0 364Q-20 20 -364 0Q-20 -20 0 -346Z','#ffffff')
 }
 fs.writeFileSync('pack/Spells/'+n+'.png',c.toBuffer('image/png'))
}}
async function load(){
 vfx()
 for(let p of rig.layers)art[p.name]=await loadImage('pack/Rig/'+p.file)
 for(let [n,file] of Object.entries(P.Head.swaps))art[n]=await loadImage('pack/Rig/'+file)
 for(let n of fx)art[n]=await loadImage('pack/Spells/'+n+'.png')
}
function draw(mode,f,size=768){
 let c=createCanvas(size,size),ctx=c.getContext('2d')
 ctx.imageSmoothingQuality='high';ctx.scale(size/2400,size/2400);ctx.translate(392,644)
 for(let [n,x,y,w,h,r] of key(mode,f)){
 if(w<=0||h<=0)continue
 ctx.save();ctx.translate(x,y);ctx.rotate(r*D);ctx.drawImage(art[n],-w/2,-h/2,w,h);ctx.restore()
 }
 return c
}
module.exports={key,load,draw,clips,order}
async function run(){
await load()
let board=createCanvas(1536,1280),ct=board.getContext('2d')
ct.fillStyle='#ffefde';ct.fillRect(0,0,1536,1280)
const info={fps:24,origin:[805,1337],exportOrigin:[1197,1981],layers:order.concat(fx),motion:{}}
for(let [j,[n,count]] of Object.entries(clips).entries()){
 let list=info.motion[n]=[]
 for(let f=0;f<count;f++)list.push(key(n,f))
 for(let [i,t] of (n==='Hit'?[0,2,3,5,7,10]:n==='GlacierCut'?[0,9,11,12,17,24]:n==='IceArmor'?[0,5,9,11,17,27]:[0,4,6,7,10,17]).entries())ct.drawImage(draw(n,t,256),i*256,j*256)
}
fs.writeFileSync('pack/Rig/motion.json',JSON.stringify(info));fs.writeFileSync('key.png',board.toBuffer('image/png'))
}
if(require.main===module)run()
