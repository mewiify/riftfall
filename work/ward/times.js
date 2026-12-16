const fs=require('fs')
let b=fs.readFileSync('board.js','utf8')
b=b.replace(/const stacks=.*/, `// WebP combines held frames. Restore the exact frame count from the delay table.
const manifest=require('./pack/Animation/clips.json')
const stacks=await Promise.all(clips.map(async n=>{
 const im=sharp('pack/Animation/'+n+'.webp',{animated:true})
 const {delay}=await im.metadata(),raw=await im.ensureAlpha().raw().toBuffer()
 const bytes=576*576*4,expanded=[]
 for(let [i,ms] of delay.entries()){
  const count=Math.round(ms/manifest.clips[n].frameMs)
  for(let j=0;j<count;j++)expanded.push(raw.subarray(i*bytes,(i+1)*bytes))
 }
 if(expanded.length!==16)throw Error('Unexpected timing '+n)
 return Buffer.concat(expanded)
}))`)
fs.writeFileSync('board.js',b)
let v=fs.readFileSync('verify.js','utf8').replace('assert.equal(m.pages,48)','assert.equal(m.delay.reduce((a,b)=>a+b),2400)')
fs.writeFileSync('verify.js',v)
