const fs=require('fs')
let b=fs.readFileSync('pregrip.js','utf8').replace("183,338,-192,40,1040,'Arm-grip',54,1195","165,341,-202,36,1040,'Arm-grip',45,1195")
b=b.replace("let file='Parts/",`// Cut an occlusion window along the inside knuckle contours. The shaft is drawn
// below the arm so the fingertips stay in front of it at every angle.
if(name==='Arm-grip'){
 const {createCanvas,loadImage}=require('@napi-rs/canvas')
 const c=createCanvas(info.width,info.height),g=c.getContext('2d')
 g.drawImage(await loadImage(input),0,0)
 g.globalCompositeOperation='destination-out'
 g.beginPath()
 g.moveTo(33,181); g.lineTo(32,177)
 g.bezierCurveTo(42,176,45,166,41,162)
 g.bezierCurveTo(47,159,49,152,46,145)
 g.bezierCurveTo(55,145,58,135,53,127)
 g.lineTo(56,124)
 g.bezierCurveTo(63,126,69,120,72,116)
 g.bezierCurveTo(80,119,86,113,88,105)
 g.lineTo(95,114);g.lineTo(99,124);g.lineTo(55,172);g.lineTo(39,181)
 g.closePath();g.fill()
 input=c.toBuffer('image/png')
}
let file='Parts/`)
fs.writeFileSync('build.js',b)
