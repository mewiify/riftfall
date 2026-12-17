-- Client-side Sniper textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Sniper", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Sniper atlas length")
	local size = Vector2.new(edge, edge)
	local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
	image:WritePixelsBuffer(Vector2.zero, size, rgba)
	textures[key] = image
	return Content.fromObject(image)
end
local ok, parts, icons = pcall(function()
	return decode("Parts", 896), decode("Icons", 256)
end)
Art.ready = ok
if not ok then
	for _, texture in textures do texture:Destroy() end
	table.clear(textures)
	warn("Sniper art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "SniperVisual"
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = pos
	view.Size = size
	view.BackgroundTransparency = 1
	view.ScaleType = Enum.ScaleType.Fit
	view.ImageContent = content
	view.ImageRectSize = Vector2.new(edge,edge)
	view.Parent = parent
	return view
end

-- Crop the hair, visor and owl from the resting cutout.
local PORTRAIT = {x=393,y=173,size=623}
local PORTRAIT_LAYERS = {Hair=true,Head=true,Back=true,Costume=true,Owl=true,Near=true,Far=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "SniperVisual"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale or 1, scale or 1)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	Instance.new("UIAspectRatioConstraint", frame).AspectRatio = 1
	for layerIndex, pose in portraitMotion.Idle[1] do
		if PORTRAIT_LAYERS[pose[1]] then
			local rect = portraitMotion.regions[pose[1]]
			-- No rotation here: rotated images ignore clipping.
			local view = image(
				frame,
				parts,
				1,
				UDim2.fromScale((pose[2] - PORTRAIT.x) / PORTRAIT.size, (pose[3] - PORTRAIT.y) / PORTRAIT.size),
				UDim2.fromScale(pose[4] / PORTRAIT.size, pose[5] / PORTRAIT.size)
			)
			view.Name = pose[1]
			view.ZIndex = layerIndex
			view.ScaleType = Enum.ScaleType.Stretch
			view.ImageRectOffset = Vector2.new(rect[1], rect[2])
			view.ImageRectSize = Vector2.new(rect[3], rect[4])
		end
	end
	frame.Parent = parent
	return frame
end

-- 0 portrait, 1 Line Up, 2 Long Shot, 3 feather, 4 impact
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end
	number %= 4

	local view = image(parent, icons, 128, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 128, math.floor(number / 2) * 128)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.72, LineUp = 0.88, LongShot = 1.04, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

-- Attach each sleeve to its glove, including during interrupted movements.
local function offset(w,h,angle,u,v)
	local dx,dy=(u-.5)*w,(v-.5)*h
	local a=math.rad(angle)
	return dx*math.cos(a)-dy*math.sin(a), dx*math.sin(a)+dy*math.cos(a)
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Sniper"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromScale(scale or 1, scale or 1)
	stage.BackgroundTransparency = 1
	Instance.new("UIAspectRatioConstraint", stage).AspectRatio = 1
	stage.Parent = parent

	local views = {}
	for layerIndex, pose in motion.Idle[1] do
		local view = image(stage, parts, 1, UDim2.new(), UDim2.new())
		view.Name = pose[1]
		view.ZIndex = layerIndex
		view.ScaleType = Enum.ScaleType.Stretch
		views[layerIndex] = view
	end

	local clip, elapsed, rate = "Idle", 0, 1
	local previous, blendTime = {}, 0
	local function draw()
		local sleeves = {}
		local frames = motion[clip]
		local frame = elapsed / seconds[clip] * #frames
		local index = math.floor(frame)
		local current = frames[index + 1]
		local following = frames[index + 2] or motion.Idle[1]
		local alpha = frame - index
		local weight = if blendTime > 0 then math.clamp(elapsed/blendTime,0,1) else 1
		weight = weight*weight*(3-2*weight)
		if weight >= 1 then blendTime = 0 end
		for i, view in views do
			local pose = current[i]
			view.Visible = pose ~= nil
			if not pose then continue end
			local nextPose = following[i] or pose
			-- Expressions only switch the atlas rectangle. Keep following the moving head.
			local rect = motion.regions[pose[1]]
			view.ImageRectOffset = Vector2.new(rect[1], rect[2])
			view.ImageRectSize = Vector2.new(rect[3], rect[4])
			local x = interpolate(pose[2], nextPose[2], alpha)
			local y = interpolate(pose[3], nextPose[3], alpha)
			local width = interpolate(pose[4], nextPose[4], alpha)
			local height = interpolate(pose[5], nextPose[5], alpha)
			local angle = interpolate(pose[6], nextPose[6], alpha)
			local from = previous[i]
			if weight < 1 and from then
				x = interpolate(from[1],x,weight)
				y = interpolate(from[2],y,weight)
				angle = interpolate(from[3],angle,weight)
				width = interpolate(from[4],width,weight)
				height = interpolate(from[5],height,weight)
			end
			if view.Name == "Near" or view.Name == "Far" then
				sleeves[view.Name] = view
			elseif view.Name == "Gloves" then
				for name, sleeve in sleeves do
					local near = name == "Near"
					local dx,dy = offset(width,height,angle,if near then 185/921 else 517/921,if near then 170/212 else 163/212)
					local sx,sy = offset(sleeve.Size.X.Scale*1440,sleeve.Size.Y.Scale*1440,sleeve.Rotation,if near then 248/282 else 204/237,if near then 239/284 else 330/372)
					sleeve.Position = UDim2.fromScale((x+dx-sx)/1440,(y+dy-sy)/1440)
				end
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
	end
	local actor = {}
	function actor.play(name, speed)
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "LineUp" or name == "LongShot" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation, view.Size.X.Scale*1440, view.Size.Y.Scale*1440}
		end

		clip = if seconds[name] then name else "Idle"
		rate, elapsed = speed or 1, 0
		draw()
	end
	draw()
	local connection = run.PreRender:Connect(function(dt)
		if not stage.Parent or not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then
			return
		end
		elapsed += dt * rate
		if elapsed >= seconds[clip] then
			elapsed %= seconds[clip]
			clip, rate = "Idle", 1
		end
		draw()
	end)
	stage.Destroying:Once(function() connection:Disconnect() end)
	return actor
end


local cues = {Attack=.315,LineUp=.44,LongShot=.65}
local travel = .16
function Art.impact(move)
	return (cues[move] or cues.Attack) + travel
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local big = move=="LongShot"
	local mark = move=="LineUp"
	local preview = src==dest and src==field
	local function active()
		return field.Parent and src.Parent and dest.Parent
	end
	local function center(v)
		return v.AbsolutePosition+v.AbsoluteSize*.5-field.AbsolutePosition
	end
	local function sprite(n,pos,d)
		local v=Art.icon(field,n)
		v.ZIndex=14
		v.Position=UDim2.fromOffset(pos.X,pos.Y)
		v.Size=UDim2.fromOffset(d,d)
		game:GetService("Debris"):AddItem(v,1.6/speed)
		return v
	end
	local function fade(v,d,time)
		tween:Create(v,TweenInfo.new(time/speed),{ImageTransparency=1,Size=UDim2.fromOffset(d,d)}):Play()
		game:GetService("Debris"):AddItem(v,(time+.04)/speed)
	end
	local function size()
		return if preview then field.AbsoluteSize.Y*.16 else math.clamp(dest.AbsoluteSize.Y*.78,26,112)
	end
	local function target()
		return if preview then field.AbsoluteSize*Vector2.new(.91,.49) else center(dest)
	end
	if mark then
		local d=size()
		local ring=sprite(1,target(),d*1.25)
		tween:Create(ring,TweenInfo.new(.44/speed),{Size=UDim2.fromOffset(d*.8,d*.8),Rotation=90}):Play()
		task.delay(.44/speed,function() if ring.Parent then fade(ring,d,.23) end end)
	elseif big then
		local owl=src:FindFirstChild("Owl",true)
		local d=size()
		local pos=center(owl or src)
		local spirit=sprite(2,pos,d*.6)
		local w=d*1.65
		tween:Create(spirit,TweenInfo.new(.49/speed,Enum.EasingStyle.Quart),{Size=UDim2.fromOffset(w,w),Position=UDim2.fromOffset(pos.X+d*.58,math.max(w*.42,pos.Y-d*.7))}):Play()
		task.delay(.53/speed,function() if spirit.Parent then fade(spirit,d*2,.32) end end)
	end
	task.delay((cues[move] or cues.Attack)/speed,function()
		if not active() then return end
		local d=size()
		local stage=src:FindFirstChild("Sniper",true) or src
		local start=center(stage)+stage.AbsoluteSize*Vector2.new(.25,-.04)
		local finish=target()
		local trail=sprite(3,start,if big then d else d*.7)
		trail.Rotation=math.deg(math.atan2(finish.Y-start.Y,finish.X-start.X))
		local motion=tween:Create(trail,TweenInfo.new(travel/speed,Enum.EasingStyle.Linear),{Position=UDim2.fromOffset(finish.X,finish.Y)})
		motion.Completed:Once(function()
			trail:Destroy()
			if not active() then return end
			local spark=sprite(4,finish,d*.6)
			fade(spark,d*(if big then 1.85 else 1.15),.24)
		end)
		motion:Play()
	end)
	return Art.impact(move)/speed
end
return Art

