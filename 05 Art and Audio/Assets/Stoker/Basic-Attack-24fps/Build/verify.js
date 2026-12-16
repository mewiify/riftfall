const {execFileSync}=require('child_process'),fs=require('fs'),assert=require('assert'),{clips}=require('../Timing.json'),sharp=require('sharp')
const decode=(...args)=>execFileSync(process.env.FFMPEG||'./package/ffmpeg.exe',['-v','error',...args,'-f',args.includes('-vn')?'s16le':'rawvideo','pipe:1'],{maxBuffer:100000000})
async function test(){
for(let [name,clip] of Object.entries(clips)){
 const count=clip.frames.length,base='Pack/Stoker-'+name
 let wav=fs.readFileSync(base+'.wav')
 assert.equal(wav.length,44+count*8000)
 let peak=0,loc=0
 for(let i=44;i<wav.length;i+=4){
 let y=Math.abs(wav.readInt16LE(i))
 if(y>peak){peak=y;loc=(i-44)/4}}
 assert(Math.abs(loc-clip.impactIndex*2000)<1700)
 const png=fs.readFileSync(base+'.png')
 let n=0
 for(let i=8;i<png.length;i+=png.readUInt32BE(i)+12)if(png.toString('ascii',i+4,i+8)==='fcTL'){
 assert(png.readUInt16BE(i+28)===1&&png.readUInt16BE(i+30)===24);n++}
 assert.equal(n,count)
 for(let fmt of ['png','webm']){
 let data=decode(...(fmt==='png'?[]:['-c:v','libvpx-vp9']),'-i',base+'.'+fmt,'-an','-vsync','0','-vf','alphaextract','-pix_fmt','gray')
 let side=768,D=side*side
 assert.equal(data.length,count*D)
 for(let i=0;i<count;i++){
 let f=data.subarray(i*D,(i+1)*D)
 assert(f.includes(255)&&f.includes(0))
 for(let j=0;j<side;j++)assert(Math.max(f[j],f[D-j-1],f[j*side],f[(j+1)*side-1])<5)
 }
 if(fmt==='png')assert(data.subarray(0,D).equals(data.subarray(-D)))
 }
 let audio=decode('-i',base+'.webm','-vn','-c:a','pcm_s16le')
 assert(Math.abs(audio.length-count*8000)<4000)
 console.log(name,count,'frames, alpha and audio OK. Sound peak at sample',loc)
}
let raw=[]
for(let i=0;i<36;i++){
 let file='Pack/Frames/Stoker_'+('0'+i).slice(-2)+'.png'
 let im=sharp(file)
 let m=await im.metadata()
 assert(m.width===2048&&m.height===2048&&m.hasAlpha)
 raw.push(await im.resize(640).raw().toBuffer())
}
assert(raw[0].equals(raw[35]))
const delay=Array.from({length:36},(_,i)=>Math.round((i+1)*1000/24)-Math.round(i*1000/24))
await sharp(Buffer.concat(raw),{raw:{width:640,height:640*36,channels:4,pageHeight:640}}).webp({lossless:true,effort:2,loop:0,delay}).toFile('Pack/Stoker-Preview.webp')
}
test().catch(e=>{console.error(e);process.exit(1)})
