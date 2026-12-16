const fs=require('fs'),root=process.argv[2]+'/'
const replace=(s,from,to)=>{if(!s.includes(from))throw Error('Review '+from);return s.replace(from,to)}
const read=f=>fs.readFileSync(root+f+'.luau','utf8')
let b=read('BattleUI.client'),s=read('PyreShowcase')
b=replace(b,'(cards[source].art == Art or cards[source].art == Tracker or ((', '(cards[source].art == Art or cards[source].art == Tracker or cards[source].art == Stoker or ((')
b=replace(b,'or cards[source].art == Tracker then cards[source].art.impact(move)','or cards[source].art == Tracker or cards[source].art == Stoker then cards[source].art.impact(move)')
s=replace(s,'if guardian and (clip == "Taunt"',`if furnace and (clip == "Attack" or clip == "Empowered") then
				Stoker.cast(stage,stage,stage,clip,1)
			end
			if guardian and (clip == "Taunt"`)
let a=read('StokerArt/init').replace('x=383,y=233,size=670','x=412,y=215,size=614').replace('Attack = 0.67, Empowered = 0.86, Hit = 0.4','Attack = 0.72, Empowered = 0.88, Hit = 0.48')
a=replace(a,'local previous, blendTime','local showingThrow = false\n\tlocal previous, blendTime')
a=replace(a,'local nextPose = following[i] or pose','local nextPose = following[i] or pose\n\t\t\tif view.Name == "Arm-cast" then showingThrow = pose[1] == "Throw" end')
a=replace(a,'if weight < 1 and from then','if weight < 1 and from and (view.Name ~= "Arm-cast" or from[4] == showingThrow) then')
a=replace(a,'view.Position.Y.Scale*1440, view.Rotation}', 'view.Position.Y.Scale*1440, view.Rotation, showingThrow, view.Size.X.Scale*1440, view.Size.Y.Scale*1440}')
a=replace(a,'angle = interpolate(from[3],angle,weight)','angle = interpolate(from[3],angle,weight)\n\t\t\t\twidth = interpolate(from[5],width,weight)\n\t\t\t\theight = interpolate(from[6],height,weight)')
a=replace(a,'function Art.cast(field,src,dest,move,speed)',`local releases = { Attack = seconds.Attack*7/16, Empowered = seconds.Empowered*8/16 }
local travel = .2
function Art.impact(move)
	return (releases[move] or releases.Attack) + travel
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end`)
a=a.replace(/local cue = if powered then seconds.Empowered.*\r?\n\s*local travel = .2/,'local cue = releases[move] or releases.Attack')
a=replace(a,'local v = Art.icon(field,if powered then 2 else 1)',`if field == src and src == dest then
			local extent = field.AbsoluteSize
			finish = Vector2.new(extent.X*.96,start.Y-extent.Y*(if powered then .20 else .04))
			size = math.min(size, extent.Y*(if powered then .26 else .18))
		end
		local v = Art.icon(field,if powered then 2 else 1)
		v.Position = UDim2.fromOffset(start.X,start.Y)`)
for(let name of fs.readdirSync(root+'StokerArt')){
if(!fs.readFileSync('original/StokerArt/'+name).equals(fs.readFileSync(root+'StokerArt/'+name)))throw Error('Review concurrent edit')
if(!fs.existsSync('StokerArt/'+name))throw Error('Review unused modules')
}
for(let file of ['BattleUI.client.luau','PyreShowcase.luau'])fs.copyFileSync(root+file,'original/'+file)
fs.writeFileSync('StokerArt/init.luau',a)
fs.cpSync('StokerArt',root+'StokerArt',{recursive:true})
fs.writeFileSync(root+'BattleUI.client.luau',b);fs.writeFileSync(root+'PyreShowcase.luau',s)

