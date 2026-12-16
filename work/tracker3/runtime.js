const fs=require("fs"),file="TrackerArt/init.luau"
let s=fs.readFileSync("original/"+file,"utf8").replace('x=355,y=218,size=696','x=337,y=196,size=693').replace('Attack = 0.67, Ability = 0.82, Hit = 0.4','Attack = 0.72, Ability = 0.96, Hit = 0.48')
.replace('local previous, blendTime', 'local lastRegion = {}\n\tlocal previous, blendTime')
.replace('-- Expressions only',`-- Each arm drawing uses the same shoulder, with a different canvas.
			if view.Name == "Arm-cast" and pose[1] ~= nextPose[1] then nextPose = pose end
			lastRegion[i] = pose[1]
			-- Expressions only`)
.replace('if weight < 1 and from then','if weight < 1 and from and (view.Name ~= "Arm-cast" or from[4] == pose[1]) then')
.replace('view.Position.Y.Scale*1440, view.Rotation}', 'view.Position.Y.Scale*1440, view.Rotation, lastRegion[i], view.Size.X.Scale*1440, view.Size.Y.Scale*1440}')
.replace('angle = interpolate(from[3],angle,weight)','angle = interpolate(from[3],angle,weight)\n\t\t\t\twidth = interpolate(from[5],width,weight)\n\t\t\t\theight = interpolate(from[6],height,weight)')
s=s.slice(0,s.indexOf('function Art.cast'))+`local cues = {Attack = seconds.Attack*7/16, Volley = seconds.Ability*11/16}
local travel = .18
function Art.impact(move)
	return (cues[move] or cues.Attack) + travel
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local volley = move == "Volley"
	local preview = field == src and src == dest
	local delayTime = cues[move] or cues.Attack
	task.delay(delayTime/speed,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local function center(body)
			return body.AbsolutePosition + body.AbsoluteSize*.5 - field.AbsolutePosition
		end
		local d = math.clamp(dest.AbsoluteSize.Y*.69,24,90)
		local finish = center(dest)
		local arm = src:FindFirstChild("Arm-cast",true)
		local hand = if arm then center(arm)+arm.AbsoluteSize*Vector2.new(.35,if volley then -.29 else -.2) else center(src)+Vector2.new(src.AbsoluteSize.X*.30,0)
		local start = if volley then finish + Vector2.new(d*.8,-d*1.3) else hand
		if preview then
			start = hand
			finish = Vector2.new(field.AbsoluteSize.X*.92,hand.Y-field.AbsoluteSize.Y*(if volley then .23 else .05))
			d = math.min(d,field.AbsoluteSize.Y*.19)
		end
		local v = Art.icon(field,if volley then 1 else 3)
		v.ZIndex = 14
		v.Position = UDim2.fromOffset(start.X,start.Y)
		v.Size = UDim2.fromOffset(d,d)
		local began = os.clock()
		local c
		c = run.PreRender:Connect(function()
			if not v.Parent then c:Disconnect() return end
			local t = math.min(1,(os.clock()-began)*speed/travel)
			local p = start:Lerp(finish,t)
			local arc = if volley then 0 else d*1.15
			p -= Vector2.new(0,arc*t*(1-t))
			v.Rotation = math.deg(math.atan2(finish.Y-start.Y-arc*(1-2*t),finish.X-start.X)) + (if volley then 22 else 0)
			v.Position = UDim2.fromOffset(p.X,p.Y)
			if t >= 1 then
				c:Disconnect()
				v.ImageRectOffset = Vector2.new(0,256)
				v.Rotation = 0
				tween:Create(v,TweenInfo.new(.24/speed),{ImageTransparency=1,Size=UDim2.fromOffset(d*1.45,d*1.45)}):Play()
				game:GetService("Debris"):AddItem(v,.27/speed)
			end
		end)
	end)
	return Art.impact(move)/speed
end
return Art
`
fs.writeFileSync(file,s)
