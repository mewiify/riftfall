const {spawn}=require('child_process'),fs=require('fs')
const child=spawn(process.env.USERPROFILE+'\\AppData\\Local\\Roblox\\Versions\\version-1c723b482cbb4ba4\\StudioMCP.exe',[],{windowsHide:true,stdio:['pipe','pipe','pipe']})
const args=process.argv.slice(2),name=args[0]||'list_roblox_studios'
let params=args[1]?JSON.parse(fs.readFileSync(args[1],'utf8').replace(/^\uFEFF/,'')):{}
const send=(method,params,id)=>child.stdin.write(JSON.stringify({jsonrpc:'2.0',id,method,params})+'\n')
let done=false
const timeout=setTimeout(()=>{console.error('Timed out');child.kill()},17000)
require('readline').createInterface({input:child.stdout}).on('line',line=>{
let packet;try{packet=JSON.parse(line)}catch{return}
if(packet.id===1){send('notifications/initialized',{});send('tools/list',{},2)}
if(packet.id===2){console.log(JSON.stringify(packet.result.tools.filter(x=>/capture|screenshot/.test(x.name)))) ;for(const c of packet.result?.content||[]){if(c.type==='image')fs.writeFileSync('work/studioCapture.png',Buffer.from(c.data,'base64'));else console.log(c.text?.slice(0,5500))}if(packet.error)console.error(packet.error);clearTimeout(timeout);child.stdin.end();setTimeout(()=>child.kill(),300).unref()}
})
child.on('exit',()=>clearTimeout(timeout))
send('initialize',{protocolVersion:'2025-03-26',capabilities:{},clientInfo:{name:'Codex',version:'1.0'}},1)

