const fs=require('fs'),z=require('zlib'),sharp=require('sharp'),assert=require('assert')
const dest='studio/src/client/PyreArt/'
async function bake(name,paths,size){
let w=size*2,layers=[]
for(let [i,path] of paths.entries()){
let input=await sharp('pack/'+path+'.png').resize(size,size,{fit:'contain',background:'#00000000'}).png().toBuffer()
layers.push({input,left:i%2*size,top:Math.floor(i/2)*size})}
let pixels=paths.length===1?await sharp("pack/"+paths[0]+".png").ensureAlpha().raw().toBuffer():await sharp({create:{width:w,height:w,channels:4,background:'#00000000'}}).composite(layers).raw().toBuffer()
let packed=z.zstdCompressSync(pixels,{params:{[z.constants.ZSTD_c_compressionLevel]:13}}).toString('base64')
let chunks=packed.match(/.{1,125000}/g)
chunks.forEach((s,i)=>fs.writeFileSync(dest+name+(i+1)+'.luau','return "'+s+'"\n'))
let restored=chunks.map((s,i)=>JSON.parse(fs.readFileSync(dest+name+(i+1)+'.luau','utf8').slice(7))).join('')
assert(z.zstdDecompressSync(Buffer.from(restored,'base64')).equals(pixels))
console.log(name,chunks.length,packed.length)
return chunks.length}
;(async()=>{
const idx={}
for (let k of ['Idle','Attack','Ability','Hit']) idx[k]=await bake(k,['Animation/'+k],1024)
idx.Icons=await bake('Icons',['Portraits/Smile','Spells/Palm-flame','Spells/Detonation','Spells/Projectile'],256)
fs.writeFileSync(dest+'Index.luau','return { '+Object.entries(idx).map(([k,n])=>k+' = '+n).join(', ')+' }\n')
})()
