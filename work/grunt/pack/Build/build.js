const fs=require('fs'),{PNG}=require('pngjs'),sharp=require('sharp'),{createCanvas,loadImage,Path2D}=require('@napi-rs/canvas'),psd=require('./psd'),cc=require('./check')
const out='pack/Rig/',W=1440
const rig={width:W,height:W,origin:[632,1337],layers:[]},images=[],all={}
const canvas=()=>createCanvas(W,W)
const poly=(ctx,path)=>ctx.clip(new Path2D('M'+path+'Z'))
function crop(sheet,names){
let {im,ids,a}=cc(sheet+'.png',110)
a=a.slice(0,names.length).sort((a,b)=>Math.floor(a.u/600)-Math.floor(b.u/600)||a.l-b.l)
for(let [i,name] of names.entries()){
 let p=a[i],w=p.r-p.l+1,h=p.b-p.u+1,n=new PNG({width:w,height:h})
 PNG.bitblt(im,n,p.l,p.u,w,h,0,0)
 for(let k=0;k<w*h;k++){
 const s=4*k+3,idx=(p.u+Math.floor(k/w))*im.width+p.l+k%w
 if(sheet==='poses')n.data[s]=Math.max(0,Math.min(255,(n.data[s]-110)*1.85))
 if(n.data[s]<10||(ids[idx]&&ids[idx]!==p.i))n.data.fill(0,s-3,s+1)
 }
 all[name]=PNG.sync.write(n)
}}
const put=(key,parent,pivot,paint,face=false)=>{
 let c=canvas(),ctx=c.getContext('2d');ctx.imageSmoothingQuality='high';ctx.save();paint(ctx);ctx.restore()
 let d=ctx.getImageData(0,0,W,W).data,x=W,y=W,r=0,b=0
 for(let i=0;i<W*W;i++)if(d[i*4+3]>1){let u=i%W,v=i/W|0;x=Math.min(x,u);r=Math.max(r,u);y=Math.min(y,v);b=Math.max(b,v)}
 let w=r-x+1,h=b-y+1
 if(face){let h0=rig.layers.find(l=>l.name==='Head');x=h0.left;y=h0.top;w=h0.width;h=h0.height}
 const img=createCanvas(w,h),i=img.getContext('2d');i.drawImage(c,-x,-y)
 let file=(face?'Faces/':'Parts/')+key+'.png',input=img.toBuffer('image/png');fs.writeFileSync(out+file,input)
 if(face)return
 images.push({name:key,left:x,top:y,input})
 rig.layers.push({name:key,file,parent,z:images.length,pivot:[pivot[0]-x,pivot[1]-y],canvasPivot:pivot,left:x,top:y,width:w,height:h})
}
async function main(){
crop('under',['Cape','Torso','Pants','Arm'])
crop('faces',['Smile','Blink','Cast','Hit'])
crop('poses',['Attack','Lunge','Hurt'])
for(let n of Object.keys(all)){
 if(['Attack','Lunge','Hurt'].includes(n))await sharp(all[n]).resize(780,780,{fit:'contain',background:'#00000000'}).png().toFile('pack/Poses/'+(n==='Hurt'?'Hit':n)+'.png')
 all[n]=await loadImage(all[n])
}
const ref=await loadImage('Grunt-v1.png')
const cut=(c,p)=>{c.save();poly(c,p);c.drawImage(ref,0,0);c.restore()}
function patch(c,p,color){c.save();let s=new Path2D('M'+p+'Z');c.fillStyle=color;c.fill(s);c.strokeStyle='#201621';c.lineWidth=4;c.stroke(s);c.restore()}
put('CapeL','Body',[574,565],c=>{poly(c,'150 440H670L586 1200H150');c.drawImage(all.Cape,223,495,995,603)})
put('CapeR','Body',[726,540],c=>{poly(c,'641 440H1280V1180H528');c.drawImage(all.Cape,223,495,995,603)})
put('LegR','root',[696,824],c=>{poly(c,'580 703H925V1370H600L575 1012L608 897');c.drawImage(all.Pants,361,728,526,610)})
put('LegL','root',[535,820],c=>{poly(c,'260 703H600L609 896L575 1014L612 1356H260');c.drawImage(all.Pants,361,728,526,610)})
put('Far','Body',[533,611],c=>{c.save();c.translate(572,526);c.scale(-.71,.93);c.drawImage(all.Arm,0,0);c.restore()})
put('Body','root',[625,758],c=>{
 patch(c,'523 620L567 492L686 469L754 553L723 714L731 755L506 748Z','#392a32')
 cut(c,'509 718L520 660L501 684L514 621L555 535L674 520L744 558L732 647L704 685L723 703L712 719L754 794L790 835L750 849L679 817L653 775L613 777L562 764L517 770L485 777L492 742')
})
put('Sash','Body',[553,768],c=>cut(c,'504 772L560 761L617 765L610 799L589 793L579 807L571 926L514 891L526 812L500 823L463 950L441 906L449 868L481 799'))
put('Back','Head',[638,446],c=>cut(c,'323 0H962V456L774 452L749 444L648 442L613 458L439 458L332 402'))
put('Head','Body',[634,450],c=>cut(c,'426 287L571 200L795 270L810 377L796 445L745 443L663 445L661 463L602 476L534 463L475 442'))
put('Hair','Head',[633,354],c=>cut(c,'315 0H970V356L823 427L797 414L807 372L790 353L775 355L755 393L708 419L722 379L732 334L679 329L605 371L615 348L553 333L577 380L543 354L489 349L528 425L451 438L345 390'))
put('Scarf','Body',[641,524],c=>cut(c,'454 648L482 623L506 570L518 563L515 537L531 524L509 504L535 469L565 463L605 476L660 462L666 445L760 445L765 451L832 456L805 509L817 541L847 555L854 581L773 558L678 542L575 585L541 605L515 637'))
put('Upper','Body',[743,600],c=>{
 patch(c,'697 584Q750 516 786 610L810 710Q784 742 763 730L724 671L693 660Z','#49323a')
 cut(c,'681 552L721 553L732 561L767 578L788 611L808 644L797 669L820 718L779 752L733 689L703 686L690 625')
})
put('Cuff','Upper',[786,731],c=>{
 patch(c,'757 732Q785 697 812 726L862 824L820 852L775 801Z','#382731')
 cut(c,'750 755Q759 701 826 715L848 719L851 765L878 809L868 825L829 852L803 834L775 791')
})
put('Grip','Cuff',[851,863],c=>{
 patch(c,'801 900L831 843L883 836L890 859L840 899Z','#3d2725')
 cut(c,'304 1227L351 1163L780 892L750 845Q753 834 778 829L803 859L811 830Q849 784 888 831L927 797Q947 789 958 815Q961 842 939 844L905 864Q904 899 845 918L865 959L838 974L813 933L389 1192')

})
const head=rig.layers.find(p=>p.name==='Head');head.swaps={}
for(let n of ['Smile','Blink','Cast','Hit']){
 put(n,'Body',[634,450],c=>{poly(c,'461 327L565 259L771 327L779 385L726 432L672 446L614 477L509 458');c.drawImage(all[n],370,8,564,469)},true)
 head.swaps[n]='Faces/'+n+'.png'
}
for(let n of ['Idle','Smile','Blink','Cast','Hit']){
 let list=images.filter(p=>['Back','Head','Hair'].includes(p.name)).map(p=>({input:p.name==='Head'&&n!=='Idle'?out+head.swaps[n]:p.input,left:p.left,top:p.top}))
 let v=await sharp({create:{width:W,height:W,channels:4,background:'#00000000'}}).composite(list).png().toBuffer()
 await sharp(v).extract({left:350,top:0,width:600,height:600}).toFile('pack/Portraits/'+n+'.png')
}
let buf=await sharp({create:{width:W,height:W,channels:4,background:'#00000000'}}).composite(images.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
fs.writeFileSync(out+'Assembled.png',buf);fs.writeFileSync(out+'layout.json',JSON.stringify(rig,null,2));psd(out+'Grunt-v1.psd',images,buf)
await sharp(buf).resize(700).flatten({background:'#fff5df'}).toFile('rig.png')
}
main().catch(e=>{console.error(e);process.exit(1)})
