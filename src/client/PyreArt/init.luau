-- Client-side Pyre textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Pyre", key)
	if uploaded then return uploaded end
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
local PORTRAIT = { x = 418, y = 145, size = 610 }
local PORTRAIT_LAYERS = { Crown = true, Cape = true, ["Hair-back"] = true, ["Arm-grip"] = true, ["Arm-cast"] = true, ["Costume"] = true, ["Head"] = true, ["Hair-front"] = true }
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

-- 0 face, 1 Flare, 2 Detonate, 3 basic fireball
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end
	local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.72, Flare = 0.96, Detonate = 0.88, Hit = 0.48 }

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
				width = interpolate(from[4],width,weight)
				height = interpolate(from[5],height,weight)
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
	end
	local actor = {}
	function actor.play(name, speed)
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "Flare" or name == "Detonate" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation, view.Size.X.Scale*1440, view.Size.Y.Scale*1440}
		end
		if name == "Ability" then name = "Flare" end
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


-- One-based sheet cues are 8 for fireball, 9 for Flare and 10 for Detonate.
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
