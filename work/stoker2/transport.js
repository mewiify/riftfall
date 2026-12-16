const fs=require('fs')
let tc=fs.readFileSync('../stoker3Test.js','utf8')
let data=tc.slice(tc.indexOf('const pre=')).replace('if f then f:Destroy() end','assert(not f)')
let launch=fs.readFileSync('../stokerCall.js','utf8').split('const args=')[0]
fs.writeFileSync('../stokerBatch.js',launch+`
const root=process.argv[2],jobs=[]
function run(code){jobs.push(code)}
`+data+`
const send=(method,params,id)=>child.stdin.write(JSON.stringify({jsonrpc:'2.0',id,method,params})+'\\n')
let i=0,attempt=0
function next(){
 if(i===jobs.length){console.log("FINISHED");child.stdin.end();child.kill();return}
 send('tools/call',{name:'execute_luau',arguments:{studio_id:'f274c21c-b326-4607-9c1c-c9394acc2f49',datamodel_type:'Client',code:jobs[i]}},i+2)
}
let timeout=setTimeout(()=>child.kill(),65000);timeout.unref()
require('readline').createInterface({input:child.stdout}).on('line',line=>{
 let p;try{p=JSON.parse(line)}catch{return}
 if(p.id===1){send('notifications/initialized',{});setTimeout(next,700);return}
 if(p.id!==i+2)return
 let out=p.result?.content?.[0]?.text||JSON.stringify(p.error)||"no response"
 if(out.includes("No Roblox Studio instances") && attempt++<12){setTimeout(next,600);return}
 console.log(i,out.slice(0,240))
 if(!out.includes('TR_OK')){child.kill();process.exitCode=1;return}
 i++;next()
})
send('initialize',{protocolVersion:'2025-03-26',capabilities:{},clientInfo:{name:'Codex',version:'1.0'}},1)
`)
