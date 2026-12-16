const fs=require('fs'),sharp=require('sharp'),{PNG}=require('pngjs'),{createCanvas,GlobalFonts}=require('@napi-rs/canvas')
const source=PNG.sync.read(fs.readFileSync('render.png')),d=source.data
let left=source.width,right=0,top=source.height,bottom=0
for(let j=3;j<d.length;j+=4){
 if(d[j]<10){d[j]=d[j-1]=d[j-2]=d[j-3]=0;continue}
 let x=(j>>2)%source.width,y=Math.floor((j>>2)/source.width)
 left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y)
}
const padded=new PNG({width:1440,height:1440})
PNG.bitblt(source,padded,0,0,source.width,source.height,720-Math.round((left+right)/2),1337-bottom)
fs.writeFileSync('Grunt-v1.png',PNG.sync.write(padded))
console.log({left,right,top,bottom})
for(const [n,f] of Object.entries({Title:'georgia',Label:'segoeuib'}))GlobalFonts.registerFromPath("C:/Windows/Fonts/"+f+".ttf",n)
;(async()=>{
const w=1660,h=1140,c=createCanvas(w,h),ctx=c.getContext('2d')
ctx.fillStyle='#241c2a';ctx.fillRect(0,0,w,h)
const gold='#edc699',paper='#fff0e2'
const type=(txt,x,y,face,size,color,space=0,align="center")=>{ctx.fillStyle=color;ctx.font=size+"px "+face;ctx.textAlign=align;ctx.letterSpacing=space+"px";ctx.fillText(txt,x,y)}
type('RIFTFALL     /     GRUNT     /     DESIGN 01',w/2,59,"Label",21,gold,4)
function rule(x,y,w){ctx.fillStyle='#655161';ctx.fillRect(x,y,w,1)}
rule(64,51,398);rule(1198,51,398);rule(60,724,1540)
for(let [px,y] of [[56,808],[80,940],[110,1090]])type(px+' px',48,y-px/2+7,'Label',18,gold,1,'left')
const layers=[]
for(let [i,file] of [process.argv[2]+'/Guard/Rig/Assembled.png','Grunt-v1.png','Reference-v1.png'].entries()){
 const x=[318,830,1342][i]
 const buf=i===2?await sharp(file).extract({left:31,top:28,width:447,height:550}).flop().png().toBuffer():await sharp(file).trim({threshold:16}).png().toBuffer()
 for(let [height,y] of [[490,598],[56,808],[80,940],[110,1090]]){
 let {data,info}=await sharp(buf).resize({height}).png().toBuffer({resolveWithObject:true})
 layers.push({input:data,left:x-Math.round(info.width/2),top:y-height})
 console.log(i,height,info.width)
 }
 type(['Guard','Grunt','Reference'][i],x,654,'Title',39,i===1?gold:paper)
 type(['PLAYER   /   FRONTLINE','ENEMY   /   FRONTLINE','MIRRORED STANCE'][i],x,694,'Label',14,gold,2)
}
await sharp(c.toBuffer('image/png')).composite(layers).png().toFile('Grunt-v1-Comparison.png')
await sharp('Grunt-v1-Comparison.png').resize(980).toFile('board.png')
})()
