const fs=require('fs'),root=process.argv[2]+'/',read=n=>fs.readFileSync(root+n+'.luau','utf8')
let art=read('TrackerArt/init').split('function Art.cast')[0].replaceAll('Tracker','Warden').replace('x=355,y=218,size=696','x=365,y=204,size=710').replace(/local PORTRAIT_LAYERS = .*/,'local PORTRAIT_LAYERS = {Hair=true, Head=true, Helmet=true, Costume=true, ["Arm-fist"]=true, ["Arm-shield"]=true}').replace('head, hood and capelet','head, helmet and armor').replace('1 Volley, 2 splash, 3 projectile, 7 Mark','1 Taunt, 2 Bulwark, 3 impact').replace('if number == 7 then number = 0 end','').replace('Ability = 0.82','Taunt = .92, Bulwark = .84').replace('or name == "Ability"','or name == "Taunt" or name == "Bulwark"')
art+=`-- Align visual feedback to the strike or defensive pose in the rig.
function Art.cast(field,src,dest,move,speed)
	local badge = if move == "Taunt" then 1 elseif move == "Bulwark" then 2 else 3
	local delayTime = (if badge == 3 then seconds.Attack*7 else seconds[move]*6)/16/speed
	local anchor = if badge == 3 then dest else src
	task.delay(delayTime,function()
		if not field.Parent or not anchor.Parent then return end
		local p = anchor.AbsolutePosition + anchor.AbsoluteSize*.5 - field.AbsolutePosition
		local d = math.clamp(anchor.AbsoluteSize.Y,32,104)
		if badge == 1 then p += Vector2.new(-.55*d,-.57*d)
		elseif badge == 2 then p += Vector2.new(.32*d,-.22*d) end
		local v = Art.icon(field,badge)
		v.ZIndex = 14
		v.Position = UDim2.fromOffset(p.X,p.Y)
		v.Size = UDim2.fromOffset(.38*d,.38*d)
		local grow = tween:Create(v,TweenInfo.new(.105/speed,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Size=UDim2.fromOffset(d,d)})
		grow.Completed:Once(function()
			if not v.Parent then return end
			tween:Create(v,TweenInfo.new(.22/speed),{Position=UDim2.fromOffset(p.X,p.Y-d*.38),ImageTransparency=1}):Play()
		end)
		game:GetService("Debris"):AddItem(v,.4/speed)
		grow:Play()
	end)
	return delayTime
end
return Art
`
fs.writeFileSync('WardenArt/init.luau',art.replace(/^\t+$/gm,''))
fs.cpSync('WardenArt',root+'WardenArt',{recursive:true})
for(let name of ['BattleUI.client','HubUI.client','PyreShowcase']){
let u=read(name)
if(u.includes('WardenArt'))throw Error('Check existing changes')
u=u.replace('local Tracker = require','local Warden = require(script.Parent:WaitForChild("WardenArt"))\nlocal Tracker = require').replace('{Pyre = Art, Tracker = Tracker}','{Pyre = Art, Tracker = Tracker, Warden = Warden}')
if(name==='BattleUI.client'){
 u=u.replace('Pyre and Tracker use','Pyre, Tracker and Warden use').replace('card.actor.play(if big then "Ability" else "Attack", speed)',`if card.art == Warden and (move == "Taunt" or move == "Bulwark") then
					card.actor.play(move, speed)
					impact = Warden.cast(battlefield, card.body, card.body, move, speed)
				else
					card.actor.play(if big then "Ability" else "Attack", speed)
				end`)
}else if(name==='HubUI.client'){
 let start=u.indexOf('if game:GetService("RunService"):IsStudio() and Art.ready then'),end=u.indexOf('local function unitList',start)
 if(start<0||end<0)throw Error('preview')
 u=u.slice(0,start)+`if game:GetService("RunService"):IsStudio() then
	editTeamButton.Size = UDim2.fromScale(.15,.15)
	fightButton.Position = UDim2.fromScale(.765,.8)
	fightButton.Size = UDim2.fromScale(.215,.15)
	local colors = {Color3.fromRGB(104,43,51), Color3.fromRGB(62,91,48), Color3.fromRGB(36,84,105)}
	for i,id in {"Pyre","Tracker","Warden"} do
		if hasArt(id) then
			local preview = button({
				Name = "Preview"..id, Text = id, ZIndex = 6, MaxText = 17,
				Position = UDim2.fromScale(.49+(i-1)*.091,.8), Size = UDim2.fromScale(.085,.15),
				BackgroundColor3 = colors[i],
			})
			preview.Parent = campaignPanel
			preview.Activated:Connect(function() openPreview(id) end)
		end
	end
end

`+u.slice(end)
}else{
 u=u.replace('local Art = if scout then Tracker else Pyre','local guardian = hero.id == "Warden"\n\tlocal Art = if guardian then Warden elseif scout then Tracker else Pyre').replace('if scout then "RIFTFALL','if guardian then "RIFTFALL     /     EPIC     /     GUARDIAN" elseif scout then "RIFTFALL').replace('function() play("Ability") end','function() play(if guardian then ability.id else "Ability") end')
}
fs.writeFileSync(root+name+'.luau',u)
}
