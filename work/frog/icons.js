const fs=require('fs'),sharp=require('sharp'),z=require('zlib')
async function main(){
let layers=[]
for(let [i,name] of ['Mark','Volley','Splash','Projectile'].entries()){
let input=await sharp('pack/Spells/'+name+'.png').resize(250,250,{fit:'contain',background:'#00000000'}).png().toBuffer()
layers.push({input,left:i%2*256+3,top:Math.floor(i/2)*256+3})
}
await sharp({create:{width:512,height:512,channels:4,background:'#00000000'}}).composite(layers).png().toFile('pack/Rig/Icons.png')
let data=await sharp('pack/Rig/Icons.png').raw().toBuffer()
let chunks=z.zstdCompressSync(data).toString('base64').match(/.{1,125000}/g)
chunks.forEach((s,i)=>fs.writeFileSync('TrackerArt/Icons'+(i+1)+'.luau','return "'+s+'"\n'))
let idx='TrackerArt/Index.luau'
fs.writeFileSync(idx,fs.readFileSync(idx,'utf8').replace(/Icons = \d+/,'Icons = '+chunks.length))
let a=fs.readFileSync('pyre.luau','utf8').replaceAll('Pyre','Tracker')
a=a.slice(0,a.indexOf('function Art.cast')).replace(/-- Tracker's face[\s\S]*?local portraitMotion/,`-- Crop the head, hood and capelet from the resting cutout.
local PORTRAIT = {x=355,y=198,size=696}
local PORTRAIT_LAYERS = { Hood=true, Head=true, ["Hair-front"]=true, Costume=true, ["Arm-grip"]=true, ["Arm-cast"]=true }
local portraitMotion`).replace('-- 0 face, 1 Flare, 2 Detonate, 3 Strike','-- 0 portrait, 1 Volley, 2 splash, 3 projectile, 7 Mark').replace('local view = image(parent, icons','if number == 7 then number = 0 end\n\tlocal view = image(parent, icons').replace('if nextPose[1] ~= pose[1] and i == 10 then nextPose = pose end','if nextPose[1] ~= pose[1] then nextPose = pose end')
let b=fs.readFileSync('previous.luau','utf8')
a+=b.slice(b.indexOf('function Art.cast')).replace('.31 else .19','.82*11/16 else .67*7/16').replace('local travel = .24','local travel = .18').replace('else center(src)','else center(src) + Vector2.new(src.AbsoluteSize.X*.36,-src.AbsoluteSize.Y*.16)').replace('if volley then 6 else 5','if volley then 1 else 3').replace('t*320','math.deg(math.atan2(finish.Y-start.Y,finish.X-start.X))-24').replace('tile(v,8)','v.ImageRectOffset = Vector2.new(0,256)')
fs.writeFileSync('TrackerArt/init.luau',a)
}
main()
