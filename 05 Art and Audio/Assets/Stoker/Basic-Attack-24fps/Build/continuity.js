const sharp=require('sharp'),assert=require('assert')
const {kinematics,transform,ox,oy}=require('./attack')
const {clips,impactPixels}=require('../Timing.json')
;(async()=>{
let minAlpha=255,checks=0
for(let i=0;i<36;i++){
 const {palm,g,rot}=kinematics(i)
 const map=transform(g,rot,palm[0]-g[0],palm[1]-g[1])
 const f=await sharp('Pack/Frames/Stoker_'+('0'+i).slice(-2)+'.png').extractChannel('alpha').raw().toBuffer()
 for(let j=0;j<=580;j++)for(let offset=-9;offset<=9;offset+=3){
 let [x,y]=map([400+j,479-.166*j+offset])
 let a=f[Math.round(y+oy)*2048+Math.round(x+ox)]
 if(a<128)throw Error('Gap in frame '+i+' at '+j+' pixels from palm')
 checks++;minAlpha=Math.min(a,minAlpha)
 }
}
for(let clip of Object.values(clips)){
 assert.equal(clip.frames[clip.impactIndex],7)
 const {tip,palm,step}=kinematics(7)
 assert(step>0&&tip[0]>palm[0]&&palm[0]>703&&impactPixels[0]>tip[0]+ox)
}
console.log({frames:36,checks,minAlpha,direction:'right'})
})().catch(e=>{console.error(e);process.exit(1)})
