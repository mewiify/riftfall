const fs=require('fs'),{PNG}=require('pngjs')
const join=(...args)=>Buffer.concat(args.flat()), s=x=>Buffer.from(x,'ascii'),u16=x=>{let b=Buffer.alloc(2);b.writeUInt16BE(x&65535);return b},u32=x=>{let b=Buffer.alloc(4);b.writeUInt32BE(x>>>0);return b}
function channels(data){let len=data.length/4;return [0,1,2,3].map(c=>{let b=Buffer.alloc(len);for(let i=0;i<len;i++)b[i]=data[i*4+c];return b})}
module.exports=function writePsd(path,layers,merged){
const {width:w,height:h,data}=PNG.sync.read(merged)
const header=join(s('8BPS'),u16(1),Buffer.alloc(6),u16(4),u32(h),u32(w),u16(8),u16(3),u32(0),u32(0))
let headers=[],planeData=[]
for(let {name,left,top,input} of layers){
let p=PNG.sync.read(input),size=p.width*p.height
let label=s(name),extra=join(u32(0),u32(0),Buffer.from([label.length]),label,Buffer.alloc((3-label.length%4+4)%4))
headers.push(join(u32(top),u32(left),u32(top+p.height),u32(left+p.width),u16(4),[0,1,2,-1].map(c=>join(u16(c),u32(size+2))),s('8BIMnorm'),Buffer.from([255,0,8,0]),u32(extra.length),extra))
planeData.push(...channels(p.data).map(ch=>join(u16(0),ch)))}
let info=join(u16(-layers.length),headers,planeData)
if(info.length%2)info=join(info,Buffer.alloc(1))
const mask=join(u32(info.length),info,u32(0))
const composite=channels(data)
for(let i=0;i<w*h;i++){let a=composite[3][i]/255;for(let c=0;c<3;c++)composite[c][i]=Math.round(composite[c][i]*a+255*(1-a))}
fs.writeFileSync(path,join(header,u32(mask.length),mask,u16(0),composite))
}

