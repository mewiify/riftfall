-- Client-side Guard textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Guard", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Guard atlas length")
	local size = Vector2.new(edge, edge)
	local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
	image:WritePixelsBuffer(Vector2.zero, size, rgba)
	textures[key] = image
	return Content.fromObject(image)
end
local ok, parts, icons = pcall(function()
	return decode("Parts", 1024), decode("Icons", 512)
end)
Art.ready = ok
if not ok then warn("Guard art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "GuardVisual"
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

-- Crop the head, hair and collar from the resting cutout.
local PORTRAIT = {x=427,y=159,size=558}
local PORTRAIT_LAYERS = {["Hair-back"]=true, Head=true, ["Hair-front"]=true, Costume=true, ["Arm-fist"]=true, ["Arm-shield"]=true, Shield=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "GuardVisual"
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

-- 0 portrait, 1 Protect, 2 impact, 3 kite shield
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end

	if number == 3 then number = 0 end
	local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.72, Protect = 0.96, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Guard"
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
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
	end
	local actor = {}
	function actor.play(name, speed)
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "Protect" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation}
		end
		clip = if seconds[name] then name else "Idle"
		rate, elapsed = speed or 1, 0
		draw()
	end
	draw()
	local connection = run.PreRender:Connect(function(dt)
		if not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then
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


Art.attackCue = seconds.Attack*7/16

-- Place the effect on the actual recipient from the server's shieldGain or damage event.
function Art.cast(field,src,dest,move,speed)
	local protect = move == "Protect"
	local cue = (if protect then seconds.Protect*8/16 else Art.attackCue) / speed
	task.delay(cue,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local finish = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,30,180)*(if protect then 1.35 else .9)
		local v = Art.icon(field,if protect then 1 else 2)
		v.ZIndex = 14
		v.Position = UDim2.fromOffset(finish.X,finish.Y)
		v.Size = UDim2.fromOffset(size*.55,size*.55)
		local duration = if protect then .52 else .28
		tween:Create(v,TweenInfo.new(.125/speed,Enum.EasingStyle.Quad),{Size=UDim2.fromOffset(size,size)}):Play()
		task.delay(.13/speed,function()
			if not v.Parent then return end
			local goal = size*(if protect then 1.12 else 1.38)
			tween:Create(v,TweenInfo.new((duration-.13)/speed),{ImageTransparency=1,Size=UDim2.fromOffset(goal,goal)}):Play()
		end)
		game:GetService("Debris"):AddItem(v,(duration+.04)/speed)
	end)
	return cue
end
return Art


