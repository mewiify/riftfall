const {createCanvas,loadImage,Path2D}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs'),path=require('path')
const rad=Math.PI/180,ox=60,oy=714,N=2048,art={},parts={}
const transform=(p,a,x=0,y=0)=>{let c=Math.cos(a*rad),s=Math.sin(a*rad);return q=>[p[0]+x+(q[0]-p[0])*c-(q[1]-p[1])*s,p[1]+y+(q[0]-p[0])*s+(q[1]-p[1])*c]}
function fill(c,d,f,b=null,w=4){const p=new Path2D(d);if(f){c.fillStyle=f;c.fill(p)}if(b){c.lineJoin='round';c.lineWidth=w;c.strokeStyle=b;c.stroke(p)}}
function part(n,path,under=null){
 let v=createCanvas(1254,1254),c=v.getContext('2d')
 if(under)under(c)
 if(path){c.save();c.clip(new Path2D('M'+path+'Z'));c.drawImage(art.Stoker,0,0);c.restore()}
 // Remove stray pixels where different outlines nearly touch.
 let b=c.getImageData(0,0,1254,1254),m=b.data,mark=new Uint8Array(m.length/4),q=new Int32Array(mark.length)
 for(let i=0;i<mark.length;i++)if(!mark[i]&&m[i*4+3]>0){
 let k=1;mark[i]=1;q[0]=i
 for(let j=0;j<k;j++){let h=q[j];for(let p of [h+1,h-1,h-1254,h+1254])if(!mark[p]&&m[p*4+3]>0){mark[p]=1;q[k++]=p}}
 if(k<1650)for(let j=0;j<k;j++)m[q[j]*4+3]=0
 }
 c.putImageData(b,0,0);parts[n]=v
}
const ink='#160f1a'
async function setup(){
for(let n of ['Stoker','Furnace','Hammer'])art[n]=await loadImage(__dirname+'/'+(n==='Stoker'?'Stoker':'Parts/'+n)+'.png')
const clean=createCanvas(1254,1254),ctx=clean.getContext("2d")
ctx.drawImage(art.Stoker,0,0)
const pixels=ctx.getImageData(0,0,1254,1254)
for(let i=3;i<pixels.data.length;i+=4)if(pixels.data[i]<9)pixels.data[i]=0
ctx.putImageData(pixels,0,0);art.Stoker=clean
part('forge','120 700H428L447 808L502 830L501 868L492 884L505 925L482 949L482 968L464 974L461 1026L432 1064L440 1090L420 1127L410 1158L408 1201H120',c=>{
c.save();c.beginPath();c.rect(380,877,270,324);c.clip();c.drawImage(art.Furnace,181,733,388,445);c.restore()})
part('left','515 888L584 886L627 765L632 951L623 986L607 996L619 1010L588 1046L590 1091L568 1115L578 1152L563 1196H390L415 1127L438 1090L429 1064L458 1025L462 972L481 967L479 949L505 923L509 898',c=>{
fill(c,'M516 893Q535 771 592 774L655 808L633 965L581 1040L480 994Z','#32212d',ink)})
part('right','749 1023L808 1012L855 991L892 990L902 1020L1015 1101L1020 1206H757L751 1067L772 1060',c=>{
fill(c,'M700 818L804 774Q875 894 894 1040L775 1061L719 963Z','#352332',ink)
fill(c,'M722 871L774 959L871 985L805 836Z','#472f3c')})
part('tail','635 1016L686 1015L710 1009L732 1026L758 1029L775 1040L749 1082H593L587 1050L620 1007L609 995',c=>fill(c,'M557 750L808 692L856 983L664 1032L571 1005Z','#381320',ink))
part('apron','626 734Q735 727 819 735L858 842L942 1021L897 1012L894 989Q850 982 834 1002Q786 1042 727 1023L729 1012L707 1006L639 1028L630 958',c=>fill(c,'M635 703L805 697L815 736L890 978L642 999Z','#392432',ink))
part('far','745 500L817 515L948 624L1000 844L924 876L878 847L862 819L853 780L857 769L844 747L833 730L820 692L809 668L795 651L779 583L764 534',c=>fill(c,'M739 520Q790 505 821 564L836 625Q788 639 749 604Z','#b9897a',ink))
part('chest','554 574L558 527L591 478L596 468L659 466L695 483L717 481L744 486L747 500L774 530L791 573L795 646L815 676L807 696L822 700L828 744L770 742L664 749L624 744L585 882L510 881L502 871L528 824L453 801L456 663L546 625L559 604',c=>{
fill(c,'M548 520Q583 463 663 469L741 504Q800 563 786 644L804 703L571 713L582 657Q536 626 548 520Z','#3d2a37',ink)
fill(c,'M586 439L721 449L705 525L608 502Z','#ac716b',ink)
fill(c,'M541 611L577 584L581 535L598 506L554 494Z','#cea999',ink)})
part('head','334 0H995L982 165L929 224L914 228Q932 248 928 276Q929 324 966 310Q953 339 911 342Q926 385 907 403L899 402L888 396L881 392L873 432L853 445L840 446L820 461L809 449Q804 481 746 484L692 482L659 475L658 466L596 468L595 476L547 480L564 464L527 469L537 453L526 435L498 443L486 438L464 435L452 405L443 398L404 390L354 349',c=>fill(c,'M498 425L551 417L636 460L581 474L521 463Z','#281b28',ink))
part('arm','338 527L385 515L446 517L477 520L516 503L544 478L574 487Q630 517 606 589L593 611L577 628L563 604L523 674L439 684L327 599',c=>{
fill(c,'M347 525Q351 487 391 473L441 498L456 559L437 588L377 601Z','#422831',ink)})
part('upper','440 551L477 520L516 503L544 478L574 487Q630 517 606 589L593 611L577 628L563 604L523 674L459 657L425 611',c=>{
fill(c,'M458 547Q505 507 548 495Q596 475 609 536L607 585L480 652Q429 649 425 598Z','#c59687',ink)})
part('fore','338 527L385 515L446 517L466 551Q526 625 454 649L437 664L372 629L327 599',c=>{
fill(c,'M380 581Q402 659 461 644Q522 613 463 553L411 523Z','#e7a695',ink)
fill(c,'M347 525Q351 487 391 473L441 498L456 559L437 588L377 601Z','#422831',ink)})
part('palm',null,c=>fill(c,'M331 477Q341 427 418 428Q467 442 467 491Q463 536 393 544Q335 551 331 477Z','#35232d',ink))
part('fingers','318 470L347 388L440 389L462 430L462 452L472 464L476 483L469 504L426 529Q385 523 415 494L425 485L416 477L385 489L365 482L352 464',c=>{})
// The existing full-length Stoker prop is one continuous drawing in hand coordinates.
part('tool',null,c=>{
c.save()
c.setTransform(1.029,-.015,0,.812,90,210)
c.drawImage(art.Hammer,0,0)
c.restore()
})
}


// Frame, hips dx/dy, spine, head, working arm, hammer, far arm, leading leg step, lift, apron
const keys=[
// Frame, hips dx/dy, spine, head, upper arm, hammer, far arm, lead step, lift, apron, forearm
[0,0,0,0,0,0,0,0,0,0,0,0],
[1,-10,9,-3,-2,6,-14,-10,0,0,1,5],
[3,-48,45,-11,-7,29,-90,-26,20,-12,6,-10],
[4,-55,38,-11,-9,29,-94,-30,51,-34,7,0],
[5,-27,0,-6,-8,26,-99,-24,100,-56,3,11],
[6,46,-36,7,4,8,-83,6,150,-34,-4,27],
[7,124,69,22,13,-123,22,39,189,0,-14,118],
[8,124,69,22,13,-123,22,39,189,0,-14,118],
[9,136,82,25,16,-115,31,45,189,0,-13,126],
[11,139,92,26,18,-106,36,48,189,0,-9,134],
[13,129,85,23,15,-109,35,41,189,0,-4,128],
[16,114,70,20,12,-114,25,33,189,0,2,116],
[19,95,62,14,7,-107,16,24,189,0,5,109],
[21,73,54,8,4,-89,8,11,189,0,3,98],
[23,51,43,5,1,-68,9,-6,148,-28,-3,68],
[25,14,16,-2,-3,-45,3,-15,78,-52,-6,39],
[27,-12,-5,-4,-5,-16,-13,-16,18,-26,1,12],
[29,-8,14,-2,-2,3,2,-5,0,0,1,-3],
[31,2,7,1,1,-2,3,1,0,0,-2,0],
[33,1,2,.25,.4,-.3,-1,1,0,0,-1,0],
[35,0,0,0,0,0,0,0,0,0,0,0]]
function pose(f){
let i=0;while(keys[i+1][0]<f)i++
let u=keys[i],v=keys[i+1],p=keys[i-1]||u,q=keys[i+2]||v,d=v[0]-u[0],t=(f-u[0])/d
return u.map((a,j)=>{
 let b=v[j],l=(a-p[j])*(b-a)>0?(b-p[j])*d/(v[0]-p[0]):0,r=(q[j]-b)*(b-a)>0?(q[j]-a)*d/(q[0]-u[0]):0
 return a+(b-a)*t*t*(3-2*t)+t*(1-t)*(l*(1-t)-r*t)
})
}
function kinematics(f){
const [_,dx,dy,lean,head,arm,rot,far,step,up,cloth,wrist]=pose(f)
const waist=[703,717],tr=transform(waist,lean,dx,dy),shoulder=[566,549],s=tr(shoulder),g=[400,479],el=[450,594],e=transform(shoulder,arm,s[0]-shoulder[0],s[1]-shoulder[1])(el),palm=transform(el,wrist,e[0]-el[0],e[1]-el[1])(g)
const tip=transform(g,rot,palm[0]-g[0],palm[1]-g[1])([985,383])
return {dx,dy,lean,head,arm,rot,far,step,up,cloth,waist,tr,shoulder,s,g,palm,tip,el,e,wrist}
}
function draw(f,fx=true){
let v=createCanvas(N,N),c=v.getContext('2d');c.imageSmoothingQuality='high';c.translate(ox,oy)
let {dx,dy,lean,head,arm,rot,far,step,up,cloth,waist,tr,shoulder,s,g,palm,tip,el,e,wrist}=kinematics(f)
function put(name,o=[0,0],a=0,d=o){
 c.save();c.translate(...d);c.rotate(a*rad);c.translate(-o[0],-o[1]);c.drawImage(parts[name],0,0);c.restore()
}
if(f===0||f===35){c.drawImage(art.Stoker,0,0);return v}
if(fx)trail(c,f)
put('forge')
put('tail',waist,cloth*.7,[703+dx,717+dy*.64])
put('right',[886,1158],(dx-step)*.09,[886+step,1158+up])
put('left',[488,1169],Math.max(0,dx*.079),[488,1169-Math.max(0,dx*.098)])
put('apron',waist,cloth+lean*.35,tr(waist))
put('far',[766,550],far,tr([766,550]))
put('chest',waist,lean,tr(waist))
let face=[678,468],h=tr(face)
const inFront=f>=3&&f<=24
if(inFront)put('head',face,head,h)
put('upper',shoulder,arm,s)
put('fore',el,wrist,e)
put('palm',g,wrist,palm)
put('tool',g,rot,palm)
put('fingers',g,rot,palm)
if(!inFront)put('head',face,head,h)
if(fx)sparks(c,f)
return v
}


// Tapered sweeps follow the path of the hammer. Secondary glints trail the outer rim.
function blade(c,from,to,R,width,color,k=0){
 const x=439,y=616,pts=[],back=[]
 for(let i=0;i<=96;i++){
 let t=i/96,a=(from+(to-from)*t)*rad,r=R-35*t+34*Math.sin(Math.PI*t)
 let w=width*Math.sin(t**1.6*Math.PI)**.78
 if(k&&((i>52&&i<57)||(i>71&&i<75)||(i>34&&i<39)))w*=.52+.48*Math.cos(i*1.1)
 let pt=d=>[x+Math.cos(a)*(r+d),y+Math.sin(a)*(r+d)]
 pts.push(pt(w*.56));back.push(pt(-w*.44))
 }
 c.beginPath();for(let p of pts.concat(back.reverse()))c.lineTo(...p)
 c.closePath();c.fillStyle=color;c.fill()
}
function trail(c,f){
 if(f<6||f>13)return
 c.save();c.translate(1178,-10);c.scale(-1,1)
 let [start,end,s]=[[9,-37,.07],[-49,-73,.46],[-48,-192,1],[-55,-202,.92],[-83,-204,.73],[-116,-208,.5],[-133,-212,.34],[-156,-215,.18],[-175,-215,.065]][f-5]
 c.save();c.globalAlpha=Math.min(1,s*3)
 blade(c,start+5,end,855,201*s,'#fc7d318c',1)
 blade(c,start,end,860,159*s,'#ffbb4f',1)
 blade(c,start-3,end+4,863,121*s,'#fff7b8',1)
 blade(c,start-4,end+6,882,78*s,'#fffefa')
 blade(c,start-10,end-3,975,14*s,'#fff6b3')
 blade(c,start+7,end+12,748,19*s,'#ffb748')
 blade(c,start-12,end+4,725,7*s,'#fff9df')
 if(f>=7){
  blade(c,start-13,end+11,949,12*s,'#fffef8')
  blade(c,start+10,end+31,820,18*s,'#fff7e3')
 }
 c.restore();c.restore()
}
function flash(c,x,y,r,angle,color,aspect=.27){
 c.save();c.translate(x,y);c.rotate(angle);c.scale(r,r*aspect)
 fill(c,'M-1 0Q-.12 -.1 0 -1Q.1 -.12 1 0Q.12 .1 0 1Q-.1 .14 -1 0Z',color)
 c.restore()
}
function sparks(c,f){
 if(f<7||f>20)return
 c.save();c.translate(1216,-15);c.scale(-1,1)
 let t=f-7,x=-449,y=965
 if(t<4){
 let k=[1,.91,.7,.29][t]
 for(let i=0;i<9;i++){
 let a=i*2*Math.PI/9+.27
 c.save();c.translate(x,y);c.rotate(a)
 let d=([242,280,177,197,179,160,322,383,175][i])*k
 c.scale(d,d)
 fill(c,'M-.1 -.2L.41 -.064L.29 -.012L1 0L.19 .115L.35 .16L-.05 .195Z','#ff8b29')
 fill(c,'M-.04 -.15L.27 -.058L.74 0L.18 .08L.27 .11L-.1 .15Z','#ffe478')
 c.restore()
 }
 flash(c,x,y,215*k,.19,'#fffde8',.56)
 flash(c,x,y,255*k,-1.42,'#fffdf2',.37)
 }
 for(let i=0;i<39;i++){
 const rnd=k=>((Math.sin(i*62.31+k)*73481.3)%1+1)%1
 let a=rnd(7)*Math.PI*2,len=4+Math.floor(rnd(1)*10)
 if(t>=len)continue
 let d=(75+Math.sqrt((t+1)/len)*(139+rnd(3)*371))*(i%3===0?.73:1)
 let u=x+Math.cos(a)*d,w=y+Math.sin(a)*d+1.07*t*t
 let size=(15+rnd(4)*52)*(1-t/len)
 if(u<-681||w>1240||w<0)continue
 flash(c,u,w,size,a,'#ff8e2e',.205)
 flash(c,u,w,size*.7,a,'#fff5b0',.18)
 if(i%6===3)flash(c,u,w,size*.37,a+1.57,'#fff9c5',.26)
 }
 c.restore()
}

async function main(){
await setup()
let test=process.argv.includes('test'),frames=test?[1,3,4,5,6,7,21,23,25]:Array.from({length:36},(_,i)=>i)
let sheet=createCanvas(test?1440:1620,test?1440:1620),ctx=sheet.getContext('2d')
ctx.fillStyle='#efe5d9';ctx.fillRect(0,0,sheet.width,sheet.height)
for(let [i,f] of frames.entries()){
let v=draw(f)
if(test)console.log(f,kinematics(f).tip.map(Math.round))
let w=test?480:270,k=test?3:6
if(test){let [x,y]=kinematics(f).palm;ctx.drawImage(v,Math.min(N-1250,Math.max(0,ox+x-504)),oy+y-785,1250,1250,(i%k)*w,Math.floor(i/k)*w,w,w)}else ctx.drawImage(v,(i%k)*w,Math.floor(i/k)*w,w,w)
if(test&&[0,7,11].includes(f))await sharp(v.toBuffer('image/png')).resize(1280).flatten({background:'#eff'}).toFile('sample'+f+'.png')
if(!test){
const img=cropBounds(v)
console.log(f,...img)
if(img[0]<5||img[1]<5||img[2]>=2043||img[3]>=2043)throw Error('off canvas')
}
if(!test&&!process.argv.includes('bounds'))fs.writeFileSync('Pack/Frames/Stoker_'+('0'+f).slice(-2)+'.png',v.toBuffer('image/png'))
}
fs.writeFileSync(test?'quick.png':'frames.png',sheet.toBuffer('image/png'))
}
module.exports={kinematics,transform,ox,oy};if(require.main===module)main().catch(e=>{console.error(e);process.exit(1)})

function cropBounds(v){
let d=v.getContext("2d").getImageData(0,0,N,N).data,x=N,y=N,w=0,h=0
for(let i=0;i<d.length;i+=4)if(d[i+3]>0){let a=(i/4)%N,b=(i/4/N)|0
x=Math.min(x,a);w=Math.max(w,a);y=Math.min(y,b);h=Math.max(h,b)}
return [x,y,w,h]
}

