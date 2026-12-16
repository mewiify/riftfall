const fs=require('fs'),path=require('path'),root=process.argv[2],file=n=>path.join(root,n+'.luau'),read=n=>fs.readFileSync(file(n),'utf8').replaceAll('\r\n','\n')
let a=read("HerbalistArt/init").replaceAll("Herbalist","Skater").replaceAll('960','1024').replaceAll('Regen','Glide').replaceAll('Arm-grip','Catcher').replaceAll('Arm-rest','Blocker').replaceAll('Throw','Reach').replace('hair and collar','curls and goalie mask').replace('450,y=222,size=596','457,y=206,size=607').replace('Costume=true,','Mask=true, Costume=true,').replace("1 dew, 2 Glide, 3 ivy","1 puck, 2 Chill, 3 ice")
a=a.replace('Glide = 0.88','Glide = 0.80').replace('seconds.Glide*8/16','seconds.Glide*7/16')
a=a.replace(/-- The server supplies[\s\S]*?local cue = releases/, `-- Only the combat event grants Chill. Keep the puck impact separate for finishing hits.
function Art.chill(field,dest,move,speed)
	if not ok then return end
	task.delay(Art.impact(move)/speed,function()
		if not field.Parent or not dest.Parent then return end
		local center = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,36,130)
		local v = Art.icon(field,2)
		v.ZIndex = 16
		v.Position = UDim2.fromOffset(center.X,center.Y)
		v.Size = UDim2.fromOffset(size*.36,size*.36)
		v.Rotation = -35
		tween:Create(v,TweenInfo.new(.32/speed,Enum.EasingStyle.Quad),{
			Size=UDim2.fromOffset(size*.76,size*.76), Rotation=15,
			Position=UDim2.fromOffset(center.X,center.Y-size*.59)
		}):Play()
		tween:Create(v,TweenInfo.new(.18/speed,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.21/speed),{ImageTransparency=1}):Play()
		game:GetService("Debris"):AddItem(v,.42/speed)
	end)
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local cue = releases`)
a=a.replace('local hand = src:FindFirstChild("Blocker",true)','local hand = src:FindFirstChild(if move == "Glide" then "Skates" else "Stick",true)').replace('+ Vector2.new(math.cos(angle),math.sin(angle))*hand.AbsoluteSize.X*.36',`local x = hand.AbsoluteSize.X*(if move == "Glide" then .26 else .41)
			local y = hand.AbsoluteSize.Y*(if move == "Glide" then .1 else .37)
			start += Vector2.new(x*math.cos(angle)-y*math.sin(angle),x*math.sin(angle)+y*math.cos(angle))`).replace('size*.82','size*.36').replace('size*1.5','size*1.32').replace('size*1.5','size*1.32').replace('angle = interpolate(pose[6], nextPose[6], alpha)','angle = pose[6] + ((nextPose[6]-pose[6]+180)%360-180)*alpha').replace('angle = interpolate(from[3],angle,weight)','angle = from[3] + ((angle-from[3]+180)%360-180)*weight')
a=a.replace('local showingReach = false',`local drawings = {}
	local function offset(view, u, v)
		local angle = math.rad(view.Rotation)
		local x,y = view.Size.X.Scale*(u-.5),view.Size.Y.Scale*(v-.5)
		return Vector2.new(x*math.cos(angle)-y*math.sin(angle),x*math.sin(angle)+y*math.cos(angle))
	end
	local function join(child,cu,cv,parent,pu,pv)
		local p = Vector2.new(parent.Position.X.Scale,parent.Position.Y.Scale) + offset(parent,pu,pv) - offset(child,cu,cv)
		child.Position = UDim2.fromScale(p.X,p.Y)
	end
	local stick = stage:FindFirstChild("Stick")
	local blocker = stage:FindFirstChild("Blocker")
	local catcher = stage:FindFirstChild("Catcher")
	local activeGrip = false`).replace('if view.Name == "Catcher" then showingReach = pose[1] == "Reach" end',`drawings[i] = pose[1]
			if view == catcher then activeGrip = pose[1] == "Grip" end`).replace('if (pose[1] == "Reach") ~= (nextPose[1] == "Reach") then nextPose = pose end',`if ((view == catcher or view == blocker) and pose[1] ~= nextPose[1])
				or (view == stick and (pose[4] == 0) ~= (nextPose[4] == 0)) then nextPose = pose end`).replace('(view.Name ~= "Catcher" or from[4] == showingReach)','(from[4] == pose[1] or view.Name == "Head") and (view ~= stick or from[5] > 0)').replace('view.Rotation, showingReach,','view.Rotation, drawings[i],').replace('view.Rotation = angle\n\t\tend\n\tend',`view.Rotation = angle
		end
		-- Solve the grip again after interpolation to keep the tape under both gloves.
		if stick.Visible then
			join(stick,274/795,323/669,blocker,148/288,293/415)
			if activeGrip then join(catcher,317/372,186/254,stick,468/795,563/669) end
		end
	end`)
a=a.replace('\t\t\t\tlocal x = hand','\t\t\tlocal x = hand')
fs.writeFileSync('SkaterArt/init.luau',a)
const changes={}
for(let name of ['BattleUI.client','PyreShowcase','HubUI.client']){
let s=read(name)
if(s.includes('SkaterArt'))throw Error('Already installed')
function edit(from,to){if(!s.includes(from))throw Error('Missing '+from);s=s.replaceAll(from,to)}
edit('local Brawler =','local Skater = require(script.Parent:WaitForChild("SkaterArt"))\nlocal Brawler =')
if(name!=='PyreShowcase')edit('Brawler = Brawler}', 'Brawler = Brawler, Skater = Skater}')
if(name==='BattleUI.client'){
edit('Brawler and Guard use','Brawler, Skater and Guard use')
edit('or cards[source].art == Brawler','or cards[source].art == Brawler or cards[source].art == Skater')
edit('elseif card.art == Brawler then',`elseif card.art == Skater then
					-- Use the previous state so a fresh Chill does not count as a refresh.
					local before = snapshot
					move = "Attack"
					if before then
						for _, prior in before.units do
							if prior.id == event.target and prior.chill then move = "Glide" break end
						end
					end
					card.actor.play(move,speed)
				elseif card.art == Brawler then`)
edit('if cards[source].art == Herbalist and event.type == "regenGain" then',`if cards[source].art == Skater and event.type == "chillApplied" then
				Skater.chill(battlefield,cards[event.target].body,move,speed)
			elseif cards[source].art == Herbalist and event.type == "regenGain" then`)
}else if(name==='HubUI.client'){
edit('Color3.fromRGB(126,57,42)}','Color3.fromRGB(126,57,42), Color3.fromRGB(49,81,130)}')
edit('"Herbalist","Brawler"}','"Herbalist","Brawler","Skater"}')
edit('fightButton.Position = UDim2.fromScale(.816,.8)','fightButton.Position = UDim2.fromScale(.852,.8)')
edit('fightButton.Size = UDim2.fromScale(.164,.15)','fightButton.Size = UDim2.fromScale(.128,.15)')
edit('Position = UDim2.fromScale(.46+(i-1)*.049+(if i == 7 then .008 else 0),.8), Size = UDim2.fromScale(if i == 6 then .054 elseif i == 7 then .05 else .046,.15)', 'Position = UDim2.fromScale(.46+(i-1)*.047+(if i >= 7 then .009 else 0)+(if i == 8 then .005 else 0),.8), Size = UDim2.fromScale(if i == 6 then .053 elseif i == 7 then .049 else .044,.15)')
}else{
edit('local brawler =','local skater = hero.id == "Skater"\n\tlocal brawler =')
edit('if brawler then Brawler elseif herb','if skater then Skater elseif brawler then Brawler elseif herb')
edit('if brawler then "RIFTFALL','if skater then "RIFTFALL     /     COMMON     /     BACK ROW" elseif brawler then "RIFTFALL')
edit('if herb and (clip','if skater and (clip == "Attack" or clip == "Glide") then Skater.cast(stage,stage,stage,clip,1) end\n\t\t\tif herb and (clip')
let col=s.slice(s.indexOf('\n\telseif herb then\n'),s.indexOf('\n\telseif furnace then\n'))
if(!col.startsWith('\n\telseif herb'))throw Error(col)
edit(col,col.replace('herb','skater').replace('Regen','Glide').replace('Dew strike','Stick sweep').replace('Regen','Ice glide').replace('Normal attack','Normal attack   /   Applies Chill').replace('On attack, heals the weakest ally over time','Attack against a Chilled target')+col)
}
changes[name]=s
}
if(process.argv[3]==='stage') {for(const [n,s] of Object.entries(changes)) fs.writeFileSync(n+'.luau',s);process.exit()}
if(!fs.existsSync(path.join(root,'SkaterArt')))fs.cpSync('SkaterArt',path.join(root,'SkaterArt'),{recursive:true});else throw Error('already installed art')
for(let [n,s] of Object.entries(changes))fs.writeFileSync(file(n),s)

