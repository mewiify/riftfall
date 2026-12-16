const fs=require('fs'),root=process.argv[2],{execFileSync}=require('child_process')
function run(code){
fs.writeFileSync('work/trTest.json',JSON.stringify({studio_id:'f274c21c-b326-4607-9c1c-c9394acc2f49',datamodel_type:'Client',code}))
let out=execFileSync(process.execPath,['work/studioCall.js','execute_luau','work/trTest.json'],{encoding:'utf8'}).trim()
console.log(out.slice(0,400))
if(!out.includes('TR_OK'))throw Error('Studio test failed')
}
const pre='local parent=game.ReplicatedStorage local f=parent:FindFirstChild("TrackerLocalReview") '
run(pre+'if f then f:Destroy() end f=Instance.new("Folder",parent) f.Name="TrackerLocalReview" return "TR_OK"')
function mod(path,name,target='f'){
run(pre+'local m=Instance.new("ModuleScript") m.Name="'+name+'" m.Source=[====['+fs.readFileSync(root+'/'+path+'.luau','utf8')+']====] m.Parent='+target+' return "TR_OK "..m.Name')
}
mod('TrackerArt/init','TrackerArt')
for(let file of fs.readdirSync(root+'/TrackerArt'))if(file!='init.luau')mod('TrackerArt/'+file.slice(0,-5),file.slice(0,-5),'f.TrackerArt')
mod('PyreShowcase','Showcase')
run(pre+`local c=game.StarterPlayer.StarterPlayerScripts.Client
for _,name in {"UIKit","Keywords","PyreArt"} do c[name]:Clone().Parent=f end
local a=require(f.TrackerArt) assert(a.ready)
local frame=Instance.new("Frame",f) local icon=a.icon(frame,0) assert(icon.Hood and icon.Head) icon:Destroy()
local actor=a.actor(frame,1)
for _,clip in {"Idle","Attack","Ability","Hit"} do
 actor.play(clip,1) task.wait(.23)
 assert(frame.Tracker.Hood and frame.Tracker.Head and frame.Tracker.Cape and frame.Tracker.Fingers and #frame.Tracker:GetChildren()==13) assert(frame.Tracker.Head.ImageRectSize.X>0) assert(frame.Tracker.Fingers.ZIndex > frame.Tracker.Flute.ZIndex and frame.Tracker.Flute.ZIndex > frame.Tracker["Arm-grip"].ZIndex)
end
for _,move in {"Attack","Volley"} do a.cast(frame,frame,frame,move,1) task.wait(if move=="Volley" then .63 else .36) assert(frame:FindFirstChild("TrackerVisual")) task.wait(.55) assert(not frame:FindFirstChild("TrackerVisual")) end
local show=require(f.Showcase)
local pane=show(frame,require(parent.Shared.Combat.HeroData).Tracker)
assert(pane:FindFirstChild("Volley",true))
frame:Destroy() return "TR_OK effects, preview and actor"`)


