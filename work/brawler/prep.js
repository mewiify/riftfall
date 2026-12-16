const fs=require('fs')
function patch(name,run){let file=name+'.js',s=fs.readFileSync('../herbalist/pack/Build/'+file,'utf8').replaceAll('Herbalist','Brawler')
fs.writeFileSync(file,run(s))}
patch('build',s=>s.replace(/await cut\('head'[\s\S]*?let layers=/,"await cut('head',['Cast','Hit','Blink','Head'])\nawait cut('body',['Costume','Leg-right','Leg-left','Shoulder-left','Shoulder-right'])\nawait cut('arms',['Punch','Forearm','SlamFist','Upper','Raise','Arm-far'])\nawait cut('cloth',['Cape','Smile','Plume'])\nfs.copyFileSync('pack/Concepts/Brawler-v1.png','pack/Poses/Idle.png')\n"+`for(let sheet of ['poses','fx']){
const names=sheet==='poses'?['Attack','Fury','Slam','Hit']:['Sweep','Halo','Rupture','Knuckle']
for(let [i,n] of names.entries()){
const b=await sharp('src/'+sheet+'.png').extract({left:i%2*768,top:i>1?505:0,width:768,height:i>1?519:505}).png().toBuffer()
await sharp(b).trim({threshold:15}).toFile('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+n+'.png')
}}
let layers=`).replace(/await part\('Cape'[\s\S]*?const head=/,"await part('Cape',617,271,532,410,48,'Costume',0,705)\nawait part('Leg-left',251,476,967,153,66,'root',0,370)\nawait part('Leg-right',248,862,967,88,62,'root',0,370)\nawait part('Arm-far',214,927,643,53,68,'Costume',0,393)\nawait part('Shoulder-right',188,877,580,87,86,'Costume',0,178)\nawait part('Costume',558,537,492,263,414,'root',0,658)\nawait part('Upper',166,517,605,83,60,'Costume',0,233)\nawait part('Shoulder-left',286,450,514,150,151,'Upper',0,243)\nawait part('Plume',405,424,51,370,158,'Head',0,456)\nawait part('Head',429,607,183,199,344,'Costume',0,374)\nawait part('Forearm',216,456,721,108,86,'Upper',0,298)\nconst arm=rig.layers.find(p=>p.name==='Forearm')\narm.swaps={};arm.pivots={}\nfor(let [n,w,h,x,y] of [['Punch',447,248,88,123],['Raise',192,365,83,298],['SlamFist',246,490,106,76]]){\narm.swaps[n]='Parts/'+n+'.png';arm.pivots[n]=[x,y]\nawait sharp(parts[n]).resize(w,h,{fit:'fill'}).toFile(dir+arm.swaps[n])\n}\n"+'const head=').replace("'Startled'","'Smile'").replace(/rig.effects=.+/,"rig.effects={Sweep:'../Spells/Sweep.png',Halo:'../Spells/Halo.png',Rupture:'../Spells/Rupture.png'}"))
patch('animate',s=>s.replace(/const pulse[\s\S]*?let info=/,"const pulse=(a,b,c,d)=>ease((f-a)/(b-a))-ease((f-c)/(d-c))\nconst idle=mode==='Idle',act=mode==='Attack',fury=mode==='Fury',slam=mode==='Slam',t=f*pi/8\nconst rock=idle?sin(t):0,hit=mode==='Hit'?pulse(0,2,3,12):0\nconst wind=act?pulse(0,4,4,7):fury?pulse(0,4,5,8):slam?pulse(0,4.2,5,8):0\nconst drive=act?pulse(4,7,7.4,14.7):0,cry=fury?pulse(4,8,9.4,15.8):0,drop=slam?pulse(5,8,9.3,15.8):0\nconst push=drive+cry+drop,lean=-9*wind+16*drive-6*cry+23*drop-12*hit\nconst lift=slam?wind:0,elbow=4*rock+29*wind-103*drive+28*cry-54*drop-23*hit\nconst fist=(act&&f>=5.4&&f<10.7)?'Punch':(fury&&f>=4.5&&f<12.4)||(slam&&f>=2.3&&f<6.3)?'Raise':(slam&&f>=6.3&&f<12.5)?'SlamFist':'Forearm'\nconst wrist=fist==='Punch'?-6-19*(1-drive):fist==='Raise'?-28-24*lift:fist==='SlamFist'?-7*drop:lean+.45*elbow-27*wind+9*hit\nconst m={\nroot:[0,0,0],\nCostume:[-35*wind+83*drive-18*cry+66*drop-40*hit,21*wind+39*drive-14*cry+169*drop+19*hit,lean],\nHead:[0,0,1.1*rock+4*wind-8*drive-9*cry+2*drop-6*hit],\nPlume:[0,0,3*rock-10*wind+17*drive+10*cry+17*drop-13*hit],\nCape:[0,0,2.2*rock-1*wind+10*drive+11*cry+8*drop+1*hit],\n'Arm-far':[0,0,-1.8*rock-20*wind-37*drive-39*cry-44*drop+18*hit],\n'Shoulder-right':[0,0,-4*wind-8*push+4*hit],\nUpper:[0,0,elbow],\n'Shoulder-left':[0,0,-.85*elbow],\nForearm:[0,0,wrist-lean-elbow],\n'Leg-left':[0,0,0],'Leg-right':[0,0,0]\n}\nlet face='Head'\nif(idle&&f>=11&&f<12.3)face='Blink'\nif(cry>.19||drive>.66||lift>.78)face='Cast'\nif(hit>.22)face='Hit'\nfunction apply(name){\nlet p=P[name];if(p)apply(p.parent)\nconst [x,y,a]=m[name],[cx,cy]=p?p.canvasPivot:[720,1336]\nctx.translate(cx+x,cy+y);ctx.rotate(a*D);ctx.translate(-cx,-cy)\n}\nconst scale=.826;ctx.translate(720,796);ctx.scale(scale,scale);ctx.translate(-720,-720)\nfunction effect(n,x,y,w,h,r,k){ctx.save();ctx.translate(x,y);ctx.rotate(r*D);ctx.drawImage(art[n],-w*k/2,-h*k/2,w*k,h*k);ctx.restore()}\neffect('Halo',745,672,1220,1210,f*15,cry)\neffect('Sweep',757,807,1230,1000,-19+17*(f-7),act?pulse(4.8,7,7.2,10.9):0)\nfor(let part of rig.layers){\nctx.save()\nlet n=part.name\napply(n)\nif(n==='Forearm'&&fist!==n){\n const [x,y]=part.pivots[fist]\n ctx.drawImage(art[fist],part.canvasPivot[0]-x,part.canvasPivot[1]-y)\n}else ctx.drawImage(art[n==='Head'?face:n],part.left,part.top)\nctx.restore()\n}\n\nconst boom=slam?pulse(7.3,8.3,9.7,13):0\neffect('Rupture',785,1360-215*boom,1170,430,0,boom)\nreturn c.toBuffer('image/png')\n}\nasync function main(){\nfor(let p of rig.layers){\nart[p.name]=await loadImage('pack/Rig/'+p.file)\nfor(let [name,file] of Object.entries(p.swaps||{}))art[name]=await loadImage('pack/Rig/'+file)\n}\nfor(let n of ['Halo','Sweep','Rupture'])art[n]=await loadImage('pack/Spells/'+n+'.png')\nconst modes={Idle:150,Attack:45,Fury:50,Slam:55,Hit:30}\n"+'let info=').replace("mode==='Regen'?9","(mode==='Fury'||mode==='Slam')?9").replace("height:1024,channels","height:1280,channels"))
patch('icons',s=>s.replace("'Potion','Dew','Regen','Ivy'","'Knuckle','Sweep','Halo','Rupture'"))
patch('bakeRig',s=>s.replaceAll('960','1024').replace(/art.Throw=[\s\S]*?function scene/, `for(let [n,f] of Object.entries(P.Forearm.swaps)){
let path='pack/Rig/'+f,buf=fs.readFileSync(path)
art[n]={name:n,width:buf.readUInt32BE(16),height:buf.readUInt32BE(20),file:path}
}
for(let [n,f] of Object.entries(rig.effects))art[n]={name:n,width:460,height:350,file:'pack/Rig/'+f}
function scene`).replace("'Regen'","'Fury','Slam'"))
patch('board',s=>s.replaceAll('Startled','Smile').replaceAll('#48663a','#934334').replaceAll('#e4ebd9','#f4ded2').replace('SUPPORT','FRONTLINE').replace("'Hair-back','Costume','Head','Hair-front'","'Shoulder-right','Costume','Shoulder-left','Head','Plume'").replace("left:l.left-280","left:l.left-319").replace("'Prepare','Attack','Regen','Hit'","'Attack','Fury','Slam','Hit'").replace("'Windup','Dew strike','Regen','Hit reaction'","'Punch','Fury','Ground slam','Hit reaction'").replace("'Idle','Attack','Regen','Hit'","'Idle','Attack','Fury','Slam','Hit'").split("const dew=")[0]+String.raw`
for(let i=0;i<48;i++){
const c=createCanvas(1200,870),ct=c.getContext('2d')
ct.fillStyle='#37202b';ct.fillRect(0,0,1200,870)
ct.fillStyle='#e9bc83';ct.textAlign='center';ct.font='18px Sans';ct.letterSpacing='4px';ct.fillText('RIFTFALL',200,133)
ct.letterSpacing='0px';ct.font='64px Display';ct.fillStyle='#fff5e6';ct.fillText('Brawler',200,222)
ct.fillStyle='#d99b70';ct.fillRect(103,256,194,2);ct.font='24px Italic';ct.fillText('Common   /   Frontline',200,313)
for(let j=0;j<5;j++){
const index=Math.floor((i*50-[0,390,625,850,1150][j])/manifest.clips[clips[j]].frameMs)
ct.save();ct.translate((j+1)%3*400,Math.floor((j+1)/3)*435)
ct.beginPath();ct.rect(0,0,400,435);ct.clip()
ct.fillStyle=j%2?'#f4ded2':'#fffaf1';ct.fillRect(0,0,400,435)
ct.drawImage(sprites[j][index>=0&&index<16?index:0],-12,-25,424,424)
ct.textAlign='center';ct.fillStyle=ink;ct.font='25px Italic';ct.fillText(['Idle','Punch','Fury','Ground slam','Hit reaction'][j],200,406);ct.restore()
}
frames.push(c.getContext('2d').getImageData(0,0,1200,870).data)
}
await sharp(Buffer.concat(frames.map(x=>Buffer.from(x.buffer))),{raw:{width:1200,height:870*48,pageHeight:870,channels:4}}).webp({quality:90,loop:0,effort:2,delay:Array(48).fill(50)}).toFile('pack/Brawler-v1-Motion.webp')
}
run().catch(e=>{console.error(e);process.exit(1)})
`)
