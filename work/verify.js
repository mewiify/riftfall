const fs=require('fs'),{PNG}=require('pngjs'),assert=require('node:assert/strict'),sharp=require('sharp')
const base='pack/Rig/',rig=require('./pack/Rig/layout.json'),b=fs.readFileSync(base+'Pyre.psd')
let k=42
assert.equal(b.readInt16BE(k),-10);k+=2
for(let p of rig.layers){
const [y,x,bottom,right]=[0,4,8,12].map(i=>b.readInt32BE(k+i))
assert.deepEqual([x,y,right-x,bottom-y],[p.left,p.top,p.width,p.height])
k+=16;assert.equal(b.readUInt16BE(k),4);k+=38
const extra=b.readUInt32BE(k);k+=4+extra
}
for(let p of rig.layers){
 const {data:d}=PNG.sync.read(fs.readFileSync(base+p.file))
 for(let ch=0;ch<4;ch++){
 assert.equal(b.readUInt16BE(k),0);k+=2
 for(let i=ch;i<d.length;i+=4)if(d[i]!==b[k++])throw Error(p.name+' mismatch')
 }}
console.log('10 PSD layers match all PNG channels and coordinates')
async function verify(){
 for(let f of fs.readdirSync('pack',{recursive:true})){
 if(f.endsWith('png')){
 let im=PNG.sync.read(fs.readFileSync('pack/'+f));if(!f.startsWith('Pyre-'))assert(im.alpha)
 }
 if(f.endsWith('.webp')&&f.startsWith('Animation')){
 const t=await sharp('pack/'+f,{animated:true}).metadata()
 assert.equal(t.pages,16);assert(t.hasAlpha);console.log(f,t.pages,t.delay.reduce((s,d)=>s+d,0))
 }
 }}
verify()

