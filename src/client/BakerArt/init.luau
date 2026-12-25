-- Client-side Baker textures shared by the battle and collection screens.
local Art = {}
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
Art.ready = true
local motion = require(script:WaitForChild("Motion"))
local parts, atlas
local users = 0

local function plumPixels()
	local enc = game:GetService("EncodingService")
	local chunks = {}
	for i = 1, 11 do
		chunks[i] = require(script:WaitForChild("Plum" .. i, 8))
	end
	local packed = enc:Base64Decode(buffer.fromstring(table.concat(chunks)))
	local rgba = enc:DecompressBuffer(packed, (Enum :: any).CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == 768*768*4, "Baker atlas has the wrong size")
	return rgba, 768
end
-- The small portrait is cropped into its own image, so lists and summons don't hold the whole atlas.
local cropRegion = require(script.Parent:WaitForChild("CardRegions"))(plumPixels,"Baker portrait")

local function build()
	local rgba = plumPixels()
	local size = Vector2.new(768, 768)
	local img = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Unit sheet Baker"), "Baker image memory unavailable")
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
	view.Name = "BakerVisual"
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

-- Portrait and active actors have independent image lifetimes.
local function portrait(parent, scale)
	local frame = Instance.new("Frame")
	frame.Name = "BakerVisual"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale or 1, scale or 1)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	Instance.new("UIAspectRatioConstraint", frame).AspectRatio = 1
	local rect = motion.regions.Portrait
	local loaded, content, release = pcall(cropRegion, "Plum", "BakerPortrait", {"Plum", rect[1], rect[2], rect[3], rect[4] or rect[3]})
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

-- Keep the ability icon in a small independent crop between battles.
function Art.icon(parent, number, scale)
	if not number or number == 0 then return portrait(parent,scale) end
	local id = if number == 1 then "Bun" else "Heart"
	local rect = motion.regions[id]
	local loaded, content, release = pcall(cropRegion,"Plum",id,{"Plum",rect[1],rect[2],rect[3],rect[4]})
	if not loaded then
		warn(content)
		return nil
	end
	local v = image(parent, content, rect[3], UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	v.Name = id
	v.ImageRectSize = Vector2.zero
	v.Destroying:Once(release)
	return v
end

local cues = { Attack = 12, FreshBread = 15, Regen = 6 }
local launches = { Attack = 8, FreshBread = 10, Regen = 3 }
local seconds = { Idle = 48/24, Attack = 24/24, FreshBread = 36/24, Regen = 16/24, Hit = 12/24 }

local function interpolate(a, b, t)
	return a + (b - a) * t
end

local function turn(a,b,t)
	return a + ((b-a+180)%360-180)*t
end

function Art.actor(parent, scale, manual)
	local battle = false
	local stage = Instance.new("Frame")
	stage.Name = "Brawler"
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
	local layerNames = { [10]="HeartA", [11]="HeartB", [12]="HeartC" }
	for layerIndex, pose in motion.Idle[1] do
		local view = image(stage, parts, 1, UDim2.new(), UDim2.new())
		view.Name = layerNames[layerIndex] or pose[1]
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
			view.Visible = width > 0.5 and not (battle and clip == "Attack" and pose[1] == "Bun" and frame >= 8 and frame < 16)
			view.Size = UDim2.fromScale(width / 1440, height / 1440)
			view.Rotation = angle
		end
	end
	local actor = {}
	function actor.play(name, speed, inBattle)
		if name == "Ability" or name == "Fresh Bread" then name = "FreshBread" end
		if name == "RegenTeamAtStart" then name = "Regen" end
		battle = inBattle == true
		-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Regen" then .04 elseif name == "Hit" then .03 else .095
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
		battle = false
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

function Art.impact(move)
	return (cues[move] or 7)/24
end

function Art.cast(field,src,dest,move,speed)
	speed = math.max(speed or 1, .01)
	local cue=Art.impact(move)/speed
	local launch=(launches[move] or 7)/(24*speed)
	local stage=src:FindFirstChild("Baker")
	if stage and parts and cues[move] then
		-- Match the projectile to the bun on the raised mitt.
		local origin=Vector2.new(384,640)
		for _,p in motion[move][launches[move]+1] do
			if p[1]=="Bun" then
				origin=Vector2.new(p[2],p[3])
				break
			end
		end
		local t0=os.clock()
		local r=if move == "Attack" then motion.regions.Bun else motion.regions.Heart
		local d=math.clamp(stage.AbsoluteSize.X*.18,15,44)
		local treat=image(field,parts,r[3],UDim2.new(),UDim2.fromOffset(d,d))
		acquire(treat)
		treat.ImageRectOffset=Vector2.new(r[1],r[2])
		treat.ImageRectSize=Vector2.new(r[3],r[4])
		treat.ScaleType=Enum.ScaleType.Stretch
		treat.Name="FreshBreadToss"
		treat.ZIndex=21
		treat.Visible=false
		local conn
		conn=run.PreRender:Connect(function()
			local t=(os.clock()-t0-launch)/(cue-launch)
			if t>=1 or not stage.Parent or not dest.Parent or not field.Parent then
				conn:Disconnect()
				treat:Destroy()
				return
			end
			if t<0 then return end
			local start=stage.AbsolutePosition+origin*(stage.AbsoluteSize.X/1440)
			local stop=dest.AbsolutePosition+dest.AbsoluteSize*.5
			local arc=math.sin(math.pi*t)
			local pt=start:Lerp(stop,t)-field.AbsolutePosition
			treat.Position=UDim2.fromOffset(pt.X,pt.Y-arc*d*(if move~="Attack" then 2.0 else .8))
			treat.Rotation=32*t-16
			treat.Visible=true
		end)
		treat.Destroying:Once(function() conn:Disconnect() end)
		game:GetService("Debris"):AddItem(treat,cue+.1)
	end

	task.delay(cue,function()
		if not (parts and field.Parent and src.Parent and dest.Parent) then return end
		local p=dest.AbsolutePosition+dest.AbsoluteSize*.5-field.AbsolutePosition
		local d=math.clamp(dest.AbsoluteSize.Y*.27,14,50)
		local v=image(field,parts,1,UDim2.fromOffset(p.X,p.Y),UDim2.fromOffset(d,d))
		acquire(v)
		v.ZIndex=20
		local r=if move == "Attack" then motion.regions.Bun else motion.regions.Heart
		v.ImageRectOffset=Vector2.new(r[1],r[2])
		v.ImageRectSize=Vector2.new(r[3],r[4])
		v.ScaleType=Enum.ScaleType.Stretch
		tween:Create(v,TweenInfo.new(.24/speed),{Size=UDim2.fromOffset(d*1.55,d*1.55),Rotation=-12,ImageTransparency=1}):Play()
		game:GetService("Debris"):AddItem(v,.30/speed)
	end)
	return cue
end
return Art
