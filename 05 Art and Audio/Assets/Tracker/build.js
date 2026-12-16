const sharp=require("sharp"),fs=require("fs"),z=require('zlib')
process.chdir(__dirname)
const bg='#00000000', names=['Idle','Blink','Attack','Volley','Hit','Flask','Rain','Mark','Splash']
async function run(){
let layers=[]
for(let [i,n] of names.entries()){
let s=sharp('Art/'+(i===0?'Idle':i<5?'Poses':'Effects')+'.png')
if(i){
let [left,top,width,height]=[[0,0,560,600],[603,0,651,600],[0,601,620,653],[650,601,604,653],[0,0,627,620],[627,0,627,620],[0,620,627,634],[627,620,627,634]][i-1]
let b=await s.extract({left,top,width,height}).png().toBuffer()
s=sharp(b).trim({threshold:12})
await s.toFile('Art/'+n+'.png')
s=sharp('Art/'+n+'.png')
}
let input=await s.resize(336,336,{fit:'contain',background:bg}).png().toBuffer()
layers.push({input,left:i%3*340+2,top:Math.floor(i/3)*340+2})
}
await sharp({create:{width:1024,height:1024,channels:4,background:bg}}).composite(layers).png().toFile('Art/Atlas.png')
await sharp('Art/Idle.png').extract({left:283,top:0,width:720,height:720}).toFile('Art/Portrait.png')
let pixels=await sharp('Art/Atlas.png').raw().toBuffer()
let chunks=z.zstdCompressSync(pixels).toString('base64').match(/.{1,125000}/g)
chunks.forEach((p,i)=>fs.writeFileSync('TrackerArt/Parts'+(i+1)+'.luau','return "'+p+'"\n'))
fs.writeFileSync('TrackerArt/Index.luau','return { Parts = '+chunks.length+' }\n')
console.log(chunks.length)
}
run()
