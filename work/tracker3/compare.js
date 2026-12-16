const sharp=require("sharp"),fs=require("fs"),{createCanvas,GlobalFonts}=require("@napi-rs/canvas")
for (let [n,f] of Object.entries({Title:"georgia",Label:"segoeuib"}))GlobalFonts.registerFromPath("C:/Windows/Fonts/"+f+".ttf",n)
;(async()=>{
const W=1840,H=1190,can=createCanvas(W,H),ctx=can.getContext("2d")
ctx.fillStyle="#271e30";ctx.fillRect(0,0,W,H)
const cols=[324,744,1164,1584],layers=[],gold="#e8bd87",ivory="#fff0e0"
const type=(txt,x,y,face,size,color,space=0,align="center")=>{ctx.fillStyle=color;ctx.font=size+"px "+face;ctx.textAlign=align;ctx.letterSpacing=space+"px";ctx.fillText(txt,x,y)}
const rule=(x,y,w)=>{ctx.fillStyle="#735663";ctx.fillRect(x,y,w,1)}
type("RIFTFALL    /    TRACKER    /    DESIGN 03",W/2,65,"Label",21,gold,4)
rule(56,57,510);rule(1274,57,510)
rule(56,765,1728)
for(let [k,[height,y]] of [[56,836],[80,955],[110,1104]].entries()) type(height+" px",54,y+6,"Label",18,gold,1,"left")
for (let [i,n] of ["Guard-v1","Tracker-Dart-Frog-v3","Pyre-v2","Warden-v2"].entries()){
const x=cols[i],buf=await sharp("outputs/"+n+".png").trim({threshold:18}).png().toBuffer()
for(let [h,y] of [[486,609],[56,864],[80,995],[110,1159]]){
const {data,info}=await sharp(buf).resize({height:h}).png().toBuffer({resolveWithObject:true})
layers.push({input:data,left:x-Math.round(info.width/2),top:y-h})
}
type(["Guard","Tracker","Pyre","Warden"][i],x,678,"Title",39,i===1?gold:ivory)
type(["FRONTLINE","DART FROG","FIRE MAGE","GUARDIAN"][i],x,720,"Label",15,gold,3)
}
const result=await sharp(can.toBuffer("image/png")).composite(layers).png().toBuffer()
fs.writeFileSync("outputs/Tracker-v3-Comparison.png",result)
await sharp(result).resize(1050).toFile("work/tracker3/lineup.png")
})()
