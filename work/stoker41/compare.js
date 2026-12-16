const fs=require('fs'),sharp=require('sharp'),{createCanvas,GlobalFonts}=require('@napi-rs/canvas')
for (const [n,f] of Object.entries({Title:'georgia',Label:'segoeuib'}))GlobalFonts.registerFromPath('C:/Windows/Fonts/'+f+'.ttf',n)
;(async()=>{
const w=1600,h=920,can=createCanvas(w,h),c=can.getContext('2d'),gold='#efbf8a',white='#fff3de'
c.fillStyle='#241c2c';c.fillRect(0,0,w,h)
const type=(s,x,y,sz,font='Label',col=white,gap=0)=>{c.fillStyle=col;c.font=sz+'px '+font;c.textAlign='center';c.letterSpacing=gap+'px';c.fillText(s,x,y)}
const line=(x,y,w)=>{c.fillStyle='#6c5260';c.fillRect(x,y,w,1)}
type('RIFTFALL     /     STOKER     /     BATTLE PROPORTIONS',800,57,21,'Label',gold,4)
line(50,50,321);line(1229,50,321);line(50,618,1500);line(50,724,1500)
const layers=[]
let n=0
for(let path of ['../../outputs/Guard-Rig.png','../stoker4/pack/Rig/Assembled.png','pack/Rig/Assembled.png','../../outputs/Pyre-v2-Rig.png']){
let x=215+390*n
let img=await sharp(path).trim({threshold:30}).png().toBuffer()
for(let [height,y] of [[424,585],[110,868]]){
const {data,info}=await sharp(img).resize({height}).png().toBuffer({resolveWithObject:true})
console.log(n,height,info.width)
layers.push({input:data,left:x-Math.round(info.width/2),top:y-height})}
type(['Guard','Stoker','Stoker','Pyre'][n],x,674,39,'Title',n===2?gold:white)
type(['FRONTLINE','BEFORE','REVISED','BACK ROW'][n],x,705,15,'Label',gold,3)
n++
}
type('110 PX',800,901,14,'Label',gold,3)
let b=await sharp(can.toBuffer('image/png')).composite(layers).png().toBuffer()
fs.writeFileSync('pack/Rig-Comparison.png',b)
await sharp(b).resize(1050).toFile('compare.png')
})()
