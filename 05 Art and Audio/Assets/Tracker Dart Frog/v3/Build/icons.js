const fs=require('fs'),sharp=require('sharp'),z=require('zlib')
async function main(){
let layers=[]
for(let [i,name] of ['Mark','Volley','Splash','Projectile'].entries()){
let input=await sharp('pack/Spells/'+name+'.png').resize(250,250,{fit:'contain',background:'#00000000'}).png().toBuffer()
layers.push({input,left:i%2*256+3,top:Math.floor(i/2)*256+3})
}
await sharp({create:{width:512,height:512,channels:4,background:'#00000000'}}).composite(layers).png().toFile('pack/Rig/Icons.png')
let data=await sharp('pack/Rig/Icons.png').raw().toBuffer()
let chunks=z.zstdCompressSync(data).toString('base64').match(/.{1,125000}/g)
chunks.forEach((s,i)=>fs.writeFileSync('TrackerArt/Icons'+(i+1)+'.luau','return "'+s+'"\n'))
let idx='TrackerArt/Index.luau'
fs.writeFileSync(idx,fs.readFileSync(idx,'utf8').replace(/Icons = \d+/,'Icons = '+chunks.length))
}
main()
