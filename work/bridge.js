const {spawn}=require('child_process'),fs=require('fs')
const child=spawn(process.env.USERPROFILE+'\\AppData\\Local\\Roblox\\Versions\\version-1c723b482cbb4ba4\\StudioMCP.exe',[],{windowsHide:true,stdio:['pipe','pipe','pipe']})
let next=2
const send=(method,params,id)=>child.stdin.write(JSON.stringify({jsonrpc:'2.0',id,method,params})+'\n')
const call=(name,params)=>send('tools/call',{name,arguments:params},next++)
require('readline').createInterface({input:child.stdout}).on('line',line=>{
let packet;try{packet=JSON.parse(line)}catch{return}
if(packet.id===1){send('notifications/initialized',{});setTimeout(()=>call('list_roblox_studios',{}),2800)}
else if(packet.id){for(const c of packet.result?.content||[]){if(c.type==='image'){fs.writeFileSync('work/studioCapture.png',Buffer.from(c.data,'base64'));console.log('image saved')}else console.log(c.text?.slice(-5000))}if(packet.error)console.error(packet.error);console.log('DONE',packet.id)}
})
require('readline').createInterface({input:process.stdin}).on('line',line=>{
if(line.trim()==='end'){child.stdin.end();child.kill();process.exit()}
try{let {name,params}=JSON.parse(fs.readFileSync('work/tool.json','utf8').replace(/^\uFEFF/,''));call(name,params)}catch(e){console.log(e.message)}
})
send('initialize',{protocolVersion:'2025-03-26',capabilities:{},clientInfo:{name:'Codex',version:'1.0'}},1)
