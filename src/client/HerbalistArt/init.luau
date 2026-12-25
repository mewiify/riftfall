-- Client-side Herbalist textures shared by the battle and collection screens.
local Art = {}
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local images = require(script.Parent:WaitForChild("ArtImages"))
local ok, icons = pcall(function()
	return images.content("Herbalist", "Icons")
end)
Art.ready = ok
local motion = require(script:WaitForChild("Motion"))
local parts, atlas
local users = 0

local function herbPixels()
	local enc = game:GetService("EncodingService")
	local chunks = {}
	for i = 1, 8 do
		chunks[i] = require(script:WaitForChild("Mortar" .. i, 8))
	end
	local packed = enc:Base64Decode(buffer.fromstring(table.concat(chunks)))
	local rgba = enc:DecompressBuffer(packed, (Enum :: any).CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == 768*768*4, "Herbalist atlas has the wrong size")
	return rgba, 768
end
-- The small portrait is cropped into its own image, so lists and summons don't hold the whole atlas.
local cropRegion = require(script.Parent:WaitForChild("CardRegions"))(herbPixels,"Herbalist portrait")

local function build()
	local rgba = herbPixels()
	local size = Vector2.new(768, 768)
	local img = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Unit sheet Herbalist"), "Herbalist image memory unavailable")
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
	view.Name = "HerbalistVisual"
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

-- The portrait crop is independent of the shared battle atlas.
local function portrait(parent, scale)
	local frame = Instance.new("Frame")
	frame.Name = "HerbalistVisual"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale or 1, scale or 1)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	Instance.new("UIAspectRatioConstraint", frame).AspectRatio = 1
	local rect = motion.regions.Portrait
	local loaded, content, release = pcall(cropRegion, "Mortar", "HerbalistPortrait", {"Mortar", rect[1], rect[2], rect[3], rect[4] or rect[3]})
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

-- 0 portrait, 1 dew, 2 Regen, 3 ivy
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end

	local view = image(parent, icons, 128, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 128, math.floor(number / 2) * 128)
	return view
end

local seconds = { Idle = 2.4, Attack = 0.72, Regen = 0.88, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

local function turn(a,b,t)
	return a + ((b-a+180)%360-180)*t
end

function Art.actor(parent, scale, manual)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Herbalist"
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
		local frame = math.min(elapsed / seconds[clip], 0.999999) * #frames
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
		blendTime = if name == "Attack" or name == "Regen" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation, view.Size.X.Scale*1440, view.Size.Y.Scale*1440}
		end
		clip = if seconds[name] then name else "Idle"
		rate, elapsed = math.max(speed or 1, 0), 0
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
			elapsed = (elapsed % seconds[clip]) % seconds.Idle
			clip, rate = "Idle", 1
		end
		draw()
	end)
	stage.Destroying:Once(function() connection:Disconnect() end)
	return actor
end


local releases = { Attack = seconds.Attack*7/16, Regen = seconds.Regen*8/16 }
local travel = .2
function Art.impact(move)
	return (releases[move] or releases.Attack) + travel
end

-- The server supplies the recipient. A leaf rises on that card, including self Regen.
function Art.regen(field,dest,speed,cue)
	if not ok then return end
	task.delay((cue or Art.impact("Attack"))/speed,function()
		if not field.Parent or not dest.Parent then return end
		local center = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.min(118,dest.AbsoluteSize.Y*.87)
		if dest == field then
			center = Vector2.new(field.AbsoluteSize.X*.84, field.AbsoluteSize.Y*.6)
			size = field.AbsoluteSize.Y*.19
		end
		for i = 1,2 do
			local view = Art.icon(field,if i == 1 then 3 else 2)
			local edge = if i == 1 then size*1.37 else size*.56
			view.ZIndex = 14+i
			view.Position = UDim2.fromOffset(center.X,center.Y+size*.24)
			view.Size = UDim2.fromOffset(edge*.45,edge*.45)
			view.Rotation = if i == 1 then -60 else 0
			tween:Create(view,TweenInfo.new(.32/speed,Enum.EasingStyle.Quad),{
				Size=UDim2.fromOffset(edge,edge), Rotation=if i == 1 then 35 else 0,
				Position=UDim2.fromOffset(center.X,center.Y-size*(if i == 1 then .14 else .44))
			}):Play()
			tween:Create(view,TweenInfo.new(.2/speed,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.20/speed),{ImageTransparency=1}):Play()
			game:GetService("Debris"):AddItem(view,.43/speed)
		end
	end)
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	if move == "Regen" then
		Art.regen(field,dest,speed,releases.Regen)
		return releases.Regen/speed
	end
	local cue = releases[move] or releases.Attack
	task.delay(cue/speed,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local finish = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,30,106)*.95
		local hand = src:FindFirstChild("Mortar",true)
		local start = src.AbsolutePosition + src.AbsoluteSize*.5 - field.AbsolutePosition
		if hand and hand:IsA("ImageLabel") then
			local angle = math.rad(hand.Rotation)
			-- Anchor the shot at the rim of the rotating mortar.
			local x, y = hand.AbsoluteSize.X*.28, -hand.AbsoluteSize.Y*.09
			start = hand.AbsolutePosition + hand.AbsoluteSize*.5 - field.AbsolutePosition
				+ Vector2.new(x*math.cos(angle)-y*math.sin(angle),x*math.sin(angle)+y*math.cos(angle))
		end
		if field == src and src == dest then
			local extent = field.AbsoluteSize
			finish = Vector2.new(extent.X*.96,start.Y-extent.Y*.05)
			size = math.min(size, extent.Y*.22)
		end
		local v = Art.icon(field,1)
		v.Position = UDim2.fromOffset(start.X,start.Y)
		v.ZIndex = 14
		v.Size = UDim2.fromOffset(size,size)
		local began = os.clock()
		local c
		c = run.RenderStepped:Connect(function()
			if not v.Parent then c:Disconnect() return end
			local t = math.min(1,(os.clock()-began)*speed/travel)
			local arc = size*.82
			local p = start:Lerp(finish,t)-Vector2.new(0,arc*t*(1-t))
			v.Rotation = math.deg(math.atan2(finish.Y-start.Y-arc*(1-2*t),finish.X-start.X))
			v.Position = UDim2.fromOffset(p.X,p.Y)
			if t >= 1 then
				c:Disconnect()
				v.ImageRectOffset = Vector2.new(128,128)
				v.Rotation = 0
				tween:Create(v,TweenInfo.new(.24/speed),{ImageTransparency=1,Size=UDim2.fromOffset(size*1.5,size*1.5)}):Play()
				game:GetService("Debris"):AddItem(v,.27/speed)
			end
		end)
	end)
	return (cue+travel)/speed
end
return Art
