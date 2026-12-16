const fs=require('fs')
function patch(name,run){let file=name+'.js',s=fs.readFileSync('../stoker2/'+file,'utf8').replaceAll('Stoker','Herbalist').replaceAll('-v3','-v1').replaceAll('Empowered','Regen')
fs.writeFileSync(file,run(s))}
patch('build',s=>s.replaceAll('/600','/512').replace("['Blink','Cast','Hit','Throw']","['Blink','Cast','Startled','Hit']").replace(/await cut\('props'[\s\S]*?let layers=/,`await cut('props',['Cape','Throw','Potion','Jewel'])
fs.copyFileSync('pack/Concepts/Herbalist-v1.png','pack/Poses/Idle.png')
for(let name of ['Potion','Jewel'])save('pack/Spells/'+name+'.png',parts[name])
// Remove the translucent background haze before packing individual effect regions.
const fx=PNG.sync.read(fs.readFileSync('src/fx.png'))
for(let i=3;i<fx.data.length;i+=4)fx.data[i]=Math.round(Math.max(0,Math.min(255,(fx.data[i]-177)*3.5)))
const clean=PNG.sync.write(fx)
for(let [n,left,top,width,height] of [['Seal',0,0,890,467],['Ivy',891,0,645,490],['Regen',0,471,570,553],['Dew',580,540,956,484]]){
parts[n]=await sharp(clean).extract({left,top,width,height}).png().toBuffer().then(b=>sharp(b).trim({threshold:12}).png().toBuffer())
save('pack/Spells/'+n+'.png',parts[n])
}
for(let [i,n] of ['Prepare','Attack','Regen','Hit'].entries()){
await sharp('src/poses.png').extract({left:i%2*768,top:i>1?471:0,width:768,height:i>1?553:471}).png().toBuffer().then(b=>sharp(b).trim({threshold:12}).toFile('pack/Poses/'+n+'.png'))
}
let layers=`).replace(/await part\('Smoke'[\s\S]*?const head=/,`
await part('Cape',872,275,560,447,120,'Costume',0,660)
await part('Leg-left',225,491,936,135,44,'root',0,401)
await part('Leg-right',220,768,936,76,44,'root',0,401)
await part('Hair-back',810,299,47,442,510,'Head',0,875)
await part('Arm-rest',234,884,633,60,57,'Costume',0,300)
await part('Costume',546,493,539,250,422,'root',0,590)
await part('Arm-grip',273,438,592,210,73,'Costume',0,249)
await part('Head',375,551,217,193,354,'Costume',0,370)
await part('Hair-front',614,448,140,311,302,'Head',0,459)
const arm=rig.layers.find(p=>p.name==='Arm-grip')
arm.throwPivot=[310,70]
arm.swaps={Throw:'Parts/Throw.png'}
await sharp(parts.Throw).resize(363,201,{fit:'fill'}).toFile(dir+arm.swaps.Throw)
const head=`).replace("'Arm-cast'","'Arm-rest'").replace("['Blink','Cast','Hit']","['Blink','Cast','Startled','Hit']").replace("save(dir+'layout.json'",`rig.effects={Potion:'../Spells/Potion.png',Seal:'../Spells/Seal.png'}
save(dir+'layout.json'`))
patch('animate',s=>s.replace(/const pulse[\s\S]*?function apply/,"const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))\nconst act=mode==='Attack',power=mode==='Regen',idle=mode==='Idle',t=f*pi/8\nconst throwNow=(act&&f>=5.8&&f<11.7)||(power&&f>=4&&f<13)\nconst wind=(act||power)?pulse(0,3.6,3.6,7):0\nconst toss=act?pulse(3.6,7,8,16):power?pulse(3,7,10,16):0\nconst hit=mode==='Hit'?pulse(0,2,3,11):0\nconst rock=idle?sin(t):0\nconst lean=-5*wind+(power?1:8)*toss-10*hit\nconst m={\nroot:[0,0,0],\nCostume:[-10*wind+23*toss-22*hit,19*wind+11*toss+15*hit,lean],\nHead:[0,0,.9*rock-(power?-6:3)*toss+2*wind-5*hit],\n'Hair-front':[0,0,.38*rock],'Hair-back':[0,0,1.7*rock+4*toss-3*hit],\nCape:[0,0,1.9*rock+9*toss-5*hit],\n'Arm-grip':[0,0,throwNow?(power?-37:-5)*toss:2*rock+17*wind-7*toss-19*hit],\n'Arm-rest':[0,0,-2*rock+13*wind+(power?46:-41)*toss-32*hit],\n'Leg-left':[0,0,0],'Leg-right':[0,-16*hit,-16*hit]\n}\nlet face='Head'\nif(idle&&f>=11&&f<12.2)face='Blink'\nif(toss>.23)face=power?'Blink':'Cast'\nif(hit>.11)face=hit>.58?'Hit':'Startled'\n"+'function apply').replace("n==='Arm-cast'","n==='Arm-grip'").replace('0]-54','0]-310').replace('1]-114','1]-70').replace(/ if\(n==='Flame'[\s\S]*? ctx.drawImage\(art\[n===/," ctx.drawImage(art[n===").replace("return c.toBuffer",`// Keep the effect slots in one stable order even while hidden.
const bloom=power?pulse(4,7,10,13):act?pulse(5.8,6.8,9,11.7):0
for(let [i,d] of [-1,1,-1,1].entries()){
 const side=i<2,scale=bloom*(power?1:side?.93:0),phase=t+i*1.9
 const x=735+d*(side?466:380)+20*sin(phase), y=(side?491:777)+41*sin(phase+1.6)
 ctx.save();ctx.translate(x,y);ctx.rotate((power?8:20)*d*D+sin(phase)*.14)
 ctx.drawImage(art.Potion,-60*scale,-88*scale,120*scale,176*scale);ctx.restore()
}
const seal=power?pulse(3.5,7,10,14):0
ctx.drawImage(art.Seal,746-434*seal,892-141*seal,868*seal,282*seal)
return c.toBuffer`).replace("const modes=",`for(let n of ['Potion','Seal'])art[n]=await loadImage('pack/Spells/'+n+'.png')
const modes=`))
patch('bakeRig',s=>s.replaceAll('1024','960').replace('width:395,height:186', 'width:363,height:201').replace('function scene()',`art.Potion={name:'Potion',width:120,height:176,file:'pack/Spells/Potion.png'}
art.Seal={name:'Seal',width:720,height:342,file:'pack/Spells/Seal.png'}
function scene()`))
patch('icons',s=>s.replace("'Smoke','Coal','Fireball','Flame'","'Potion','Dew','Regen','Ivy'"))
patch('board',s=>s.replace(".composite(overlays).png().toFile('pack/Portraits/'+e+'.png')",".composite(overlays).png().toBuffer().then(b=>sharp(b).extract({left:0,top:0,width:880,height:670}).toFile('pack/Portraits/'+e+'.png'))").replaceAll("Smile","Startled").replaceAll("Coal toss","Dew strike").replaceAll("Double damage","Regen").replace("'Attack','Regen','Hit','Cheer'","'Prepare','Attack','Regen','Hit'").replace("'Dew strike','Regen','Hit reaction','Cheer'","'Windup','Dew strike','Regen','Hit reaction'").replace("FURNACE CREW","SUPPORT").replace('1028,188','1048,188').replace("70,266,140","66,253,125").replaceAll("#faead4","#e4ebd9").replace("#aa4226","#48663a").replace("left:l.left-316,top:l.top+46","left:l.left-280,top:l.top-30").replace("width:800,height:800","width:880,height:900").replace("const fire=await loadImage('pack/Spells/Fireball.png'),coal=await loadImage('pack/Spells/Coal.png')","const dew=await loadImage('pack/Spells/Dew.png')").replace('ct.drawImage(coal,325+33*(index-7),198-10*Math.sin((index-7)*.8),80,36)','ct.drawImage(dew,294+36*(index-7),193-10*Math.sin((index-7)*.8),122,38)').replace(/if\(j===2&&index.+/,''))

