const fs=require("fs")
let s=fs.readFileSync("build.js","utf8")
s=s.slice(0,s.indexOf('const {im,a}'))+`const {im,a,ids}=cc('src/'+sheet+'.png',90)
for(const [j,name] of labels.entries()){
let b=a[j];const x=Math.max(0,b.l-3),y=Math.max(0,b.u-3),w=Math.min(im.width,b.r+4)-x,h=Math.min(im.height,b.b+4)-y
const p=new PNG({width:w,height:h});PNG.bitblt(im,p,x,y,w,h,0,0);
for(let r=0;r<h;r++)for(let c=0;c<w;c++){
 let at=(r+y)*im.width+c+x
 if(ids[at]===b.i) continue
 let close=false
 for(let u=-2;u<=2;u++)for(let v=-2;v<=2;v++)if(ids[at+u*im.width+v]===b.i)close=true
 if(!close)p.data[4*(r*w+c)+3]=0
}
parts[name]=PNG.sync.write(p)
}}
async function render(){
await cut('head',['Hood','Hair-front','Head'])
await cut('body',['Costume','Leg-left','Leg-right','Arm-cast','Arm-grip'])
await cut('props',['Cape','Flute','Dew'])
save('pack/Spells/Dew.png',parts.Dew)
for(let [sheet,x,y,folder,labels] of [['poses',681,566,'Poses',['Attack','Ability','Hit','Rest']],['fx',656,502,'Spells',['Projectile','Volley','Splash','Mark']]]){
 const meta=await sharp('src/'+sheet+'.png').metadata()
 for(let [i,name] of labels.entries()){
 const left=i%2*x,top=(i>>1)*y,buf=await sharp('src/'+sheet+'.png').extract({left,top,width:left?meta.width-x:x,height:top?meta.height-y:y}).png().toBuffer()
 const out=await sharp(buf).trim({threshold:25}).png().toBuffer()
 await sharp(out).resize(640,640,{fit:'contain',background:'#00000000'}).toFile('pack/'+folder+'/'+name+'.png')
 }}
fs.copyFileSync("pack/Concepts/Tracker-Dart-Frog-v3.png","pack/Poses/Idle.png")
`+s.slice(s.indexOf('let layers=[]'))
s=s.slice(0,s.indexOf(' const c=createCanvas'))+` const c=createCanvas(438,245),g=c.getContext('2d')
 g.drawImage(await loadImage(parts['Arm-grip']),0,0)
 g.globalCompositeOperation='destination-in'
 g.beginPath();g.moveTo(0,40);g.lineTo(108,40);g.lineTo(117,90)
 g.quadraticCurveTo(106,106,87,101)
 g.bezierCurveTo(85,116,76,130,65,124)
 g.bezierCurveTo(76,140,72,152,59,153)
 g.bezierCurveTo(70,169,62,177,56,177)
 g.bezierCurveTo(61,192,52,200,35,201)
 g.lineTo(0,201);g.closePath();g.fill()
 input=await sharp(c.toBuffer('image/png')).resize(width,h,{fit:'fill'}).extract({left:0,top:29,width:94,height:141}).png().toBuffer()
 top+=29; ay-=29;info.width=94;info.height=141
}
`+s.slice(s.indexOf("let file='Parts/"))
s=s.slice(0,s.indexOf("await part('Cape'"))+`await part('Cape',761,342,682,381,37,'Costume',0,395)
await part('Leg-left',212,458,999,165,44,'root',0,338)
await part('Leg-right',174,742,999,63,44,'root',0,338)
await part('Arm-grip',328,330,680,278,63,'Costume',0,196)
await part('Flute',1160,194,747,180,38,'Arm-grip',-42,220)
parts.Fingers=parts['Arm-grip']
await part('Fingers',328,330,680,278,63,'Arm-grip',0,196)
await part('Dew',53,991,480,15,125,'Arm-cast',9,177)
await part('Arm-cast',266,810,561,46,149,'Costume',0,252)
await part('Hood',731,294,41,427,599,'Head',0,665)
await part('Costume',439,492,608,228,394,'root',0,460)
await part('Head',445,516,238,204,402,'Costume',0,382)
await part('Hair-front',557,437,211,285,90,'Head',0,428)
await cut('faces',['Cast','Blink','Hit'])
`+s.slice(s.indexOf('const head='))
fs.writeFileSync("build.js",s.replace("Tracker.psd","Tracker-v3.psd"))

