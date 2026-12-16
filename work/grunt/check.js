const fs=require('fs'), {PNG}=require('pngjs')
function clusters(file,t=100){
let im=PNG.sync.read(fs.readFileSync(file)),{width:w,height:h,data:d}=im, ids=new Int32Array(w*h),queue=new Int32Array(w*h),a=[],i=0;
for(let j=0;j<w*h;j++)if(!ids[j]&&d[j*4+3]>=t){
let l=w,r=0,b=0,u=h,k=1;queue[0]=j;ids[j]=++i;
for(let q=0;q<k;q++){let xy=queue[q],x=xy%w,y=xy/w|0;l=Math.min(x,l);r=Math.max(x,r);u=Math.min(y,u);b=Math.max(y,b)
for(let p of [xy-1,xy+1,xy+w,xy-w])if(!ids[p]&&d[4*p+3]>=t){queue[k++]=p;ids[p]=i}
} a.push({i,k,l,u,r,b})}
a.sort((a,b)=>b.k-a.k);return {im,ids,a}
}
module.exports=clusters
if(require.main===module)for(let n of process.argv.slice(2)){
let file='src/'+n+'.png',{im,a}=clusters(file);console.log(n,im.width,im.height,a.length,a.filter(c=>c.k>40).slice(0,18))}
