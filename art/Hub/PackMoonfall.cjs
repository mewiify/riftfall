// Node 24. Builds one transparent HubView sheet using the ivory and gold Moonfall artwork and a mirrored rule.
const fs=require('node:fs'),z=require('node:zlib'),{read,write}=require('./png.cjs')
const source=read('Riftfall-Moonfall-Ivory-Gold.png'), W=816,H=408, data=Buffer.alloc(W*H*4)
// Sample the wordmark in premultiplied alpha. Remove the transparent margin only.
const k=2040/W
for(let y=0;y<200;y++)for(let x=0;x<W;x++){
 const l=75+x*k,t=116+y*k, i=(y*W+x)*4
 let a=0,r=0,g=0,b=0
 for(let v=Math.floor(t);v<t+k;v++) for(let u=Math.floor(l);u<l+k;u++){
  let j=(source.w*v+u)*4,wt=(Math.min(l+k,u+1)-Math.max(l,u))*(Math.min(t+k,v+1)-Math.max(t,v))*source.data[j+3]
  a+=wt;r+=source.data[j]*wt;g+=source.data[j+1]*wt;b+=source.data[j+2]*wt
 }
 if(a>2*k*k){data[i]=Math.round(r/a);data[i+1]=Math.round(g/a);data[i+2]=Math.round(b/a);data[i+3]=Math.round(a/k/k)}
}
// A narrow ornament is rendered once, then turned 180 degrees for the opposite end.
// Coordinates are in half-resolution menu units, sampled 4x4 per texture pixel.
const clamp=n=>Math.max(0,Math.min(1,n))
const stars=[[114,50,13,19],[32,50,4,6],[208,50,4,6],[154,27,3.3,5],[64,70,2.5,4],[14,24,1.6,2.3],[183,78,1.5,2.5],[215,31,1.4,2],[82,16,1.9,3],[136,85,1.5,2.1]]
function linework(x,y){
 let a=0
 const u=x-114,v=y-50,r=Math.hypot(u,v),ax=Math.abs(u),ay=Math.abs(v)
 const d=Math.hypot(x+58,y-50)
 if(Math.abs(d-127)<.55||Math.abs(d-132)<.4)a=.28
 if(Math.abs(d-263)<.55)a=.16
 if(Math.abs(r-26)<.61)a=.64
 if(Math.abs(r-31)<.48&&ay<27)a=.5
 if(r>28&&r<32&&Math.cos(12*Math.atan2(v,u))>.985)a=.74
 // A slim curved crescent cradles the main star.
 if(Math.hypot(u+1,v)<20 && Math.hypot(u-6,v+2)>21.8)a=1
 const orbit=Math.hypot((u*.977-v*.213)/69,(v*.977+u*.213)/10.5)
 if(Math.abs(orbit-1)<.048&&ax>9)a=Math.max(a,.86*clamp((75-ax)/16))
 if(ay<.85&&ax>34&&x>9&&x<241)a=Math.max(a,.93*clamp(Math.min(x-9,241-x)/26))
 if(Math.abs(ay-3.7)<.45&&ax>48&&ax<81)a=Math.max(a,.44)
 for(const [cx,cy,rx,ry] of stars){
  let dx=Math.abs(x-cx)/rx,dy=Math.abs(y-cy)/ry
  if(dx+dy+1.1*Math.sqrt(dx*dy)<=1)a=1
 }
 for(const [cx,cy,b] of [[114,24,3.5],[114,76,3.5],[72,50,3],[156,50,3],[181,36,2.5],[47,64,2.5],[230,50,2.6],[17,50,2]])if(Math.abs(x-cx)+Math.abs(y-cy)<=b)a=1
 return a
}
for(let y=0;y<200;y++)for(let x=0;x<500;x++){
 let a=0
 for(let u=0;u<4;u++)for(let v=0;v<4;v++)a+=linework((x+(u+.5)/4)/2,(y+(v+.5)/4)/2)
 if(a){let i=((y+204)*W+x)*4,f=Math.min(1,Math.hypot(x-228,y-100)/52);data[i]=Math.round(255-15*f);data[i+1]=Math.round(238-37*f);data[i+2]=Math.round(195-59*f);data[i+3]=Math.round(a*255/16)}
}

write('MoonfallAtlas.png',W,H,data)
const packed=z.zstdCompressSync(data,{params:{[z.constants.ZSTD_c_compressionLevel]:17,[z.constants.ZSTD_c_contentSizeFlag]:1}})
if(!z.zstdDecompressSync(packed).equals(data))throw Error('Invalid compression')
const parts=packed.toString('base64').match(/.{1,65000}/g)
console.log({parts:parts.length,bytes:packed.length})
parts.forEach((p,i)=>fs.writeFileSync('../../src/client/HubView/Moonfall'+(i+1)+'.luau','return "'+p+'"\n'))

