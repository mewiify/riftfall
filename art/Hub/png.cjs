const fs=require('fs'),z=require('zlib')
function read(p){
 let b=fs.readFileSync(p),w=b.readUInt32BE(16),h=b.readUInt32BE(20),raw=[]
 if(b[25]!=6||b[24]!=8||b[28])throw Error('Format')
 for(let i=8;i<b.length;){let l=b.readUInt32BE(i);if(b.toString('ascii',i+4,i+8)=='IDAT')raw.push(b.subarray(i+8,i+8+l));i+=l+12}
 let a=z.inflateSync(Buffer.concat(raw)),data=Buffer.alloc(w*h*4)
 for(let y=0,k=0,i=0;y<h;y++){let f=a[k++];for(let x=0;x<w*4;x++,i++){
 let l=x<4?0:data[i-4],u=y?data[i-w*4]:0,d=x>=4&&y?data[i-w*4-4]:0
 let pl=Math.abs(u-d),pu=Math.abs(l-d),pd=Math.abs(l+u-2*d)
 data[i]=a[k++]+(f===0?0:f===1?l:f===2?u:f===3?((l+u)>>1):pl<=pu&&pl<=pd?l:pu<=pd?u:d)
 }}
 return {w,h,data}
}
function write(p,w,h,data){
 const n=x=>{let b=Buffer.alloc(4);b.writeUInt32BE(x);return b}
 function chunk(id,b){let m=Buffer.concat([Buffer.from(id),b]);return Buffer.concat([n(b.length),m,n(z.crc32(m))])}
 let b=Buffer.alloc((4*w+1)*h)
 for(let y=0;y<h;y++)data.copy(b,y*(w*4+1)+1,y*w*4,(y+1)*w*4)
 fs.writeFileSync(p,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([n(w),n(h),Buffer.from([8,6,0,0,0])])),chunk('IDAT',z.deflateSync(b,{level:9})),chunk('IEND',Buffer.alloc(0))]))
}
module.exports={read,write}
