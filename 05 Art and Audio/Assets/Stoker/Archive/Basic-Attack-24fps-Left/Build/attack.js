const {createCanvas,loadImage,Path2D}=require('@napi-rs/canvas'),sharp=require('sharp'),fs=require('fs'),path=require('path')
const rad=Math.PI/180,ox=731,oy=714,N=2048,art={},parts={}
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
c.save();c.beginPath();c.rect(380,867,270,334);c.clip();c.drawImage(art.Furnace,173,730,419,447);c.restore()})
part('left','515 888L584 886L627 765L632 951L623 986L607 996L619 1010L588 1046L590 1091L568 1115L578 1152L563 1196H390L415 1127L438 1090L429 1064L458 1025L462 972L481 967L479 949L505 923L509 898',c=>{
fill(c,'M516 893Q535 771 592 774L655 808L633 965L581 1040L480 994Z','#32212d',ink)})
part('right','749 1023L808 1012L855 985L899 985L903 1022L1015 1101L1020 1206H757L751 1067L772 1060',c=>{
fill(c,'M700 818L804 774Q875 894 894 1040L775 1061L719 963Z','#352332',ink)
fill(c,'M722 871L774 959L871 985L805 836Z','#472f3c')})
part('tail','635 1016L686 1015L710 1009L732 1026L758 1029L775 1040L749 1082H593L587 1050L620 1007L609 995',c=>fill(c,'M557 750L808 692L856 983L664 1032L571 1005Z','#381320',ink))
part('apron','626 734Q735 727 819 735L858 842L942 1021L897 1012L894 989Q850 982 834 1002Q786 1042 727 1023L729 1012L707 1006L639 1028L630 958',c=>fill(c,'M635 703L805 697L815 736L890 978L642 999Z','#392432',ink))
part('far','745 500L817 515L948 624L1000 844L924 876L878 847L862 819L853 780L857 769L844 747L833 730L820 692L809 668L795 651L779 583L764 534',c=>fill(c,'M739 520Q790 505 821 564L836 625Q788 639 749 604Z','#b9897a',ink))
part('chest','554 574L558 527L591 478L596 468L659 466L695 483L717 481L744 486L747 500L774 530L791 573L795 646L815 676L807 696L822 700L828 744L770 742L664 749L624 744L585 882L508 884L497 871L519 828L448 810L456 663L546 625L559 604',c=>{
fill(c,'M548 520Q583 463 663 469L741 504Q800 563 786 644L804 703L571 713L582 657Q536 626 548 520Z','#3d2a37',ink)
fill(c,'M586 439L721 449L705 525L608 502Z','#ac716b',ink)
fill(c,'M541 611L577 584L581 535L598 506L554 494Z','#cea999',ink)})
part('head','334 0H995L982 165L929 224L914 228Q932 248 928 276Q929 324 966 310Q953 339 911 342Q926 385 907 403L899 402L888 396L881 392L873 432L853 445L840 446L820 461L809 449Q804 481 746 484L692 482L659 475L658 466L596 468L595 476L547 480L564 464L527 469L537 453L526 435L498 443L486 438L464 435L452 405L443 398L404 390L354 349',c=>fill(c,'M498 425L551 417L636 460L581 474L521 463Z','#281b28',ink))
part('arm','338 527L385 515L446 517L477 520L516 503L544 478L574 487Q630 517 606 589L593 611L577 628L563 604L523 674L439 684L327 599',c=>{
fill(c,'M347 525Q351 487 391 473L441 498L456 559L437 588L377 601Z','#422831',ink)})
part('palm',null,c=>fill(c,'M331 477Q341 427 418 428Q467 442 467 491Q463 536 393 544Q335 551 331 477Z','#35232d',ink))
part('fingers','318 470L347 388L440 389L462 430L462 452L472 464L476 483L469 504L426 529Q385 523 415 494L425 485L416 477L385 489L365 482L352 464',c=>{})
part('tool','117 486L323 444L322 470L355 464L370 483L412 474L418 465L463 455L461 448L517 438L522 483L470 497L446 501L340 524L263 574L119 602',c=>{
fill(c,'M235 487L856 367L870 429L245 544Z','#5e3c35',ink,6)
fill(c,'M242 490L851 373L853 384L245 508Z','#92604d')
fill(c,'M244 532L857 411L858 430L245 544Z','#37222b')
for(let i=489;i<826;i+=53)fill(c,'M'+i+' '+(438-.19*(i-489))+'q27 22 13 58',null,'#3a2327',3)
fill(c,'M815 287L904 227L991 213L1043 272L1091 442L963 546L890 498L834 352Z','#45313b',ink,7)
fill(c,'M816 287L910 229L957 224L850 304Z','#78545c')
fill(c,'M820 288L848 303L891 440L862 431Z','#302230')
fill(c,'M811 363Q852 345 884 340Q928 347 938 411L921 435L842 458Q793 452 789 395Z','#362634',ink,6)
fill(c,'M793 368L863 354Q903 388 879 451L812 461Q776 439 793 368Z','#83523b',ink)
fill(c,'M790 384L868 370L875 388L787 401Z','#dea06b')
fill(c,'M786 415L878 397L872 437L806 451Z','#533336')
fill(c,'M782 371Q824 386 812 443L792 449L782 439Q801 401 765 374Z','#c18552',ink,4)
c.save()
c.clip(new Path2D('M467 455L785 386L792 443L467 494Z'))
c.drawImage(art.Hammer,65,200,1060,444)
c.restore()
c.save()
c.clip(new Path2D('M817 289L918 227L982 221L971 475L928 517L880 454L794 447L799 378L842 357Z'))
c.drawImage(art.Hammer,77,185,1041,438)
c.restore()
c.save();c.clip(new Path2D('M917 224L1021 184L1114 300L1149 435L1114 557L931 573L882 455L845 456L866 441L884 402L906 406L920 374L916 342Q943 345 968 309L934 294L934 258Z'));c.drawImage(art.Stoker,0,0);c.restore()})
}


// Frame, hips dx/dy, spine, head, working arm, hammer, far arm, leading leg step, lift, apron
const keys=[
[0,0,0,0,0,0,0,0,0,0,0],
[1,10,9,3,2,2,5,-6,0,0,-2],
[3,47,49,12,7,16,15,-24,0,0,-9],
[4,48,37,10,7,21,5,-27,-21,-26,-6],
[5,14,-4,3,3,24,-22,-20,-78,-56,2],
[6,-45,-1,-11,-5,5,-93,-30,-139,-28,7],
[7,-104,77,-23,-17,-51,-178,-56,-178,0,-5],
[8,-104,77,-23,-17,-51,-178,-56,-178,0,-5],
[9,-113,84,-25,-18,-55,-186,-59,-178,0,-9],
[11,-119,91,-26,-21,-57,-189,-54,-178,0,-16],
[13,-108,85,-25,-19,-56,-184,-45,-178,0,-18],
[16,-90,77,-18,-10,-53,-171,-32,-178,0,-4],
[19,-75,60,-10,-4,-40,-151,-22,-178,0,2],
[21,-64,57,-7,-2,-30,-135,-15,-178,0,2],
[23,-42,39,-2,0,-9,-101,-9,-135,-32,0],
[25,1,-2,6,3,15,-56,4,-63,-56,-6],
[27,17,-5,5,4,11,-18,9,-11,-20,-7],
[29,9,17,2,4,-4,5,4,0,0,-1],
[31,-3,9,-2,-2,-3,2,-3,0,0,4],
[33,-1,2,-.3,-.4,.3,-1,-1,0,0,1],
[35,0,0,0,0,0,0,0,0,0,0]]
function pose(f){
let i=0;while(keys[i+1][0]<f)i++
let u=keys[i],v=keys[i+1],p=keys[i-1]||u,q=keys[i+2]||v,d=v[0]-u[0],t=(f-u[0])/d
return u.map((a,j)=>{
 let b=v[j],l=(a-p[j])*(b-a)>0?(b-p[j])*d/(v[0]-p[0]):0,r=(q[j]-b)*(b-a)>0?(q[j]-a)*d/(q[0]-u[0]):0
 return a+(b-a)*t*t*(3-2*t)+t*(1-t)*(l*(1-t)-r*t)
})
}
function kinematics(f){
const [_,dx,dy,lean,head,arm,rot,far,step,up,cloth]=pose(f)
const waist=[703,717],tr=transform(waist,lean,dx,dy),shoulder=[566,549],s=tr(shoulder),g=[400,479],palm=transform(shoulder,arm,s[0]-shoulder[0],s[1]-shoulder[1])(g)
const tip=transform(g,rot,palm[0]-g[0],palm[1]-g[1])([985,383])
return {dx,dy,lean,head,arm,rot,far,step,up,cloth,waist,tr,shoulder,s,g,palm,tip}
}
function draw(f,fx=true){
let v=createCanvas(N,N),c=v.getContext('2d');c.imageSmoothingQuality='high';c.translate(ox,oy)
let {dx,dy,lean,head,arm,rot,far,step,up,cloth,waist,tr,shoulder,s,g,palm,tip}=kinematics(f)
function put(name,o=[0,0],a=0,d=o){
 c.save();c.translate(...d);c.rotate(a*rad);c.translate(-o[0],-o[1]);c.drawImage(parts[name],0,0);c.restore()
}
if(f===0||f===35){c.drawImage(art.Stoker,0,0);return v}
if(fx)trail(c,f)
put('forge')
put('tail',waist,cloth*.7,[703+dx,717+dy*.64])
put('right',[886,1158],Math.min(0,dx*.074))
put('left',[488,1169],(dx-step)*.09,[488+step,1169+up])
put('apron',waist,cloth+lean*.41,tr(waist))
put('far',[766,550],far,tr([766,550]))
put('chest',waist,lean,tr(waist))
put('arm',shoulder,arm,s)
put('palm',g,arm,palm)
put('tool',g,rot,palm)
let face=[678,468],h=tr(face)
put('head',face,head,h)
let look=Math.min(1,Math.max(0,(f-1)/3),Math.max(0,(29-f)/5))
if(look>0){
 c.save();c.translate(...h);c.rotate(head*rad);c.translate(-678,-468)
 for(let [d,left,top,w,h,shift] of [['M612 370Q640 368 695 401Q690 428 647 422Q612 415 612 370Z',630,371,54,54,15],['M765 409Q787 400 813 393Q801 442 770 435Q755 433 765 409Z',760,394,40,43,6]]){
 c.save();c.clip(new Path2D(d))
 fill(c,d,'#faefea');fill(c,'M605 365L691 374L816 384L817 412L765 423L695 410L614 382Z','#af8d99')
 c.translate(-look*shift,look*2)
 c.clip(new Path2D(left===630?'M630 372L684 386Q685 423 655 424Q623 422 630 372Z':'M762 405L799 394Q798 426 778 436Q752 445 762 405Z'))
 c.drawImage(art.Stoker,0,0)
 c.restore()
 }
 c.restore()
}
const twist=rot-arm
put('fingers',g,arm+Math.max(-45,Math.min(38,twist+180*Math.round(-twist/180))),palm)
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
 let [start,end,s]=[[9,-37,.07],[-35,-120,.56],[-31,-198,1],[-55,-202,.92],[-83,-204,.73],[-116,-208,.5],[-133,-212,.34],[-156,-215,.18],[-175,-215,.065]][f-5]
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
 c.restore()
}
function flash(c,x,y,r,angle,color,aspect=.27){
 c.save();c.translate(x,y);c.rotate(angle);c.scale(r,r*aspect)
 fill(c,'M-1 0Q-.12 -.1 0 -1Q.1 -.12 1 0Q.12 .1 0 1Q-.1 .14 -1 0Z',color)
 c.restore()
}
function sparks(c,f){
 if(f<7||f>20)return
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
 if(u<-654||w>1240||w<0)continue
 flash(c,u,w,size,a,'#ff8e2e',.205)
 flash(c,u,w,size*.7,a,'#fff5b0',.18)
 if(i%6===3)flash(c,u,w,size*.37,a+1.57,'#fff9c5',.26)
 }
}

async function main(){
await setup()
let test=process.argv.includes('test'),frames=test?[0,3,5,6,7,11,16,21,25]:Array.from({length:36},(_,i)=>i)
let sheet=createCanvas(test?1440:1620,test?1440:1620),ctx=sheet.getContext('2d')
ctx.fillStyle='#efe5d9';ctx.fillRect(0,0,sheet.width,sheet.height)
for(let [i,f] of frames.entries()){
let v=draw(f)
if(test)console.log(f,kinematics(f).tip.map(Math.round))
let w=test?480:270,k=test?3:6
ctx.drawImage(v,(i%k)*w,Math.floor(i/k)*w,w,w)
if(test&&[0,7,11].includes(f))await sharp(v.toBuffer('image/png')).resize(1280).flatten({background:'#eff'}).toFile('sample'+f+'.png')
if(!test){
const img=cropBounds(v)
console.log(f,...img)
if(img[0]<5||img[1]<5||img[2]>=2043||img[3]>=2043)throw Error('off canvas')
}
if(!test)fs.writeFileSync('Pack/Frames/Stoker_'+('0'+f).slice(-2)+'.png',v.toBuffer('image/png'))
}
fs.writeFileSync(test?'quick.png':'frames.png',sheet.toBuffer('image/png'))
}
main().catch(e=>{console.error(e);process.exit(1)})

function cropBounds(v){
let d=v.getContext("2d").getImageData(0,0,N,N).data,x=N,y=N,w=0,h=0
for(let i=0;i<d.length;i+=4)if(d[i+3]>0){let a=(i/4)%N,b=(i/4/N)|0
x=Math.min(x,a);w=Math.max(w,a);y=Math.min(y,b);h=Math.max(h,b)}
return [x,y,w,h]
}
