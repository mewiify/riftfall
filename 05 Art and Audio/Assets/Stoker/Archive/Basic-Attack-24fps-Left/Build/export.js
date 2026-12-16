const fs=require('fs'),sharp=require('sharp'),z=require('zlib'),cp=require('child_process'),{clips}=require('../Timing.json')
const ff=process.env.FFMPEG||'./package/ffmpeg.exe'
const u=n=>{let b=Buffer.alloc(4);b.writeUInt32BE(n);return b}
function chunk(kind,...payload){let b=Buffer.concat([Buffer.from(kind),...payload]);return Buffer.concat([u(b.length-4),b,u(z.crc32(b))])}
async function run(){
let previews=[],tiles=[]
for(let i=0;i<36;i++){
 let p='Pack/Frames/Stoker_'+String(i).padStart(2,'0')+'.png'
 const png=await sharp(p).resize(768).png().toBuffer()
 previews.push(png)
 tiles.push({input:await sharp(p).resize(512).png().toBuffer(),left:i%6*512,top:Math.floor(i/6)*512})
}
await sharp({create:{width:3072,height:3072,channels:4,background:'#00000000'}}).composite(tiles).png().toFile('Pack/Stoker-Atlas.png')
for(let [key,{frames}] of Object.entries(clips)){
 let seq=0,arr=[previews[0].subarray(0,33),chunk('acTL',u(frames.length),u(0))]
 for(let i of frames){
 const b=previews[i]
 arr.push(chunk('fcTL',u(seq++),u(768),u(768),u(0),u(0),Buffer.from([0,1,0,24,0,0])))
 for(let j=33;j<b.length;){let len=b.readUInt32BE(j);if(b.toString('ascii',j+4,j+8)==='IDAT'){
 let data=b.subarray(j+8,j+8+len);arr.push(i===0?chunk('IDAT',data):chunk('fdAT',u(seq++),data))}
 j+=len+12}
 }
 arr.push(chunk('IEND'));fs.writeFileSync('Pack/Stoker-'+key+'.png',Buffer.concat(arr))
 const input=['-v','error','-y','-f','image2pipe','-framerate','24','-vcodec','png','-i','pipe:0','-i','Pack/Stoker-'+key+'.wav']
 const data=Buffer.concat(frames.map(i=>previews[i]))
 cp.execFileSync(ff,[...input,'-c:v','libvpx-vp9','-pix_fmt','yuva420p','-threads','5','-speed','3','-row-mt','1','-crf','14','-b:v','0','-auto-alt-ref','0','-c:a','libopus','-b:a','160k','Pack/Stoker-'+key+'.webm'],{input:data})
 console.log('wrote',key)
}
}
run().catch(e=>{console.error(e);process.exit(1)})
