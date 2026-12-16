const fs=require('fs'),root=process.argv[2],{execFileSync}=require('child_process')
function run(code){
fs.writeFileSync('work/trTest.json',JSON.stringify({studio_id:'f274c21c-b326-4607-9c1c-c9394acc2f49',datamodel_type:'Client',code}))
let out=execFileSync(process.execPath,['work/studioCall.js','execute_luau','work/trTest.json'],{encoding:'utf8'}).trim()
console.log(out.slice(0,400))
if(!out.includes('TR_OK'))throw Error('Studio test failed')
}
for(const file of ['HubUI.client','BattleUI.client']){
run('local m=Instance.new("ModuleScript",game.ReplicatedStorage) m.Source=[====[if true then return true end\n'+fs.readFileSync(root+'/'+file+'.luau','utf8')+']====] local ok,r=pcall(require,m) m:Destroy() assert(ok,tostring(r)) return "TR_OK '+file+'"')
}
