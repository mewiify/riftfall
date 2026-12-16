const fs=require('fs'),tau=2*Math.PI,rate=48000
const clips={
'1x':Array.from({length:36},(_,i)=>i),
'2x':[0,2,4,6,7,10,12,14,16,18,20,22,24,26,28,30,32,35],
'3x':[0,4,7,10,13,16,19,22,25,28,31,35]}
function sound(label,count,cue){
let frames=count*2000,wav=Buffer.alloc(44+frames*4),samples=new Float32Array(frames*2),peak=0,power=0
wav.write('RIFF');wav.writeUInt32LE(wav.length-8,4);wav.write('WAVEfmt ',8)
for(let [n,o] of [[16,16],[rate,24],[rate*4,28],[frames*4,40]])wav.writeUInt32LE(n,o)
for(let [n,o] of [[1,20],[2,22],[4,32],[16,34]])wav.writeUInt16LE(n,o)
wav.write('data',36)
let seed=13757
function noise(){seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed/2147483648-1}
let slow=0,fast=0,mid=0,sub=0
const strike=cue/24,swipe=strike*.57
const modes=[[178,.32,.13],[289,.28,.12],[416,.22,.36],[644,.17,.20],[897,.14,.17],[1198,.152,.22],[1839,.093,.108],[2293,.08,.115],[2922,.095,.084],[4245,.084,.045],[5578,.055,.025],[6567,.04,.039]]
for(let i=0;i<frames;i++){
const T=i/rate,t=T-strike,white=noise()
slow+=.017*(white-slow);fast+=.56*(white-fast);mid+=.112*(white-mid);sub+=.006*(white-sub)
let q=(t+swipe)/swipe,w=q>=0&&q<1?Math.sin(Math.PI*q**1.4)**1.4:0
let rush=(slow-sub)*2.5+(mid-slow)*.56+(fast-mid)*.064
let a=t<0?0:Math.exp(-t*21),step=Math.max(0,t)
let clack=t<0?0:(.47*white+.54*fast)*Math.exp(-t*87)+.65*mid*Math.exp(-t*31)
let thud=t<0?0:Math.sin(tau*(65*t+1.6*(1-Math.exp(-t*85))))*.84*a+.27*Math.sin(tau*103*t)*Math.exp(-t*14)
let returnT=T/(count/24),h=Math.exp(-((returnT-.706)**2)/.0021)
for(let ch=0;ch<2;ch++){
let z=0
if(t>=0)for(let [j,[hz,amp,decay]] of modes.entries()){
z+=amp*Math.sin(tau*(hz*t*(1+ch*.0011)+.02*j))*Math.exp(-t/decay)*(1+.14*Math.sin(tau*(5+j*.47)*t))
}
let gain=ch===0?.88:1.12
let y=thud+(clack+z)*gain+rush*(w*(ch===1?.5+.47*q:1-.4*q)+h*.23)
if(i>517)y+=.095*samples[(i-517)*2+ch]
if(i>1091)y+=.057*samples[(i-1091)*2+1-ch]
const value=Math.tanh(y)*Math.min(1,(frames-i)/3400)
samples[2*i+ch]=value;peak=Math.max(peak,Math.abs(value));power+=value*value
}
}
for(let i=0;i<samples.length;i++)wav.writeInt16LE(Math.round(samples[i]*29100/peak),44+i*2)
fs.writeFileSync('Pack/Stoker-'+label+'.wav',wav)
console.log(label,frames, 'cue',cue*2000, 'dB RMS',20*Math.log10(Math.sqrt(power/samples.length)*.888/peak))
}
const manifest={fps:24,unit:'Stoker',facing:'right',impactPixels:[1725,1664],move:'Basic Attack',frameSize:[2048,2048],anchorPixels:[763,1904],frameFiles:'Frames/Stoker_%02d.png',atlas:{file:'Stoker-Atlas.png',grid:[6,6],frameSize:[512,512],order:'row-major'},clips:{}}
for(let [name,list] of Object.entries(clips)){
const cue=list.indexOf(7)
sound(name,list.length,cue)
manifest.clips[name]={frames:list,durationSeconds:list.length/24,impactIndex:cue,impactSeconds:cue/24,sound:'Stoker-'+name+'.wav'}
}
fs.writeFileSync('Pack/Timing.json',JSON.stringify(manifest,null,2))
