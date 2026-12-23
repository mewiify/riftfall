-- Client-side Stoker textures shared by the battle and collection screens.
local Art = {}
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local images = require(script.Parent:WaitForChild("ArtImages"))
local ok, icons = pcall(function()
	return images.content("Stoker", "Icons")
end)
Art.ready = ok
local motion = require(script:WaitForChild("Motion"))
local parts, atlas
local users = 0

local function mittPixels()
	local enc = game:GetService("EncodingService")
	local chunks = {}
	for i = 1, 9 do
		chunks[i] = require(script:WaitForChild("Mitts" .. i, 8))
	end
	local packed = enc:Base64Decode(buffer.fromstring(table.concat(chunks)))
	local rgba = enc:DecompressBuffer(packed, (Enum :: any).CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == 768*768*4, "Stoker atlas has the wrong size")
	return rgba, 768
end
-- The small portrait is cropped into its own image, so lists and summons don't hold the whole atlas.
local cropRegion = require(script.Parent:WaitForChild("CardRegions"))(mittPixels,"Stoker portrait")

local function build()
	local rgba = mittPixels()
	local size = Vector2.new(768, 768)
	local img = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Unit sheet Stoker"), "Stoker image memory unavailable")
	img:WritePixelsBuffer(Vector2.zero, size, rgba)
	atlas, parts = img, Content.fromObject(img)
end

local function acquire(view)
	if not atlas then
		local loaded, err = pcall(build)
		if not loaded then
			warn(err)
			return false
		end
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
	view.Name = "StokerVisual"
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

-- The goggles and eyes is the focal point of the small battle portrait.
local function portrait(parent, scale)
	local frame = Instance.new("Frame")
	frame.Name = "StokerVisual"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale or 1, scale or 1)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	Instance.new("UIAspectRatioConstraint", frame).AspectRatio = 1
	local rect = motion.regions.Portrait
	local loaded, content, release = pcall(cropRegion, "Mitts", "StokerPortrait", {"Mitts", rect[1], rect[2], rect[3], rect[4] or rect[3]})
	if not loaded then
		warn(content)
		frame:Destroy()
		return nil
	end
	local v = image(frame, content, rect[3], UDim2.fromScale(.5,.5), UDim2.fromScale(1,1))
	v.ImageRectSize = Vector2.zero -- the crop is the whole image
	frame.Destroying:Once(release)
	frame.Parent = parent
	return frame
end

-- 0 portrait, 1 sweep, 2 forge, 3 eruption
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end

	local view = image(parent, icons, 128, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 128, math.floor(number / 2) * 128)
	return view
end

local seconds = { Idle = 2.4, Attack = 0.72, Forge = 0.8, Empowered = 0.88, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

local function turn(a,b,t)
	return a + ((b-a+180)%360-180)*t
end

function Art.actor(parent, scale, manual)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Stoker"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromScale(scale or 1, scale or 1)
	stage.BackgroundTransparency = 1
	Instance.new("UIAspectRatioConstraint", stage).AspectRatio = 1
	if not acquire(stage) then
		stage:Destroy()
		return nil
	end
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
			local angle = turn(pose[6], nextPose[6], alpha)
			local from = previous[i]
			if weight < 1 and from then
				x = interpolate(from[1],x,weight)
				y = interpolate(from[2],y,weight)
				angle = turn(from[3],angle,weight)
				width = interpolate(from[4],width,weight)
				height = interpolate(from[5],height,weight)
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Visible = width > 0.5
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
	end
	local actor = {}
	function actor.play(name, speed)
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "Forge" or name == "Empowered" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation, view.Size.X.Scale*1440, view.Size.Y.Scale*1440}
		end
		clip = if seconds[name] then name else "Idle"
		rate, elapsed = speed or 1, 0
		draw()
	end
	function actor.seconds(name)
		return seconds[name] or seconds.Idle
	end
	function actor.sample(name, phase)
		clip = if seconds[name] then name else "Idle"
		elapsed = math.clamp(phase, 0, 0.999999) * seconds[clip]
		blendTime = 0
		draw()
	end
	draw()
	if manual then return actor end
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


-- The server selects double damage. These are the contact times of the three clips.
local contact = { Attack = seconds.Attack*7/16, Forge = seconds.Forge*8/16, Empowered = seconds.Empowered*8/16 }
function Art.impact(move)
	return contact[move] or contact.Attack
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local delay = Art.impact(move)/speed
	task.delay(delay,function()
		if not field.Parent or not src.Parent or not dest.Parent or field == src then return end
		local eruption = move == "Empowered"
		local center = dest.AbsolutePosition + dest.AbsoluteSize*Vector2.new(.5,if eruption then .78 else .48) - field.AbsolutePosition
		local extent = math.clamp(dest.AbsoluteSize.Y,32,140) * (if eruption then 1.6 else 1.15)
		local view = Art.icon(field,if eruption then 3 elseif move == "Forge" then 2 else 1)
		view.ZIndex = 14
		view.Position = UDim2.fromOffset(center.X,center.Y)
		view.Size = UDim2.fromOffset(extent*.52,extent*.52)
		view.Rotation = if eruption then 0 else -48
		tween:Create(view,TweenInfo.new(.24/speed,Enum.EasingStyle.Quad),{
			Rotation = if eruption then 0 else 72, Size = UDim2.fromOffset(extent*1.3,extent*1.3)
		}):Play()
		tween:Create(view,TweenInfo.new(.15/speed,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.1/speed),{ImageTransparency=1}):Play()
		game:GetService("Debris"):AddItem(view,.29/speed)
	end)
	return delay
end
return Art
