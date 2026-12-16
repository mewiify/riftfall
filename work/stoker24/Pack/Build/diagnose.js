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
setup().then(async()=>{let v=createCanvas(1100,460),c=v.getContext('2d');c.fillStyle='#ebf5ff';c.fillRect(0,0,1100,460);c.drawImage(parts.tool,-65,-155);fs.writeFileSync("inspecttool.png",v.toBuffer("image/png"))})
