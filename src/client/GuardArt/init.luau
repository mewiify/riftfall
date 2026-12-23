-- Client-side Guard textures shared by the battle and collection screens.
local Art = {}
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local images = require(script.Parent:WaitForChild("ArtImages"))
local ok, icons = pcall(function()
	return images.content("Guard", "Icons")
end)
Art.ready = ok
local motion = require(script:WaitForChild("Motion"))
local parts, atlas
local users = 0

local function towerPixels()
	local enc = game:GetService("EncodingService")
	local chunks = {}
	for i = 1, 9 do
		chunks[i] = require(script:WaitForChild("Tower" .. i, 8))
	end
	local packed = enc:Base64Decode(buffer.fromstring(table.concat(chunks)))
	local rgba = enc:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == 896*896*4, "Guard atlas has the wrong size")
	return rgba, 896
end
-- The small portrait is cropped into its own image, so lists and summons don't hold the whole atlas.
local cropRegion = require(script.Parent:WaitForChild("CardRegions"))(towerPixels,"Guard portrait")

local function build()
	local rgba = towerPixels()
	local size = Vector2.new(896, 896)
	local img = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Unit sheet Guard"), "Guard image memory unavailable")
	img:WritePixelsBuffer(Vector2.zero, size, rgba)
	atlas, parts = img, Content.fromObject(img)
end

local function acquire(view)
	if not atlas then
		local loaded, err = pcall(build)
		if not loaded then warn(err) return false end
	end
	users += 1
	view.Destroying:Once(function()
		users -= 1
		if users == 0 then
			task.delay(1.5, function()
				if users == 0 and atlas then
					require(script.Parent:WaitForChild("ImageMemory")).free(atlas)
					atlas, parts = nil, nil
				end
			end)
		end
	end)
	return true
end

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

-- The visor is the focal point of the small battle portrait.
local function portrait(parent, scale)
	local frame = Instance.new("Frame")
	frame.Name = "GuardVisual"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale or 1, scale or 1)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	Instance.new("UIAspectRatioConstraint", frame).AspectRatio = 1
	local rect = motion.regions.Portrait
	local loaded, content, release = pcall(cropRegion, "Tower", "GuardPortrait", {"Tower", rect[1], rect[2], rect[3], rect[4] or rect[3]})
	if not loaded then warn(content) frame:Destroy() return nil end
	local v = image(frame, content, rect[3], UDim2.fromScale(.5,.5), UDim2.fromScale(1,1))
	v.ImageRectSize = Vector2.zero -- the crop is the whole image
	frame.Destroying:Once(release)
	frame.Parent = parent
	return frame
end

-- The Black Tower's own shield, cut from the atlas. It stands for Protect and the shield bash.
local function shield(parent, scale)
	local rect = motion.regions.Shield
	local loaded, content, release = pcall(cropRegion, "Tower", "GuardShield", {"Tower", rect[1], rect[2], rect[3], rect[4]})
	if not loaded then
		warn(content)
		return nil
	end
	local view = image(parent, content, 0, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectSize = Vector2.zero -- the crop is the whole image
	view.Destroying:Once(release)
	return view
end

-- 0 portrait, 1 Protect (the tower shield), 2 impact, 3 shield bash (the tower shield)
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end
	if number == 1 or number == 3 then return shield(parent, scale) end

	local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
	return view
end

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
	if not acquire(stage) then stage:Destroy() return nil end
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

-- Full motion set: 26 moves on one embedded sheet (art/HeroSheets/Guard/Motion). The four moves above stay as the fallback.
return require(script.Parent:WaitForChild("MotionPlayer")).dress(Art, script, "Guard")
