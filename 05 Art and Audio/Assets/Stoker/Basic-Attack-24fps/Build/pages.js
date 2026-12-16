const fs=require('fs'),sharp=require('sharp')
;(async()=>{
let timing=require('../Timing.json')
timing.pages={files:[],grid:[4,3],frameSize:[256,256],framesPerPage:12,order:'row-major'}
for(let i=0;i<3;i++){
let name='Stoker-Page-'+(i+1)+'.png'
timing.pages.files.push(name)
let inputs=[]
for(let j=0;j<12;j++){
let n=i*12+j
let input=await sharp('Pack/Frames/Stoker_'+String(n).padStart(2,'0')+'.png').resize(256).png().toBuffer()
inputs.push({input,left:(j%4)*256,top:Math.floor(j/4)*256})
}
await sharp({create:{width:1024,height:768,channels:4,background:'#00000000'}}).composite(inputs).png().toFile('Pack/'+name)
}
fs.writeFileSync('Pack/Timing.json',JSON.stringify(timing,null,2))
})()
