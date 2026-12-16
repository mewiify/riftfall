const fs=require('fs')
let src=fs.readFileSync('beforeHood/verify.js','utf8')
src=src.replace('let max=0',`const rimSamples=[]
for(let x=286;x<=644;x+=2){
let last=0
for(let y=171;y<328;y++){
const n=(y*imgs.Hood.width+x)*4,d=imgs.Hood.data
if(d[n+1]>104&&d[n+2]<100&&d[n]>120)last=y
}
assert(last>175)
rimSamples.push([x,last-3])
}
assert(layers[12].name==='Hood-rim' && layers[13].name==='Side-locks')
let maxRimDrift=0,max=0`)
src=src.replace('let checks=',`const rim=ps[12],tips=ps[13]
for(let [x,y] of rimSamples){
let point=project(hood,x,y),over=project(rim,x-151,y-125)
assert(opacity(rim,point)>220,'rim gap '+i+' '+x)
maxRimDrift=Math.max(maxRimDrift,Math.hypot(point[0]-over[0],point[1]-over[1]))
}
for(let [x,y] of [[110,148],[528,176]]){
let a=project(hair,x,y),b=project(tips,x-54,y-78)
assert(Math.hypot(a[0]-b[0],a[1]-b[1])<.2,'temple drift')
}
let checks=`)
src=src.replace("assert(max<1);","assert(maxRimDrift<.2);console.log('Rim samples',1536*rimSamples.length,'drift',maxRimDrift);assert(max<1);")
fs.writeFileSync('verify.js',src)

