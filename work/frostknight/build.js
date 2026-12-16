const fs=require('fs'),{PNG}=require('pngjs'),sharp=require('sharp'),{createCanvas,loadImage,Path2D}=require('@napi-rs/canvas'),psd=require('./psd'),cc=require('./check')
const out='pack/Rig/',W=1440
const rig={width:W,height:W,origin:[805,1337],layers:[]},images=[],all={}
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
 if((sheet==='under'&&ids[idx]!==p.i)||n.data[s]<10||(ids[idx]&&ids[idx]!==p.i))n.data.fill(0,s-3,s+1)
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
crop('under',['Left','Right','Torso','Arm'])
crop('icons',['FrostStance','GlacierCutIcon','IceArmorIcon'])
crop('poses',['Attack','GlacierCut','IceArmor','Hit'])
for(let n of Object.keys(all)){
 if(['Attack','GlacierCut','IceArmor','Hit'].includes(n))await sharp(all[n]).resize(780,780,{fit:'contain',background:'#00000000'}).png().toFile('pack/Poses/'+n+'.png')
 if(/Icon|Stance/.test(n))await sharp(all[n]).resize(480,480,{fit:'contain',background:'#00000000'}).extend({left:16,right:16,top:16,bottom:16,background:'#00000000'}).png().toFile('pack/Icons/'+n.replace('Icon','')+'.png')
 all[n]=await loadImage(all[n])
}
const ref=await loadImage('FrostKnight-v1.png')
const cut=(c,p)=>{c.save();poly(c,p);c.drawImage(ref,0,0);c.restore()}
const shape=(c,p,color,outline)=>{let path=new Path2D('M'+p+'Z');c.fillStyle=color;c.fill(path);if(outline){c.lineWidth=3;c.strokeStyle=outline;c.stroke(path)}}
const layer=(name,parent,x,y,path)=>put(name,parent,[x,y],c=>cut(c,path))
put('CapeL','Body',[696,637],c=>c.drawImage(all.Left,150,589,626,716))
put('CapeR','Body',[888,666],c=>c.drawImage(all.Right,824,670,487,609))
put('Lining','Body',[805,714],c=>{
let g=c.createLinearGradient(650,768,822,1196);g.addColorStop(0,'#130f38');g.addColorStop(.67,'#303680');g.addColorStop(1,'#8295ec')
shape(c,'596 691L917 645 991 1121 838 1093Q807 1108 788 1177L779 1149 743 1167 718 1117 586 1134 607 1083 513 1159Q618 905 596 691',g,'#17183e')
shape(c,'658 828L548 1102 636 1012 621 1083 778 940 746 1116 818 1037 794 1153 927 1000 864 784','#17163788')
})
put('LegL','root',[585,1336],c=>{
 shape(c,'626 1107L665 846 800 793 838 909 743 1118','#242351','#141538')
 cut(c,'635 960L751 923 819 892 833 986 805 1043 809 1056 783 1082 793 1077 790 1094 764 1117 760 1150 718 1185 678 1238 699 1248 652 1286 667 1362 505 1362 532 1294 557 1271 546 1263 569 1237 566 1215 610 1198 594 1176 610 1172 604 1107 633 1081 625 1060 655 1000 676 1044 654 967')
})
put('LegR','root',[965,1313],c=>{
 shape(c,'839 818L978 827 989 1067 963 1202 889 1183 850 1048','#22214b','#141538')
 cut(c,'833 935L937 879 998 966 1015 1008 999 1057 1022 1037 1024 1086 1006 1108 1002 1152 976 1182 974 1191 989 1181 1004 1222 996 1238 1028 1257 1105 1327 834 1330 881 1287 853 1209 888 1220 883 1186 850 1152 853 1117 871 1090 848 1084 859 1062 850 1046 860 1019')
})
layer('Far','Body',934,642,'926 594L947 554 1105 465 1098 780 1083 903 1074 927 1044 945 1027 946 1005 923 966 877 927 797')
put('Body','root',[829,844],c=>{
 c.save();poly(c,'683 536L930 540 946 762 922 854 824 921 690 920 632 771');c.drawImage(all.Torso,582,482,451,636);c.restore()
 cut(c,'641 524L893 546 935 630 960 666 942 737 925 768 951 822 921 866 794 893 701 940 650 914 644 842 676 795 650 726')
})
layer('Skirt','Body',862,829,'638 921L672 876 697 865 692 836 736 778 763 795 791 785 826 819 842 833 834 803 876 823 909 786 927 820 949 811 968 786 986 854 976 875 1026 938 1047 1006 1005 981 981 954 959 910 968 958 950 934 968 1025 993 1056 1032 1169 958 1122 910 1086 884 1030 886 1060 855 1030 846 953 818 927 785 982 744 956 678 978 698 929')
const helm='529 202L787 69 1114 55 1114 451 982 491 986 502 958 523 951 549 924 574 929 542 879 587 828 564 835 583 734 535 706 506 677 456 669 474 575 380 621 385 555 295 602 315'
const head=(c,n)=>{
 cut(c,helm)
 if(n==='Head')return
 shape(c,'776 446L866 474 907 514 964 456 938 503 909 520 881 498 845 504 800 485','#11143f')
 let left={Smile:'790 474 Q821 449 862 492 Q819 471 790 474',Blink:'791 466 Q816 499 862 491 Q815 505 791 466',Cast:'783 450L842 466 881 495 Q805 512 783 450',Hit:'795 454L859 494 801 482 837 484'}[n]
 let right={Smile:'917 504Q938 478 955 475L938 486',Blink:'918 503 Q940 501 953 473 Q946 500 918 503',Cast:'913 505L956 466 Q947 510 913 505',Hit:'952 473L918 505 945 498 932 497'}[n]
 c.shadowColor='#27dfff';c.shadowBlur=n==='Cast'?19:7
 for(let p of [left,right])shape(c,p,n==='Cast'?'#edffff':'#74eeff')
}
put('Head','Body',[815,542],c=>head(c,'Head'))
const hp=rig.layers.at(-1);hp.swaps={}
for(let n of ['Smile','Blink','Cast','Hit']){
 put(n,null,null,c=>head(c,n),true)
 hp.swaps[n]='Faces/'+n+'.png'
}
put('Upper','Body',[673,647],c=>{
 c.save();c.translate(559,865);c.rotate(-.067);c.drawImage(all.Arm,-35,-268,201,300);c.restore()
 cut(c,'509 794L523 711 631 607 722 655 700 738 674 765 646 808 595 842 516 849')
})
layer('Pauldron','Body',664,612,'368 322L487 282 605 443 601 421 661 492 663 435 717 543 740 564 753 587 768 576 783 625 752 662 737 696 723 646 700 680 636 703 647 677 606 665 557 696 487 705 519 659 469 670 468 637 375 578')
layer('Grip','Upper',557,853,'108 1328L195 1150 407 931 410 900 436 903 389 862 423 840 424 780 469 805 483 849 508 866 498 851 510 828 542 811 580 805 608 824 665 786 700 774 683 817 626 867 634 897 608 928 625 942 672 925 665 953 694 990 692 1012 658 989 617 1004 620 970 592 962 599 1016 615 1040 583 1049 531 1086 542 1026 527 1006 519 1025 501 1028 311 1200 110 1325')
for(let n of ['Idle','Smile','Blink','Cast','Hit']){
 const list=images.filter(p=>['Head','Body','Pauldron','Far'].includes(p.name)).map(({name,input,left,top})=>({input:name==='Head'&&n!=='Idle'?fs.readFileSync(out+'Faces/'+n+'.png'):input,left,top}))
 let v=await sharp({create:{width:W,height:W,channels:4,background:'#00000000'}}).composite(list).png().toBuffer()
 await sharp(v).extract({left:477,top:89,width:598,height:598}).toFile('pack/Portraits/'+n+'.png')
}
let buf=await sharp({create:{width:W,height:W,channels:4,background:'#00000000'}}).composite(images.map(({input,left,top})=>({input,left,top}))).png().toBuffer()
fs.writeFileSync(out+'Assembled.png',buf);fs.writeFileSync(out+'layout.json',JSON.stringify(rig,null,2));psd(out+'FrostKnight-v1.psd',images,buf)
await sharp(buf).resize(700).flatten({background:'#fff5df'}).toFile('rig.png')
}
main().catch(e=>{console.error(e);process.exit(1)})
