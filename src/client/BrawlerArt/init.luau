-- Client-side Brawler textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Brawler", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Brawler atlas length")
	local size = Vector2.new(edge, edge)
	local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
	image:WritePixelsBuffer(Vector2.zero, size, rgba)
	textures[key] = image
	return Content.fromObject(image)
end
local ok, parts, icons = pcall(function()
	return decode("Parts", 1024), decode("Icons", 256)
end)
Art.ready = ok
if not ok then
	for _, object in textures do object:Destroy() end
	table.clear(textures)
	warn("Brawler art unavailable. Using the original controls. ", parts)
end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "BrawlerVisual"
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

-- Crop the head, plume and collar from the resting cutout.
local PORTRAIT = {x=506,y=239,size=549}
local PORTRAIT_LAYERS = {Plume=true, Head=true, Costume=true, ["Shoulder-left"]=true, ["Shoulder-right"]=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "BrawlerVisual"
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

-- 0 portrait, 1 punch, 2 fury, 3 slam
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end

	local view = image(parent, icons, 128, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 128, math.floor(number / 2) * 128)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.72, Fury = 0.8, Slam = 0.88, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

local pivots = {Forearm={78/216,86/298}, Raise={83/192,298/365}, Punch={88/447,123/248}, SlamFist={106/246,76/490}}
local function offset(w,h,angle,u,v)
	local dx,dy = (u-.5)*w,(v-.5)*h
	local c,s = math.cos(math.rad(angle)),math.sin(math.rad(angle))
	return c*dx-s*dy, s*dx+c*dy
end
local function turn(a,b,t)
	return a + ((b-a+180)%360-180)*t
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Brawler"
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
	local armPose = "Forearm"
	local previous, blendTime = {}, 0
	local function draw()
		local elbowX,elbowY = 0,0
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
			if view.Name == "Forearm" then armPose = pose[1] end
			-- Switch the fist drawing at the elbow without stretching the wrist.
			if view.Name == "Forearm" and pose[1] ~= nextPose[1] then nextPose = pose end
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
			if weight < 1 and from and (view.Name ~= "Forearm" or from[4] == armPose) then
				x = interpolate(from[1],x,weight)
				y = interpolate(from[2],y,weight)
				angle = turn(from[3],angle,weight)
				width = interpolate(from[5],width,weight)
				height = interpolate(from[6],height,weight)
			end
			-- Reattach at the interpolated elbow even when switching drawings mid-frame.
			if view.Name == "Upper" then
				local dx,dy = offset(width,height,angle,56/157,202/225)
				elbowX,elbowY = x+dx,y+dy
			elseif view.Name == "Forearm" then
				local uv = pivots[armPose]
				local dx,dy = offset(width,height,angle,uv[1],uv[2])
				x,y = elbowX-dx,elbowY-dy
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
		blendTime = if name == "Attack" or name == "Fury" or name == "Slam" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation, armPose, view.Size.X.Scale*1440, view.Size.Y.Scale*1440}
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


-- Visual variants only. StrongWhileHurt scales continuously in BattleEngine.
function Art.variant(hp, maxHp)
	local fraction = math.clamp(hp / math.max(maxHp,1),0,1)
	if fraction <= .50 then return "Slam" end
	if fraction <= .75 then return "Fury" end
	return "Attack"
end

local contact = { Attack = seconds.Attack*7/16, Fury = seconds.Fury*8/16, Slam = seconds.Slam*8/16 }
function Art.impact(move)
	return contact[move] or contact.Attack
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local delay = Art.impact(move)/speed
	task.delay(delay,function()
		if not field.Parent or not src.Parent or not dest.Parent or field == src then return end
		local slam = move == "Slam"
		local center = dest.AbsolutePosition + dest.AbsoluteSize*Vector2.new(.5,if slam then .78 else .48) - field.AbsolutePosition
		local extent = math.clamp(dest.AbsoluteSize.Y,32,140) * (if slam then 1.6 else 1.15)
		local view = Art.icon(field,if slam then 3 elseif move == "Fury" then 2 else 1)
		view.ZIndex = 14
		view.Position = UDim2.fromOffset(center.X,center.Y)
		view.Size = UDim2.fromOffset(extent*.52,extent*.52)
		view.Rotation = if slam then 0 else -48
		tween:Create(view,TweenInfo.new(.24/speed,Enum.EasingStyle.Quad),{
			Rotation = if slam then 0 else 72, Size = UDim2.fromOffset(extent*1.3,extent*1.3)
		}):Play()
		tween:Create(view,TweenInfo.new(.15/speed,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.1/speed),{ImageTransparency=1}):Play()
		game:GetService("Debris"):AddItem(view,.29/speed)
	end)
	return delay
end
return Art
