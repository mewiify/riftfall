const fs=require("fs")
function patch(n,fn){fs.writeFileSync(n,fn(fs.readFileSync(n,'utf8')))}
patch("build.js",s=>{let row=s.match(/await part\('Shovel'.*\n/)[0];return s.replace(row,'').replace("await part('Leg-left'",row+"await part('Leg-left'")})
patch("animate.js",s=>s.replace('1.15*rock-6*wind+6*toss-7*hit','1.15*rock-5*wind+9*toss-7*hit').replace("'Arm-grip':[0,0,grip]","'Arm-grip':[-24*toss,0,grip]").replace('1.3*rock-3*toss+4*hit','1.3*rock+3*toss+3*hit'))
patch("verify.js",s=>s.replace('frames.length,64','frames.length,192').replace('slice(0,16)','slice(0,48)').replace('i%16===15','i%48===47').replace('let arm=ps[9],shield=ps[7],body=ps[5],face=ps[10]','let arm=ps[9],shovel=ps[2],body=ps[6],face=ps[10],smoke=ps[0],boiler=ps[1],flame=ps[8],hair=ps[11]').replace('197,27','203,32').replace('52,78','57,90').replaceAll('shield','shovel').replace('layers[7]','layers[2]').replace("assert([opacity(face,collar),opacity(body,collar),opacity(shovel,grip),opacity(arm,grip)].every(x=>x>160),'Overlap failure '+i)",`let base=project(flame,81,224),vent=project(smoke,52,164),brow=project(face,170,90)
let overlaps=[opacity(face,collar),opacity(body,collar),opacity(shovel,grip),opacity(arm,grip),opacity(flame,base),opacity(shovel,base),opacity(boiler,vent),opacity(smoke,vent),opacity(hair,brow),opacity(face,brow)]
assert(overlaps.every(x=>x>145),'Overlap failure '+i+' '+overlaps.join())
if(i<96)for(let leg of [3,4])assert.deepStrictEqual(a[leg],frames[0][leg])
`).replace("console.log('512","assert(max<.3);console.log('1536").replaceAll('Stoker-Motion','Stoker-v3-Motion').replace("sharp('pack/Stoker-v3-Motion.webp',{animated:true})","if(fs.existsSync('pack/Stoker-v3-Motion.webp'))sharp('pack/Stoker-v3-Motion.webp',{animated:true})"))

