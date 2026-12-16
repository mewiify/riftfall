const sharp=require("sharp"); (async()=>{
const refs=['../01-pyre-current-design.png',...Array.from({length:6},(_,i)=>'../style-reference-'+(i+1)+'.png'),...['Pyre.png','Pyre-v2.png','Pyre-v2-Motion.webp','Guard-v1.png','Guard-Sheet.png','Guard-Rig.png','Guard-Motion.webp','Guard-Battle.jpg'].map(n=>'../../outputs/'+n)]
const layers=await Promise.all(refs.map(async(n,i)=>({input:await sharp(n).resize(206,200,{fit:'contain',background:'#302436'}).png().toBuffer(),left:i%5*206,top:Math.floor(i/5)*200})))
await sharp({create:{width:1030,height:600,channels:4,background:'#302436'}}).composite(layers).png().toFile('review.png')
await sharp('Reference-v1.png').extract({left:30,top:0,width:557,height:565}).png().toFile('Reference-idle-v1.png')
})()
