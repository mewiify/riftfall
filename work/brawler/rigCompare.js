const sharp=require("sharp"),fs=require("fs"),{createCanvas,GlobalFonts}=require("@napi-rs/canvas")
for (let [n,f] of Object.entries({Title:"georgia",Label:"segoeuib"}))GlobalFonts.registerFromPath("C:/Windows/Fonts/"+f+".ttf",n)
;(async()=>{
const W=1480,H=1190,can=createCanvas(W,H),ctx=can.getContext("2d")
ctx.fillStyle="#251e2c";ctx.fillRect(0,0,W,H)
const cols=[302,750,1198],layers=[],gold="#e8bd87",ivory="#fff0e0"
const type=(txt,x,y,face,size,color,space=0,align="center")=>{ctx.fillStyle=color;ctx.font=size+"px "+face;ctx.textAlign=align;ctx.letterSpacing=space+"px";ctx.fillText(txt,x,y)}
const rule=(x,y,w)=>{ctx.fillStyle="#735663";ctx.fillRect(x,y,w,1)}
type("RIFTFALL    /    BRAWLER    /    RIG CHECK",W/2,65,"Label",21,gold,4)
rule(56,57,346);rule(1078,57,346)
rule(56,765,1368)
for(let [k,[height,y]] of [[56,836],[80,955],[110,1104]].entries()) type(height+" px",54,y+6,"Label",18,gold,1,"left")
for (let [i,n] of ["Brawler-v1","Rig","Guard-v1"].entries()){
const x=cols[i],buf=false?await sharp('work/brawler/Reference-idle.png').extract({left:9,top:17,width:435,height:621}).png().toBuffer():await sharp(i===1?"work/brawler/pack/Rig/Assembled.png":"outputs/"+n+".png").trim({threshold:18}).png().toBuffer()
for(let [h,y] of [[486,609],[56,864],[80,995],[110,1159]]){
const {data,info}=await sharp(buf).resize({height:h}).png().toBuffer({resolveWithObject:true})
layers.push({input:data,left:x-Math.round(info.width/2),top:y-h})
}
type(["Approved","Playable rig","Guard"][i],x,678,"Title",39,i===1?gold:ivory)
type(["REFERENCE","COMMON    /    FRONTLINE","COMMON    /    FRONTLINE"][i],x,720,"Label",15,gold,3)
}
const result=await sharp(can.toBuffer("image/png")).composite(layers).png().toBuffer()
fs.writeFileSync("work/brawler/pack/Rig-Comparison.png",result)
await sharp(result).resize(1050).toFile("work/brawler/final-lineup.png")
})()


