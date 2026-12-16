const fs=require('fs'),sharp=require('sharp'),z=require('zlib')
async function main(){
let layers=[]
for(let [i,name] of ['Impact','LineUp','LongShot','Feather'].entries()){
let input=await sharp('pack/Spells/'+name+'.png').resize(122,122,{fit:'contain',background:'#00000000'}).png().toBuffer()
layers.push({input,left:i%2*128+3,top:Math.floor(i/2)*128+3})
}
await sharp({create:{width:256,height:256,channels:4,background:'#00000000'}}).composite(layers).png().toFile('pack/Rig/Icons.png')
let data=await sharp('pack/Rig/Icons.png').raw().toBuffer()
let chunks=z.zstdCompressSync(data).toString('base64').match(/.{1,112200}/g)
chunks.forEach((s,i)=>fs.writeFileSync('SniperArt/Icons'+(i+1)+'.luau','return "'+s+'"\n'))
let idx='SniperArt/Index.luau'
fs.writeFileSync(idx,fs.readFileSync(idx,'utf8').replace(/Icons = \d+/,'Icons = '+chunks.length))
}
main()


