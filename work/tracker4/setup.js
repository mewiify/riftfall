const fs=require('fs')
function patch(name,fn){
 let f=name+'.js',s=fs.readFileSync('../stoker41/pack/Build/'+f,'utf8').replaceAll('Stoker','Tracker')
 fs.writeFileSync(f,fn(s))
}
patch("board",s=>s.replaceAll('#f4ded2','#e2e7d6').replaceAll('#934334','#5c663d').replaceAll('#37202b','#2c2235').replaceAll('#e9bc83','#d4ebb1').replaceAll('#d99b70','#b7cf90').replaceAll('Common','Rare').replace('66,253,125','66,253,137').replace("'Costume','Head','Back','Hair','Sleeve'","'Costume','Head','Back','Hair','Far'").replace('width:880,height:1220','width:880,height:1300').replace('height:670','height:702').replace("'Attack','Forge','Empowered','Hit'","'Attack','Charge','Ability','Hit'").replace("'Hammer sweep','Forge','Eruption'","'Poison sweep','Charge','Volley'").replace("'Idle','Attack','Forge','Empowered','Hit'","'Idle','Attack','Ability','Hit'").replace(/const c=createCanvas\(1200,870\)[\s\S]*?frames.push/, `
const c=createCanvas(980,1070),ct=c.getContext('2d')
ct.fillStyle='#2c2235';ct.fillRect(0,0,980,1070)
ct.fillStyle='#d3e9a3';ct.font='19px Sans';ct.letterSpacing='4px';ct.fillText('RIFTFALL',45,54)
ct.letterSpacing='0px';ct.font='46px Display';ct.fillStyle='#fff5e6';ct.textAlign='center';ct.fillText('Tracker',490,59)
ct.textAlign='right';ct.fillStyle='#d3e9a3';ct.font='21px Italic';ct.fillText('Rare   /   Back row',934,54)
for(let j=0;j<4;j++){
const index=Math.floor((i*50-[0,310,675,1320][j])/manifest.clips[clips[j]].frameMs)
ct.save();ct.translate(j%2*490,90+Math.floor(j/2)*490)
ct.beginPath();ct.rect(0,0,490,490);ct.clip()
ct.fillStyle=(j===1||j===2)?'#e2e7d6':'#fffaf1';ct.fillRect(0,0,490,490)
ct.drawImage(sprites[j][index>=0&&index<16?index:0],-5,-23,500,500)
ct.textAlign='center';ct.fillStyle=ink;ct.font='29px Italic';ct.fillText(['Idle','Poison sweep','Volley','Hit reaction'][j],245,463);ct.restore()
}
frames.push`).replaceAll('1200,870','980,1070').replace('width:1200,height:870*48,pageHeight:870','width:980,height:1070*48,pageHeight:1070'))
patch("icons",s=>s.replace("'Spiral','Sweep','Burst','Flame'","'Impact','Vial','Poison','Projectile'"))
patch("bakeRig",s=>s.replace("['Idle','Attack','Forge','Empowered','Hit']","['Idle','Attack','Ability','Hit']").replace("Object.entries(P.Head.swaps)","Object.entries(P.Head.swaps)").replace('for(let [n,f] of Object.entries(rig.effects))',`for(let p of rig.layers)if(p.pivots)for(let [name,f] of Object.entries(p.swaps)){
 let file='pack/Rig/'+f,b=fs.readFileSync(file)
 art[name]={name,file,width:b.readUInt32BE(16),height:b.readUInt32BE(20)}
}
for(let [n,f] of Object.entries(rig.effects))`).replace('width:600,height:Math.round(600*','width:n==="Vial"?180:500,height:Math.round((n==="Vial"?180:500)*'))

patch('build',s=>s.replace("if(sheet==='faces') a.sort","if(sheet==='faces') a.splice(4);if(sheet==='faces') a.sort").replace(/await cut\('hair'[\s\S]*?let layers=/,"await cut('hair',['Back','Hair','Head'])\nawait cut('faces',['Smile','Blink','Cast','Hit'])\nawait cut('body',['Costume','Leg-right','Leg-left'])\nawait cut('arms',['Palm','CastArm','Lift','Far'])\nawait cut('coat',['Lining','Coat-left','Coat-right','Orb'])\nfs.copyFileSync('pack/Concepts/Tracker-v4.png','pack/Poses/Idle.png')\nfor(let sheet of ['poses','fx','icons']){\nconst names=sheet==='poses'?['Attack','Ability','Charge','Hit']:sheet==='fx'?['Sweep','Fountain','Ring','Impact']:['Drop','Vial','Poison','Projectile']\nfor(let [i,n] of names.entries()){\nconst mid=sheet==='icons'?550:768,row=sheet==='icons'?650:sheet==='poses'?478:458\nconst left=i%2*mid,top=i>1?row:0\nconst b=await sharp('src/'+sheet+'.png').extract({left,top,width:i%2?(sheet==='icons'?1263:1536)-left:mid,height:i>1?(sheet==='icons'?1246:1024)-top:row}).png().toBuffer()\nconst p=PNG.sync.read(b)\nfor(let j=0;j<p.data.length;j+=4){\nlet [r,g,b,a]=p.data.subarray(j,j+4)\nif(sheet==='fx')p.data[j+3]=Math.max(0,Math.min(255,(a-178)*4))\nif(a<24)p.data[j+3]=0\n}\nawait sharp(PNG.sync.write(p)).trim({threshold:15}).toFile('pack/'+(sheet==='poses'?'Poses':'Spells')+'/'+n+'.png')\n}}\nlet layers=").replace(/await part\('Furnace'[\s\S]*?const head=/,"await part('Lining',769,347,820,413,36,'Costume',0,307)\nawait part('Leg-left',295,445,920,226,56,'root',0,417)\nawait part('Leg-right',212,790,923,74,52,'root',0,413)\nawait part('Back',668,430,146,356,412,'Head',0,612)\nawait part('Costume',333,607,537,166,308,'root',0,458)\nawait part('Coat-left',381,329,770,341,57,'Costume',0,397)\nawait part('Coat-right',310,864,776,46,57,'Costume',0,398)\nawait part('Head',436,558,199,228,359,'Costume',0,385)\nawait part('Hair',672,439,29,347,529,'Head',0,538)\nawait part('Far',218,823,606,51,53,'Costume',0,327)\nawait part('Orb',275,282,409,145,275,'Palm',0,389)\nawait part('Palm',384,338,589,334,65,'Costume',0,226)\nconst far=rig.layers.find(p=>p.name==='Far')\nfar.swaps={};far.pivots={}\nfor(const [n,w,h,x,y] of [['CastArm',414,168,56,77],['Lift',354,248,45,93]]){\n far.swaps[n]='Parts/'+n+'.png';far.pivots[n]=[x,y]\n await sharp(parts[n]).resize(w,h,{fit:'fill'}).toFile(dir+far.swaps[n])\n}\nconst near=rig.layers.find(p=>p.name==='Palm')\nnear.swaps={Throw:'Parts/Throw.png'};near.pivots={Throw:[360,77]}\nawait sharp(parts.CastArm).flop().resize(414,168,{fit:'fill'}).toFile(dir+near.swaps.Throw)\nconst head=").replace(/rig.effects=.*/,"rig.effects={Sweep:'../Spells/Sweep.png',Fountain:'../Spells/Fountain.png',Ring:'../Spells/Ring.png',Vial:'../Spells/Vial.png'}"))
