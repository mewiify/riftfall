-- Client-side Alchemist textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Alchemist", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Alchemist atlas length")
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
	for _, texture in textures do texture:Destroy() end
	table.clear(textures)
	warn("Alchemist art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "AlchemistVisual"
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

-- Crop the hair and spectacles from the resting cutout.
local PORTRAIT = {x=374,y=178,size=657}
local PORTRAIT_LAYERS = {Hair=true,Head=true,Back=true,Costume=true,["Locks-left"]=true,["Locks-right"]=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "AlchemistVisual"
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

-- 0 portrait, 1 Catalyst, 2 Toxic Cloud, 3 heal, 4 splash
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end
	number %= 4

	local view = image(parent, icons, 128, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 128, math.floor(number / 2) * 128)
	return view
end

local motion = require(script:WaitForChild("Motion"))
local seconds = { Idle = 2.4, Attack = 0.72, Catalyst = 0.88, ToxicCloud = 1.04, Hit = 0.48 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

-- Both arm drawings share shoulder sockets in the torso.
local sockets = {
	Near = {131/482,105/625,263/312,81/320},
	Far = {356/482,137/625,45/292,49/327},
	CastNear = {131/482,105/625,62/319,55/269},
	CastFar = {356/482,137/625,252/310,52/266},
}
local function offset(w,h,angle,u,v)
	local dx,dy=(u-.5)*w,(v-.5)*h
	local a=math.rad(angle)
	return dx*math.cos(a)-dy*math.sin(a), dx*math.sin(a)+dy*math.cos(a)
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Alchemist"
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
		local torso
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
			local socket = sockets[pose[1]]
			local bottle = view.Name == "Violet" or view.Name == "Ruby"
			if (socket and nextPose[1] ~= pose[1]) or (bottle and (pose[4] == 0) ~= (nextPose[4] == 0)) then nextPose = pose end
			-- Expressions only switch the atlas rectangle. Keep following the moving head.
			local rect = motion.regions[pose[1]]
			local same = view.ImageRectOffset == Vector2.new(rect[1],rect[2])
			view.ImageRectOffset = Vector2.new(rect[1], rect[2])
			view.ImageRectSize = Vector2.new(rect[3], rect[4])
			local x = interpolate(pose[2], nextPose[2], alpha)
			local y = interpolate(pose[3], nextPose[3], alpha)
			local width = interpolate(pose[4], nextPose[4], alpha)
			local height = interpolate(pose[5], nextPose[5], alpha)
			local angle = interpolate(pose[6], nextPose[6], alpha)
			local from = previous[i]
			if weight < 1 and from and (not socket or same) and not bottle and view.Name ~= "Seal" then
				x = interpolate(from[1],x,weight)
				y = interpolate(from[2],y,weight)
				angle = interpolate(from[3],angle,weight)
				width = interpolate(from[4],width,weight)
				height = interpolate(from[5],height,weight)
			end
			if view.Name == "Costume" then
				torso = {x,y,width,height,angle}
			elseif socket and torso then
				local sx,sy = offset(torso[3],torso[4],torso[5],socket[1],socket[2])
				local dx,dy = offset(width,height,angle,socket[3],socket[4])
				x,y = torso[1]+sx-dx,torso[2]+sy-dy
			end
			view.Visible = width > .5 and height > .5
			view.Position = UDim2.fromScale(x / 1440, y / 1440)
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
	end
	local actor = {}
	function actor.play(name, speed)
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "Catalyst" or name == "ToxicCloud" then .095 else .045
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


local cues = {Attack=.315,Catalyst=.44,ToxicCloud=.65}
function Art.impact(move)
	return (cues[move] or cues.Attack) + (if move=="Attack" then .16 else 0)
end

local function sprite(field, n, pos, d, speed)
	local v=Art.icon(field,n)
	v.ZIndex=18
	v.Position=UDim2.fromOffset(pos.X,pos.Y)
	v.Size=UDim2.fromOffset(d,d)
	game:GetService("Debris"):AddItem(v,1.4/speed)
	return v
end

local function burst(field,n,pos,d,speed)
	local v=sprite(field,n,pos,d*.66,speed)
	local rise=if n==3 then d*.48 else d*.09
	tween:Create(v,TweenInfo.new(.42/speed,Enum.EasingStyle.Quad),{
		Rotation=if n==1 then 65 else -12,
		Position=UDim2.fromOffset(pos.X,pos.Y-rise),
		Size=UDim2.fromOffset(d*1.46,d*1.46), ImageTransparency=1,
	}):Play()
	game:GetService("Debris"):AddItem(v,.46/speed)
end

function Art.heal(field,dest,speed)
	task.delay(cues.Catalyst/speed,function()
		if ok and field.Parent and dest.Parent then
			burst(field,3,dest.AbsolutePosition+dest.AbsoluteSize*.5-field.AbsolutePosition,math.clamp(dest.AbsoluteSize.Y*.83,26,120),speed)
		end
	end)
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local preview = src==dest and src==field
	local function center(v)
		return v.AbsolutePosition+v.AbsoluteSize*.5-field.AbsolutePosition
	end
	task.delay((cues[move] or cues.Attack)/speed,function()
		if not (field.Parent and src.Parent and dest.Parent) then return end
		local d=if preview then field.AbsoluteSize.Y*.26 else math.clamp(dest.AbsoluteSize.Y*.87,26,128)
		local finish=if preview then field.AbsoluteSize*Vector2.new(.79,.42) else center(dest)
		if move=="ToxicCloud" then
			burst(field,2,finish,d*1.48,speed)
		elseif move=="Catalyst" then
			burst(field,1,finish,d*1.2,speed)
			if preview then burst(field,3,field.AbsoluteSize*Vector2.new(.36,.58),d,speed) end
		else
			local arm=src:FindFirstChild("Near",true)
			local start=if arm then center(arm)-arm.AbsoluteSize*.18 else center(src)
			local splash=sprite(field,4,start,d*.65,speed)
			local flight=tween:Create(splash,TweenInfo.new(.16/speed,Enum.EasingStyle.Linear),{
				Position=UDim2.fromOffset(finish.X,finish.Y),Rotation=160,
			})
			flight.Completed:Once(function(state)
				splash:Destroy()
				if state==Enum.PlaybackState.Completed and field.Parent and dest.Parent then burst(field,4,finish,d,speed) end
			end)
			flight:Play()
		end
	end)
	return Art.impact(move)/speed
end
return Art
