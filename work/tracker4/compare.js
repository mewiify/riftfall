const sharp=require("sharp"),fs=require("fs"),{createCanvas,GlobalFonts}=require("@napi-rs/canvas")
for (let [n,f] of Object.entries({Title:"georgia",Label:"segoeuib"}))GlobalFonts.registerFromPath("C:/Windows/Fonts/"+f+".ttf",n)
;(async()=>{
const W=1632,H=1120,can=createCanvas(W,H),ctx=can.getContext("2d")
ctx.fillStyle="#261d2d";ctx.fillRect(0,0,W,H)
const cols=[246,636,1026,1416],layers=[],lime="#cce296",ivory="#fff0e0"
const type=(txt,x,y,face,size,color,space=0,align="center")=>{ctx.fillStyle=color;ctx.font=size+"px "+face;ctx.textAlign=align;ctx.letterSpacing=space+"px";ctx.fillText(txt,x,y)}
const rule=(x,y,w)=>{ctx.fillStyle="#665363";ctx.fillRect(x,y,w,1)}
type("RIFTFALL    /    TRACKER    /    DESIGN 04",W/2,59,"Label",21,lime,4)
rule(60,51,398);rule(W-458,51,398);rule(60,694,W-120)
for(let [k,[height,y]] of [[56,755],[80,868],[110,1018]].entries())type(height+" px",27,y+7,"Label",17,lime,1,"left")
for(let [i,n] of ['Reference-idle-v4','Tracker-v4','../../outputs/Guard-Rig','../../outputs/Stoker-v4.1-Rig'].entries()){
const x=cols[i],buf=i===0?await sharp(n+'.png').extract({left:29,top:10,width:392,height:541}).png().toBuffer():await sharp(n+".png").trim({threshold:22}).png().toBuffer()
for(let [h,y] of [[452,557],[56,783],[80,908],[110,1073]]){
const {data,info}=await sharp(buf).resize({height:h}).png().toBuffer({resolveWithObject:true})
console.log(n,h,info.width)
layers.push({input:data,left:x-Math.round(info.width/2),top:y-h})
}
type(["Reference","Tracker","Guard","Stoker"][i],x,620,"Title",38,i===1?lime:ivory)
type(["ORIGINAL","RARE    /    BACK ROW","COMMON    /    FRONTLINE","COMMON    /    BACK ROW"][i],x,658,"Label",14,lime,2)
}
const result=await sharp(can.toBuffer('image/png')).composite(layers).png().toBuffer()
fs.writeFileSync("Tracker-v4-Comparison.png",result)
await sharp(result).resize(1120).toFile("lineup.png")
await sharp('Tracker-v4.png').resize({height:680}).flatten({background:'#fffaf3'}).toFile('light.png')
})()
