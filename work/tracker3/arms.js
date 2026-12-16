const fs=require('fs')
function patch(n,fn){fs.writeFileSync(n,fn(fs.readFileSync(n,'utf8')))}
patch('build.js',s=>s.replace("save(dir+'layout.json'",`
const {createCanvas,loadImage}=require('@napi-rs/canvas')
rig.arms={}
for(const [name,x,y,w,h,pw,ph,pivot,cutPath] of [
 ['Point',392,209,176,160,342,310,[46,176],[[10,291],[48,269],[82,235],[120,186],[144,160],[173,148],[206,126],[323,64],[480,88],[496,155],[465,302],[285,365],[144,370],[21,335]]],
 ['Reach',990,90,172,193,358,400,[65,300],[[78,467],[82,405],[95,352],[127,270],[154,250],[175,242],[188,123],[190,60],[341,48],[455,72],[470,233],[292,327],[289,419],[179,443],[121,514]]]
]){
const c=createCanvas(w*3,h*3),g=c.getContext('2d')
g.beginPath();for(let pt of cutPath)g.lineTo(...pt);g.closePath();g.clip()
g.drawImage(await loadImage('src/poses.png'),x,y,w,h,0,0,w*3,h*3)
let file='Parts/'+name+'.png'
await sharp(c.toBuffer('image/png')).resize(pw,ph,{fit:'fill'}).toFile(dir+file)
rig.arms[name]={file,width:pw,height:ph,pivot,canvasPivot:[870,718],parent:'Costume'}
}
save(dir+'layout.json'`))
patch('animate.js',s=>s.replace("const rarm=1.8*air-14*wind+37*push-23*blast","const rarm=1.8*air+(cast?28:-6)*wind+34*push-14*blast")
.replace("if(n==='Dew'){",`const alternate=act&&f>=6.34&&f<11.34?'Point':cast&&f>=8.34&&f<13?'Reach':null
if(n==='Arm-cast'&&alternate){
const part=rig.arms[alternate]
apply('Costume')
ctx.translate(...part.canvasPivot)
ctx.rotate((alternate==='Point'?rarm-40:rarm+17)*D)
ctx.drawImage(art[alternate],-part.pivot[0],-part.pivot[1])
}else if(n==='Dew'){`).replace('pulse(6,7,12,16)','pulse(5.5,6.34,11.5,15)').replace('pulse(10,11,13,16)','pulse(7,8.34,13,16)').replace("for(let p of rig.layers)art","for(let [n,p] of Object.entries(rig.arms))art[n]=await loadImage('pack/Rig/'+p.file)\nfor(let p of rig.layers)art"))
patch('bakeRig.js',s=>s.replace('function scene()',`for(let [name,arm] of Object.entries(rig.arms))art[name]={...arm,name,file:'pack/Rig/'+arm.file}
function scene()`))
patch('board.js',s=>s.replace("338+26*(idx-7),205-8","350+29*(idx-7),191-8").replace("370-9*(i-18),32+25*(i-18),97,92","328+22*(i-18),101-20*(i-18),105,82"))

