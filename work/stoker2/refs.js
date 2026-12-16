const s=require("sharp"),a=process.argv[2]+"/",fs=require("fs")
;(async()=>{
let items=[]
for(let [i,n] of [a+"Concepts/Stoker-v1.png","outputs/Stoker-v2.png",a+"Rig/Assembled.png","outputs/Guard-v1.png","outputs/Pyre-v2.png","outputs/Warden-v2.png","outputs/Tracker-Dart-Frog-v3.png",a+"Stoker-Sheet.png"].entries())items.push({input:await s(n).resize(325,405,{fit:"contain",background:"#00000000"}).png().toBuffer(),left:(i%4)*325,top:Math.floor(i/4)*405})
await s({create:{width:1300,height:810,channels:4,background:'#eee5ec'}}).composite(items).toFile("work/stoker2/review.png")
})()
