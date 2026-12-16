const fs=require('fs'),root=process.argv[2],{execFileSync}=require('child_process')
function run(code){
fs.writeFileSync('work/trTest.json',JSON.stringify({studio_id:'f274c21c-b326-4607-9c1c-c9394acc2f49',datamodel_type:'Client',code}))
let out=execFileSync(process.execPath,['work/studioCall.js','execute_luau','work/trTest.json'],{encoding:'utf8'}).trim()
console.log(out.slice(0,400))
if(!out.includes('TR_OK'))throw Error('Studio test failed')
}
const pre='local parent=game.ReplicatedStorage local f=parent:FindFirstChild("WardenIdleCheck") '
run(pre+'if f then f:Destroy() end f=Instance.new("Folder",parent) f.Name="WardenIdleCheck" return "TR_OK"')
function mod(path,name,target='f'){
run(pre+'local m=Instance.new("ModuleScript") m.Name="'+name+'" m.Source=[====['+fs.readFileSync(root+'/'+path+'.luau','utf8')+']====] m.Parent='+target+' return "TR_OK "..m.Name')
}


mod('WardenArt/init','WardenArt')
for(let file of fs.readdirSync(root+'/WardenArt'))if(file!='init.luau')mod('WardenArt/'+file.slice(0,-5),file.slice(0,-5),'f.WardenArt')
run(pre+`local a=require(f.WardenArt) assert(a.ready)
local gui=Instance.new("ScreenGui",game.Players.LocalPlayer.PlayerGui)
game.Debris:AddItem(gui,9)
local frames={}
for _,size in {115,440} do
 local parent=Instance.new("Frame",gui)
 parent.Position=UDim2.fromOffset(-1500,-1500)
 parent.Size=UDim2.fromOffset(size,size)
 local actor=a.actor(parent,1)
 table.insert(frames,parent.Warden)
end
task.wait(.08)
local t=os.clock() local n=0 local max=0 local angles={}
for i,stage in frames do angles[i]=stage.Costume.AbsolutePosition end
local last=frames[1].Head.ImageRectOffset local changes=0
while os.clock()-t<5 do
 game:GetService("RunService").PreRender:Wait()
 n+=1
 for i,stage in frames do
  max=math.max(max,(stage.Costume.AbsolutePosition-angles[i]).Magnitude)
  assert(stage.Costume.Rotation==0)
 end
 local r=frames[1].Head.ImageRectOffset
 if last~=r then changes+=1 last=r end
end
gui:Destroy() f:Destroy()
return "TR_OK "..n.." frames, drift "..max.." px, expression changes "..changes`)
