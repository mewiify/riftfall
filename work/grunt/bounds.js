const m=require('./motion'),fs=require('fs')
;(async()=>{await m.load()
for(let [name,len] of Object.entries(m.clips)){
 let limits=[256,256,0,0],tight=[]
 for(let f=0;f<len;f++){
 let im=m.draw(name,f,256),d=im.getContext('2d').getImageData(0,0,256,256).data
 for(let i=0;i<65536;i++)if(d[i*4+3]>0){
 let x=i%256,y=i>>8;limits=[Math.min(limits[0],x),Math.min(limits[1],y),Math.max(limits[2],x),Math.max(limits[3],y)];if(!x||!y||x==255||y==255)tight.push(f)}
 }
 console.log(name,limits,[...new Set(tight)])
 fs.writeFileSync(name+'.png',m.draw(name,name==='Hit'?3:7,660).toBuffer('image/png'))
}})()
