const sharp=require("sharp"),fs=require("fs"),{createCanvas,GlobalFonts}=require("@napi-rs/canvas")
for (let [n,f] of Object.entries({Title:"georgia",Label:"segoeuib"}))GlobalFonts.registerFromPath("C:/Windows/Fonts/"+f+".ttf",n)
;(async()=>{
await sharp("work/stoker2/master.png").extend({top:50,bottom:50,left:21,right:21,background:"#00000000"}).toFile("outputs/Stoker-v3.png")
const W=2260,H=1190,can=createCanvas(W,H),ctx=can.getContext("2d")
ctx.fillStyle="#271e30";ctx.fillRect(0,0,W,H)
const cols=[308,728,1148,1568,1988],layers=[],gold="#e8bd87",ivory="#fff0e0"
const type=(txt,x,y,face,size,color,space=0,align="center")=>{ctx.fillStyle=color;ctx.font=size+"px "+face;ctx.textAlign=align;ctx.letterSpacing=space+"px";ctx.fillText(txt,x,y)}
const rule=(x,y,w)=>{ctx.fillStyle="#735663";ctx.fillRect(x,y,w,1)}
type("RIFTFALL    /    STOKER    /    DESIGN 03",W/2,65,"Label",21,gold,4)
rule(56,57,510);rule(1694,57,510)
rule(56,765,2148)
for(let [k,[height,y]] of [[56,836],[80,955],[110,1104]].entries()) type(height+" px",54,y+6,"Label",18,gold,1,"left")
for (let [i,n] of ["Warden-v2","Guard-v1","Stoker-v3","Pyre-v2","Tracker-Dart-Frog-v3"].entries()){
const x=cols[i],buf=await sharp("outputs/"+n+".png").trim({threshold:18}).png().toBuffer()
for(let [h,y] of [[486,609],[56,864],[80,995],[110,1159]]){
const {data,info}=await sharp(buf).resize({height:h}).png().toBuffer({resolveWithObject:true})
layers.push({input:data,left:x-Math.round(info.width/2),top:y-h})
}
type(["Warden","Guard","Stoker","Pyre","Tracker"][i],x,678,"Title",39,i===2?gold:ivory)
type(["GUARDIAN","FRONTLINE","FURNACE CREW","FIRE MAGE","DART FROG"][i],x,720,"Label",15,gold,3)
}
const result=await sharp(can.toBuffer("image/png")).composite(layers).png().toBuffer()
fs.writeFileSync("outputs/Stoker-v3-Comparison.png",result)
await sharp(result).resize(1430).toFile("work/stoker2/lineup.png")
})()
