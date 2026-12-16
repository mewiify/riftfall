-- Client-side Pyre textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Pyre atlas length")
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
if not ok then warn("Pyre art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "PyreVisual"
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

-- Pyre's face icon with her full hair and upper torso: hair, head, arms and costume layers from the cutout,
-- framed on her head and shoulders. The window is in 1440px artboard coordinates.
local PORTRAIT = { x = 376, y = 225, size = 680 }
local PORTRAIT_LAYERS = { ["Hair-back"] = true, ["Arm-grip"] = true, ["Arm-cast"] = true, ["Costume"] = true, ["Head"] = true, ["Hair-front"] = true }
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "PyreVisual"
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

-- 0 face, 1 Flare, 2 Detonate, 3 Strike
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end
	local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.67, Ability = 0.82, Hit = 0.4 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Pyre"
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
	local function draw()
		local frames = motion[clip]
		local frame = elapsed / seconds[clip] * #frames
		local index = math.floor(frame)
		local current = frames[index + 1]
		local following = frames[index + 2] or motion.Idle[1]
		local alpha = frame - index
		for i, view in views do
			local pose = current[i]
			view.Visible = pose ~= nil
			if not pose then continue end
			local nextPose = following[i] or pose
			if nextPose[1] ~= pose[1] and i == 10 then nextPose = pose end
			local rect = motion.regions[pose[1]]
			view.ImageRectOffset = Vector2.new(rect[1], rect[2])
			view.ImageRectSize = Vector2.new(rect[3], rect[4])
			local x = interpolate(pose[2], nextPose[2], alpha)
			local y = interpolate(pose[3], nextPose[3], alpha)
			local width = interpolate(pose[4], nextPose[4], alpha)
			local height = interpolate(pose[5], nextPose[5], alpha)
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = interpolate(pose[6], nextPose[6], alpha)
		end
	end
	local actor = {}
	function actor.play(name, speed)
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


function Art.cast(field, src, dest, move, speed)
	if not ok or not src or not dest then return 0 end
	local symbol = if move == "Flare" then 1 elseif move == "Detonate" then 2 else 3
	local delayTime = if symbol == 3 then .285 else .52
	local travelTime = .18
	local function center(body)
		return body.AbsolutePosition + body.AbsoluteSize * .5 - field.AbsolutePosition
	end
	local start = center(src) + Vector2.new(src.AbsoluteSize.X*.32,0)
	local finish = center(dest)
	local d = math.clamp(dest.AbsoluteSize.Y*.88,24,92)
	task.delay(delayTime / speed, function()
		if not src.Parent or not dest.Parent or not field.Parent then return end
		local v = Art.icon(field,symbol)
		if not v then return end
		v.ZIndex = 12
		v.Size = UDim2.fromOffset(d,d)
		if symbol ~= 3 then start = finish + Vector2.new(0, d*.22) end
		v.Position = UDim2.fromOffset(start.X,start.Y)
		local fly = tween:Create(v,TweenInfo.new(travelTime/speed,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
			Position = UDim2.fromOffset(finish.X,finish.Y),
			Rotation = if symbol == 2 then 110 else 0,
		})
		fly.Completed:Once(function()
			if not v.Parent then return end
			local fade = tween:Create(v,TweenInfo.new(.15/speed),{ImageTransparency=1,Size=UDim2.fromOffset(d*1.45,d*1.45)})
			fade:Play()
			game:GetService("Debris"):AddItem(v,.2)
		end)
		fly:Play()
	end)
	return (delayTime + travelTime) / speed
end
return Art
