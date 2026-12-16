const fs=require('fs'),root=process.argv[2],{execFileSync}=require('child_process')
function run(code){
fs.writeFileSync('work/trTest.json',JSON.stringify({studio_id:'f274c21c-b326-4607-9c1c-c9394acc2f49',datamodel_type:'Client',code}))
let out=execFileSync(process.execPath,['work/stokerCall.js','execute_luau','work/trTest.json'],{encoding:'utf8'}).trim()
console.log(out.slice(0,400))
if(!out.includes('TR_OK'))throw Error('Studio test failed')
}
const pre='local parent=game.ReplicatedStorage local f=parent:FindFirstChild("TrackerLocalReview") '
run(pre+'assert(not f) f=Instance.new("Folder",parent) game.Debris:AddItem(f,300) f.Name="TrackerLocalReview" return "TR_OK"')
function mod(path,name,target='f'){
run(pre+'local m=Instance.new("ModuleScript") m.Name="'+name+'" m.Source=[====['+fs.readFileSync(root+'/'+path+'.luau','utf8')+']====] m.Parent='+target+' return "TR_OK "..m.Name')
}
mod('StokerArt/init','StokerArt')
for(let file of fs.readdirSync(root+'/StokerArt'))if(file!='init.luau')mod('StokerArt/'+file.slice(0,-5),file.slice(0,-5),'f.StokerArt')
mod('PyreShowcase','Showcase')
run(pre+`local c=game.StarterPlayer.StarterPlayerScripts.Client
for _,name in {"InterfaceArt","UIKit","Keywords","PyreArt","TrackerArt","GuardArt","WardenArt"} do local m=Instance.new("ModuleScript",f) m.Name=name m.Source="return require(game.Players.LocalPlayer.PlayerScripts.Client."..name..")" end
local a=require(f.StokerArt) assert(a.ready)
local frame=Instance.new("Frame",f)
local icon=a.icon(frame,0) assert(icon["Hair-front"] and icon.Head) icon:Destroy()
local actor=a.actor(frame,1)
for _,clip in {"Idle","Attack","Empowered","Hit"} do
 actor.play(clip,1) task.wait(.41)
 assert(frame.Stoker.Shovel and frame.Stoker.Smoke and #frame.Stoker:GetChildren()==13)
 assert(frame.Stoker.Head.ImageRectSize.X>0)
end
for _,move in {"Attack","Empowered"} do
 local delay=a.cast(frame,frame,frame,move,1)
 task.wait(delay-.09) assert(frame:FindFirstChild("StokerVisual")) task.wait(.49) assert(not frame:FindFirstChild("StokerVisual"))
end
local show=require(f.Showcase)
local pane=show(frame,require(parent.Shared.Combat.HeroData).Stoker)
assert(pane:FindFirstChild("Empowered",true))
frame:Destroy() return "TR_OK effects, preview and actor"`)


