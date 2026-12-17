-- Client-side Warden textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Warden", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Warden atlas length")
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
if not ok then
	for _, texture in textures do texture:Destroy() end
	table.clear(textures)
	warn("Warden art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "WardenVisual"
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

-- Crop the head, helmet and armor from the resting cutout.
local PORTRAIT = {x=487,y=178,size=545}
local PORTRAIT_LAYERS = {Hair=true, Head=true, Helmet=true, Costume=true, ["Arm-fist"]=true, ["Arm-shield"]=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "WardenVisual"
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

-- 0 portrait, 1 Taunt, 2 Bulwark, 3 impact
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end

	local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.72, Taunt = 0.96, Bulwark = 0.88, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

-- Convert a grip in local texture coordinates to a rotated offset in the stage.
local function offset(w,h,angle,u,v)
	local dx,dy=(u-.5)*w,(v-.5)*h
	local a=math.rad(angle)
	return dx*math.cos(a)-dy*math.sin(a), dx*math.sin(a)+dy*math.cos(a)
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Warden"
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
		local arm = nil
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
			-- Both fist drawings pivot on the same shoulder. Change drawings without resizing the sleeve.
			if (pose[1] == "Raised") ~= (nextPose[1] == "Raised") then nextPose = pose end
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
			if weight < 1 and from and (from[6] == (pose[1] == "Raised")) then
				x = interpolate(from[1],x,weight)
				y = interpolate(from[2],y,weight)
				angle = interpolate(from[3],angle,weight)
				width = interpolate(from[4],width,weight)
				height = interpolate(from[5],height,weight)
			end
			-- Keep the kite shield on the fist through interpolation and interrupted actions.
			if view.Name == "Arm-shield" then arm = view end
			if view.Name == "Shield" and arm then
				local gx,gy = offset(arm.Size.X.Scale*1440,arm.Size.Y.Scale*1440,arm.Rotation,247/315,400/474)
				local sx,sy = offset(width,height,angle,309/457,402/898)
				x,y = arm.Position.X.Scale*1440+gx-sx, arm.Position.Y.Scale*1440+gy-sy
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
	end
	local actor = {}
	function actor.play(name, speed)
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "Taunt" or name == "Bulwark" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation, view.Size.X.Scale*1440, view.Size.Y.Scale*1440, view.ImageRectOffset == Vector2.new(motion.regions.Raised[1],motion.regions.Raised[2])}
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
local cues = {Attack=Art.attackCue, Taunt=seconds.Taunt*8/16, Bulwark=seconds.Bulwark*8/16}
function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local badge = if move=="Taunt" then 1 elseif move=="Bulwark" then 2 else 3
	local delayTime = (cues[move] or Art.attackCue)/speed
	task.delay(delayTime,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local part = if badge==2 then src:FindFirstChild("Shield",true) elseif badge==1 then src:FindFirstChild("Arm-fist",true) else nil
		local anchor = part or dest
		local pos = anchor.AbsolutePosition + anchor.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,32,108)
		if badge==1 then
			size = if part then part.AbsoluteSize.Y*.84 else size
			pos += Vector2.new(-.32*size,-.74*size)
		elseif badge==2 and part then
			size = part.AbsoluteSize.Y*1.12
		end
		local v=Art.icon(field,badge)
		v.ZIndex=14
		if badge==2 then v.ImageTransparency=.36 end
		v.Position=UDim2.fromOffset(pos.X,pos.Y)
		v.Size=UDim2.fromOffset(size*.4,size*.4)
		local grow=tween:Create(v,TweenInfo.new(.12/speed,Enum.EasingStyle.Quad),{Size=UDim2.fromOffset(size,size)})
		grow.Completed:Once(function()
			if not v.Parent then return end
			local rise = if badge==1 then .28*size else 0
			local rotate = if badge==2 then 35 else 0
			tween:Create(v,TweenInfo.new(.28/speed),{Position=UDim2.fromOffset(pos.X,pos.Y-rise),Size=UDim2.fromOffset(size*1.16,size*1.16),Rotation=rotate,ImageTransparency=1}):Play()
		end)
		game:GetService("Debris"):AddItem(v,.47/speed)
		grow:Play()
	end)
	return delayTime
end
return Art


