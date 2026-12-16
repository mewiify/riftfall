const fs=require('fs')
function patch(n,fn){fs.writeFileSync(n,fn(fs.readFileSync("beforeHood/"+n,'utf8')))}
patch('build.js',s=>s.replace("rig.arms={}",`// The visible upper lip is part of the hood. Occlude the hair crown, leaving side locks in front.
{
const hood=layers.find(p=>p.name==='Hood')
const x=151,y=125,w=558,h=265
const c=createCanvas(w,h),g=c.getContext('2d')
g.translate(-x,-y)
g.beginPath()
g.moveTo(170,221)
g.lineTo(355,135)
g.lineTo(547,136)
g.lineTo(674,247)
g.lineTo(702,303)
g.quadraticCurveTo(673,333,635,304)
g.bezierCurveTo(591,243,537,194,475,200)
g.bezierCurveTo(438,200,360,235,306,270)
g.quadraticCurveTo(274,291,253,322)
g.quadraticCurveTo(190,293,170,221)
g.closePath();g.clip()
g.drawImage(await loadImage(hood.input),0,0)
const name='Hood-rim',left=hood.left+x,top=hood.top+y,input=c.toBuffer('image/png'),file='Parts/'+name+'.png'
save(dir+file,input)
layers.push({name,left,top,input})
rig.layers.push({name,file,z:layers.length,parent:'Hood',left,top,width:w,height:h,pivot:[427-x,599-y],canvasPivot:[721,640]})
}
rig.arms={}`))
patch('animate.js',s=>s.replace("Hood:[0,0,0]", "Hood:[0,0,0],'Hood-rim':[0,0,0]"))
patch('board.js',s=>s.replace("'Head','Hair-front'","'Head','Hair-front','Hood-rim'"))
patch('TrackerArt/init.luau',s=>s.replace('Hood=true, Head=true','Hood=true, ["Hood-rim"]=true, Head=true'))

