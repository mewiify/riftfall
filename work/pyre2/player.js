const fs=require('fs')
const src=fs.readFileSync('original/PyreArt/init.luau','utf8')
const guard=fs.readFileSync('../guard/GuardArt/init.luau','utf8')
let text=src.slice(0,src.indexOf('local motion = require')).replace(/local PORTRAIT = .*/,'local PORTRAIT = { x = 418, y = 145, size = 610 }').replace('["Hair-back"] = true','Crown = true, Cape = true, ["Hair-back"] = true').replace('3 Strike','3 basic fireball')
text+=guard.slice(guard.indexOf('local motion = require'),guard.indexOf('Art.attackCue =')).replaceAll('Guard','Pyre').replace('Attack = 0.72, Protect = 0.96, Hit = 0.48','Attack = 0.72, Flare = 0.96, Detonate = 0.88, Hit = 0.48').replace('name == "Protect"','name == "Flare" or name == "Detonate"').replace('clip = if seconds[name]','if name == "Ability" then name = "Flare" end\n\t\tclip = if seconds[name]').replace('angle = interpolate(from[3],angle,weight)','angle = interpolate(from[3],angle,weight)\n\t\t\t\twidth = interpolate(from[4],width,weight)\n\t\t\t\theight = interpolate(from[5],height,weight)').replace('view.Position.Y.Scale*1440, view.Rotation}', 'view.Position.Y.Scale*1440, view.Rotation, view.Size.X.Scale*1440, view.Size.Y.Scale*1440}')
text+=`-- One-based sheet cues are 8 for fireball, 9 for Flare and 10 for Detonate.
local release = {Attack=seconds.Attack*7/16, Flare=seconds.Flare*8/16, Detonate=seconds.Detonate*9/16}
local flight = .18
function Art.impact(move)
	return (release[move] or release.Attack) + (if move=="Flare" or move=="Detonate" then 0 else flight)
end

function Art.cast(field,src,dest,move,speed)
	if not ok or not src or not dest then return 0 end
	local symbol = if move=="Flare" then 1 elseif move=="Detonate" then 2 else 3
	local function center(o)
		return o.AbsolutePosition + o.AbsoluteSize*.5 - field.AbsolutePosition
	end
	task.delay((release[move] or release.Attack)/speed,function()
		if not src.Parent or not dest.Parent or not field.Parent then return end
		local target = center(dest)
		local d = math.clamp(dest.AbsoluteSize.Y,26,110)
		local v = Art.icon(field,symbol)
		v.ZIndex = 14
		local function expand(size,life)
			if not v.Parent then return end
			v.Position = UDim2.fromOffset(target.X,target.Y)
			v.Size = UDim2.fromOffset(size*.5,size*.5)
			tween:Create(v,TweenInfo.new(.11/speed,Enum.EasingStyle.Quad),{
				Size=UDim2.fromOffset(size,size),Rotation=if symbol==2 then 26 else 0,
			}):Play()
			task.delay(.12/speed,function()
				if not v.Parent then return end
				tween:Create(v,TweenInfo.new((life-.12)/speed),{
					ImageTransparency=1,Size=UDim2.fromOffset(size*1.24,size*1.24),
					Position=UDim2.fromOffset(target.X,target.Y-(if symbol==1 then size*.45 else 0)),
				}):Play()
			end)
		end
		if symbol==3 then
			local hand = src:FindFirstChild("Palm",true)
			local start = if hand and hand:IsA("ImageLabel") then center(hand) else center(src)
			v.Position=UDim2.fromOffset(start.X,start.Y)
			v.Size=UDim2.fromOffset(d*.78,d*.78)
			v.Rotation=math.deg(math.atan2(target.Y-start.Y,target.X-start.X))
			local path=tween:Create(v,TweenInfo.new(flight/speed,Enum.EasingStyle.Linear),{Position=UDim2.fromOffset(target.X,target.Y)})
			path.Completed:Once(function()
				if not v.Parent then return end
				v.ImageRectOffset=Vector2.zero
				v.Rotation=0
				expand(d*.88,.24)
			end)
			path:Play()
		else
			expand(d*(if symbol==1 then 1.15 else 1.45),.4)
		end
		game:GetService("Debris"):AddItem(v,.5/speed)
	end)
	return Art.impact(move)/speed
end
return Art
`
if(!text.includes('local function draw()')||!text.includes('Flare = 0.96'))throw Error('Review player')
fs.writeFileSync('PyreArt/init.luau',text.trimEnd()+'\n')
