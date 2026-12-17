-- Client-side Skater textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Skater", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Skater atlas length")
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
	warn("Skater art unavailable. Using the original controls. ", parts)
end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "SkaterVisual"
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

-- Crop the head, curls and goalie mask from the resting cutout.
local PORTRAIT = {x=457,y=206,size=607}
local PORTRAIT_LAYERS = {["Hair-back"]=true, Head=true, ["Hair-front"]=true, Mask=true, Costume=true, ["Catcher"]=true, ["Blocker"]=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "SkaterVisual"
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

-- 0 portrait, 1 puck, 2 Chill, 3 ice
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end

	local view = image(parent, icons, 128, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 128, math.floor(number / 2) * 128)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.72, Glide = 0.80, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Skater"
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
	local drawings = {}
	local function offset(view, u, v)
		local angle = math.rad(view.Rotation)
		local x,y = view.Size.X.Scale*(u-.5),view.Size.Y.Scale*(v-.5)
		return Vector2.new(x*math.cos(angle)-y*math.sin(angle),x*math.sin(angle)+y*math.cos(angle))
	end
	local function join(child,cu,cv,parent,pu,pv)
		local p = Vector2.new(parent.Position.X.Scale,parent.Position.Y.Scale) + offset(parent,pu,pv) - offset(child,cu,cv)
		child.Position = UDim2.fromScale(p.X,p.Y)
	end
	local stick = stage:FindFirstChild("Stick")
	local blocker = stage:FindFirstChild("Blocker")
	local catcher = stage:FindFirstChild("Catcher")
	local activeGrip = false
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
			drawings[i] = pose[1]
			if view == catcher then activeGrip = pose[1] == "Grip" end
			-- Switch the whole arm at the shoulder without stretching the bent sleeve.
			if ((view == catcher or view == blocker) and pose[1] ~= nextPose[1])
				or (view == stick and (pose[4] == 0) ~= (nextPose[4] == 0)) then nextPose = pose end
			-- Expressions only switch the atlas rectangle. Keep following the moving head.
			local rect = motion.regions[pose[1]]
			view.ImageRectOffset = Vector2.new(rect[1], rect[2])
			view.ImageRectSize = Vector2.new(rect[3], rect[4])
			local x = interpolate(pose[2], nextPose[2], alpha)
			local y = interpolate(pose[3], nextPose[3], alpha)
			local width = interpolate(pose[4], nextPose[4], alpha)
			local height = interpolate(pose[5], nextPose[5], alpha)
			local angle = pose[6] + ((nextPose[6]-pose[6]+180)%360-180)*alpha
			local from = previous[i]
			if weight < 1 and from and (from[4] == pose[1] or view.Name == "Head") and (view ~= stick or from[5] > 0) then
				x = interpolate(from[1],x,weight)
				y = interpolate(from[2],y,weight)
				angle = from[3] + ((angle-from[3]+180)%360-180)*weight
				width = interpolate(from[5],width,weight)
				height = interpolate(from[6],height,weight)
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Visible = width > 0.5
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
		-- Solve the grip again after interpolation to keep the tape under both gloves.
		if stick.Visible then
			join(stick,274/795,323/669,blocker,148/288,293/415)
			if activeGrip then join(catcher,317/372,186/254,stick,468/795,563/669) end
		end
	end
	local actor = {}
	function actor.play(name, speed)
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "Glide" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation, drawings[i], view.Size.X.Scale*1440, view.Size.Y.Scale*1440}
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


local releases = { Attack = seconds.Attack*7/16, Glide = seconds.Glide*7/16 }
local travel = .2
function Art.impact(move)
	return (releases[move] or releases.Attack) + travel
end

-- Only the combat event grants Chill. Keep the puck impact separate for finishing hits.
function Art.chill(field,dest,move,speed)
	if not ok then return end
	task.delay(Art.impact(move)/speed,function()
		if not field.Parent or not dest.Parent then return end
		local center = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,36,130)
		local v = Art.icon(field,2)
		v.ZIndex = 16
		v.Position = UDim2.fromOffset(center.X,center.Y)
		v.Size = UDim2.fromOffset(size*.36,size*.36)
		v.Rotation = -35
		tween:Create(v,TweenInfo.new(.32/speed,Enum.EasingStyle.Quad),{
			Size=UDim2.fromOffset(size*.76,size*.76), Rotation=15,
			Position=UDim2.fromOffset(center.X,center.Y-size*.59)
		}):Play()
		tween:Create(v,TweenInfo.new(.18/speed,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.21/speed),{ImageTransparency=1}):Play()
		game:GetService("Debris"):AddItem(v,.42/speed)
	end)
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local cue = releases[move] or releases.Attack
	task.delay(cue/speed,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local finish = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,30,106)*.95
		local hand = src:FindFirstChild(if move == "Glide" then "Skates" else "Stick",true)
		local start = src.AbsolutePosition + src.AbsoluteSize*.5 - field.AbsolutePosition
		if hand and hand:IsA("ImageLabel") then
			local angle = math.rad(hand.Rotation)
			start = hand.AbsolutePosition + hand.AbsoluteSize*.5 - field.AbsolutePosition
			local x = hand.AbsoluteSize.X*(if move == "Glide" then .26 else .41)
			local y = hand.AbsoluteSize.Y*(if move == "Glide" then .1 else .37)
			start += Vector2.new(x*math.cos(angle)-y*math.sin(angle),x*math.sin(angle)+y*math.cos(angle))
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
			local arc = size*.36
			local p = start:Lerp(finish,t)-Vector2.new(0,arc*t*(1-t))
			v.Rotation = math.deg(math.atan2(finish.Y-start.Y-arc*(1-2*t),finish.X-start.X))
			v.Position = UDim2.fromOffset(p.X,p.Y)
			if t >= 1 then
				c:Disconnect()
				v.ImageRectOffset = Vector2.new(128,128)
				v.Rotation = 0
				tween:Create(v,TweenInfo.new(.24/speed),{ImageTransparency=1,Size=UDim2.fromOffset(size*1.32,size*1.32)}):Play()
				game:GetService("Debris"):AddItem(v,.27/speed)
			end
		end)
	end)
	return (cue+travel)/speed
end
return Art
