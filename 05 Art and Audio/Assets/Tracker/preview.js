const sharp=require("sharp"),fs=require("fs")
process.chdir(__dirname)
fs.mkdirSync('Animation',{recursive:true})
const W=480,H=480,bg='#00000000'
async function sprite(name,size,x,y,angle=0){
 let {data,info}=await sharp('Art/'+name+'.png').resize(size,size,{fit:'contain',background:bg}).rotate(angle,{background:bg}).png().toBuffer({resolveWithObject:true})
 return {input:data,left:Math.round(x-info.width/2),top:Math.round(y-info.height/2)}
}
async function write(raw,name){
await sharp(Buffer.concat(raw),{raw:{width:W,height:H*raw.length,pageHeight:H,channels:4}}).webp({quality:89,effort:2,loop:0,delay:raw.map(()=>50)}).toFile(name+'.webp')
}
async function run(){
let all=[]
for(let [clip,count] of Object.entries({Idle:56,Attack:16,Volley:20,Hit:11})){
 let frames=[]
 for(let i=0;i<count;i++){
 let t=i/20,n='Idle',x=240,y=430,s=370,r=0,fx=[]
 if(clip==='Idle'){
 n=i>=51&&i<=52?'Blink':'Idle'
 s+=Math.round(5*Math.sin(t*Math.PI/1.4));r=Math.sin(t*Math.PI/1.4)
 }else if(clip==='Attack'){
 if(t<.16){r=t*50;x+=t*100}
 else if(t<.5){n='Attack';x-=31*Math.sin((t-.16)*9);r=-3}
 if(i>=5&&i<9)fx.push(await sprite('Flask',55,103-(i-5)*19,185-20*Math.sin((i-5)*1.1),90*(i-5)))
 if(i>=9&&i<13)fx.push(await sprite('Splash',65+(i-9)*12,63,209))
 }else if(clip==='Volley'){
 if(t<.16)n='Blink'
 else if(t<.86){n='Volley';y-=28*Math.sin((t-.16)*Math.PI/.7)}
 for(let j of [0,1]){
 let k=i-6-j
 if(k>=0&&k<6)fx.push(await sprite('Rain',92,113+305*j-k*12,75+k*49))
 if(k>=6&&k<10)fx.push(await sprite('Splash',85+(k-6)*12,65+326*j,365))
 }
 }else if(t<.38){n='Hit';let f=Math.sin(t*Math.PI/.38);x+=35*f;y-=12*f;r=7*f}
 let body=await sprite(n,s,x,y-s/2,r)
 let frame=await sharp({create:{width:W,height:H,channels:4,background:bg}}).composite([body,...fx]).raw().toBuffer()
 frames.push(frame)
 }
 await write(frames,'Animation/'+clip)
 all.push(...frames)
}
await write(all,'Tracker-Motion')
console.log((await sharp('Tracker-Motion.webp',{animated:true}).metadata()).pages)
}
run()
