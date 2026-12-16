const fs=require('fs'),root=process.argv[2]+'/',read=n=>fs.readFileSync(root+n+'.luau','utf8')
let a=read('TrackerArt/init').replaceAll('Tracker','Stoker').replaceAll('Ability','Empowered').replace('0.82','0.86').replace(/local PORTRAIT = .*/,'local PORTRAIT = {x=383,y=233,size=670}').replace(/local PORTRAIT_LAYERS = .*/,'local PORTRAIT_LAYERS = {["Hair-back"]=true, Head=true, ["Hair-front"]=true, Costume=true, ["Arm-grip"]=true, ["Arm-cast"]=true}').replace('head, hood and capelet','head, hair and apron').replace('1 Volley, 2 splash, 3 projectile, 7 Mark','1 coal, 2 fireball, 3 flame').replace('if number == 7 then number = 0 end','').replace('local nextPose = following[i] or pose',`local nextPose = following[i] or pose
			-- Switch the whole arm at the shoulder without stretching the bent sleeve.
			if (pose[1] == "Throw") ~= (nextPose[1] == "Throw") then nextPose = pose end`)
a=a.slice(0,a.indexOf('function Art.cast'))+`function Art.cast(field,src,dest,move,speed)
	local powered = move == "Empowered"
	local cue = if powered then seconds.Empowered*8/16 else seconds.Attack*7/16
	local travel = .2
	task.delay(cue/speed,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local finish = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,30,106)*(if powered then 1.32 else .85)
		local hand = src:FindFirstChild("Arm-cast",true)
		local start = src.AbsolutePosition + src.AbsoluteSize*.5 - field.AbsolutePosition
		if hand and hand:IsA("ImageLabel") then
			local angle = math.rad(hand.Rotation)
			start = hand.AbsolutePosition + hand.AbsoluteSize*.5 - field.AbsolutePosition
				+ Vector2.new(math.cos(angle),math.sin(angle))*hand.AbsoluteSize.X*.36
		end
		local v = Art.icon(field,if powered then 2 else 1)
		v.ZIndex = 14
		v.Size = UDim2.fromOffset(size,size)
		local began = os.clock()
		local c
		c = run.RenderStepped:Connect(function()
			if not v.Parent then c:Disconnect() return end
			local t = math.min(1,(os.clock()-began)*speed/travel)
			local arc = if powered then 0 else size*1.2
			local p = start:Lerp(finish,t)-Vector2.new(0,arc*t*(1-t))
			v.Rotation = math.deg(math.atan2(finish.Y-start.Y-arc*(1-2*t),finish.X-start.X))
			v.Position = UDim2.fromOffset(p.X,p.Y)
			if t >= 1 then
				c:Disconnect()
				v.ImageRectOffset = Vector2.new(256,256)
				v.Rotation = 0
				tween:Create(v,TweenInfo.new(.24/speed),{ImageTransparency=1,Size=UDim2.fromOffset(size*1.5,size*1.5)}):Play()
				game:GetService("Debris"):AddItem(v,.27/speed)
			end
		end)
	end)
	return (cue+travel)/speed
end
return Art
`
fs.writeFileSync('StokerArt/init.luau',a.replace(/^\t+$/gm,''))
fs.cpSync('StokerArt',root+'StokerArt',{recursive:true})
for(let n of ['HubUI.client','BattleUI.client','PyreShowcase']){
let s=read(n)
if(s.includes('StokerArt'))throw Error('Review existing art')
s=s.replace('local Warden = require','local Stoker = require(script.Parent:WaitForChild("StokerArt"))\nlocal Warden = require').replace('Tracker = Tracker, Warden = Warden}', 'Tracker = Tracker, Warden = Warden, Stoker = Stoker}')
if(n==='HubUI.client'){
 s=s.replace('Color3.fromRGB(36,84,105)}','Color3.fromRGB(36,84,105), Color3.fromRGB(149,72,34)}').replace('"Pyre","Tracker","Warden"','"Pyre","Tracker","Warden","Stoker"').replace('.49+(i-1)*.091','.487+(i-1)*.081').replace('.085,.15),','.077,.15),').replace('fightButton.Position = UDim2.fromScale(.765,.8)','fightButton.Position = UDim2.fromScale(.816,.8)').replace('fightButton.Size = UDim2.fromScale(.215,.15)','fightButton.Size = UDim2.fromScale(.164,.15)')
}else if(n==='BattleUI.client'){
 s=s.replace('Pyre, Tracker and Warden','Pyre, Tracker, Warden and Stoker').replace('if card.art == Warden and',`if card.art == Stoker then
					-- Follow the actual combat result, even if this hit defeated the target.
					for _, feedback in events do
						if feedback.type == "combo" and feedback.source == source
							and feedback.target == event.target and feedback.text == "Burning: double damage" then
							move = "Empowered"
							break
						end
					end
					card.actor.play(move,speed)
				elseif card.art == Warden and`)
}else{
 s=s.replace('local guardian =','local furnace = hero.id == "Stoker"\n\tlocal guardian =').replace('local Art = if guardian','local Art = if furnace then Stoker elseif guardian').replace('if guardian then "RIFTFALL','if furnace then "RIFTFALL     /     COMMON     /     STOKER" elseif guardian then "RIFTFALL')
 .replace('if scout then\n\t\tlocal badge',`if furnace then
		for i,clip in {"Attack","Empowered"} do
			local row = btn(right,0,.33+(i-1)*.18,1,.16,"",plum)
			row.Name = clip
			local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.015,.04),Size=UDim2.fromScale(.16,.92)}))
			Art.icon(box,i)
			label(row,.19,.05,.79,.43,if i==1 then "Coal toss" else "Double damage",19,gold)
			label(row,.19,.48,.79,.44,if i==1 then "Normal attack" else "Automatic against Burning enemies",15,ivory)
			row.Activated:Connect(function() play(clip) end)
		end
	elseif scout then
		local badge`)
}
fs.writeFileSync(root+n+'.luau',s)
}
