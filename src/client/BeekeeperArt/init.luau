-- Client-side Beekeeper textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Beekeeper", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Beekeeper atlas length")
	local size = Vector2.new(edge, edge)
	local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
	image:WritePixelsBuffer(Vector2.zero, size, rgba)
	textures[key] = image
	return Content.fromObject(image)
end
local ok, parts = pcall(function()
	return decode("Parts", 832)
end)
Art.ready = ok
if not ok then
	for _, texture in textures do texture:Destroy() end
	table.clear(textures)
	warn("Beekeeper art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "BeekeeperVisual"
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

-- Crop the face and ringlets from the resting cutout.
local PORTRAIT = {x=429,y=244,size=647}
local PORTRAIT_LAYERS = {Head=true,Hat=true,AntennaL=true,AntennaR=true,Back=true,Fringe=true,LockL=true,LockR=true,Body=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "BeekeeperVisual"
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

local motion = require(script:WaitForChild("Motion"))

function Art.icon(parent, number, scale)
	if not ok then return nil end
	if not number or number == 0 then return portrait(parent,scale) end
	local key=({"Swarm","SpreadPoison","SpreadPoison"})[number]
	if not key then return nil end
	local r=motion.regions[key]
	local v=image(parent,parts,r[3],UDim2.fromScale(.5,.5),UDim2.fromScale(scale or 1,scale or 1))
	v.ImageRectOffset=Vector2.new(r[1],r[2])
	v.Name=key
	return v
end

local cues={Attack=10,Swarm=16}

function Art.actor(parent, scale, static)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Beekeeper"
	stage.BackgroundTransparency = 1
	stage.AnchorPoint = Vector2.new(.5,.5)
	stage.Size = UDim2.fromScale(scale or 1,scale or 1)
	stage.Position = UDim2.fromScale(.5,.5)
	Instance.new("UIAspectRatioConstraint",stage).AspectRatio=1
	stage.Parent=parent
	local layers = {}
	for i,p in motion.Idle[1] do
		local v=image(stage,parts,1,UDim2.new(),UDim2.new())
		v.Name=p[1]
		v.ScaleType=Enum.ScaleType.Stretch
		v.ZIndex=i
		layers[i]=v
	end
	local clip, frame, rate, last = "Idle",0,1,-1
	
	local battle=false
	local function draw(i)
		if last==i then return end
		last=i
		for j,p in motion[clip][i+1] do
			local v=layers[j]
			v.Visible=p[4]>.1 and p[5]>.1 and not (battle and (p[1]=="Flash" or p[1]:sub(1,3)=="Bee"))
			if not v.Visible then continue end
			local r=motion.regions[p[1]]
			v.ImageRectOffset=Vector2.new(r[1],r[2])
			v.ImageRectSize=Vector2.new(r[3],r[4])
			v.Size=UDim2.fromScale(p[4]/1440,p[5]/1440)
			v.Position=UDim2.fromScale(p[2]/1440,p[3]/1440)
			v.Rotation=p[6]
		end
	end
	local actor={}
	function actor.play(move,speed,inBattle)
		battle=inBattle==true
		clip=if motion[move] then move else "Idle"
		frame,rate,last=0,speed or 1,-1
		draw(0)
	end
	draw(0)
	if static then return actor end
	local conn=run.PreRender:Connect(function(dt)
		if not stage.Parent or not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then return end
		local old=frame
		frame+=dt*rate*24
		local cue=cues[clip]
		if cue and old<cue and frame>=cue then
			draw(cue)
		elseif frame>=#motion[clip] then
			if clip=="Idle" then
				frame%=#motion.Idle
				draw(math.floor(frame))
			else
				actor.play("Idle",1)
			end
		else
			draw(math.floor(frame))
		end
	end)
	stage.Destroying:Once(function() conn:Disconnect() end)
	return actor
end

function Art.impact(move)
	return (cues[move] or 7)/24
end

function Art.cast(field,src,dest,move,speed)
	local cue=Art.impact(move)/speed
	local launch=(if move=="Swarm" then 10 else 6)/(24*speed)
	local stage=src:FindFirstChild("Beekeeper")
	if stage and ok and cues[move] then
		-- Each damage event gets its own flight. Use the baked dipper position at release.
		local index=if move=="Swarm" then 11 else 7
		local origin=Vector2.new(1000,600)
		for _,p in motion[move][index] do
			if p[1]=="Staff" then
				local angle=math.rad(p[6])
				local off=Vector2.new(79,-139)*.826
				origin=Vector2.new(p[2]+off.X*math.cos(angle)-off.Y*math.sin(angle),p[3]+off.X*math.sin(angle)+off.Y*math.cos(angle))
				break
			end
		end
		local t0=os.clock()
		local r=motion.regions.BeeA
		local d=math.clamp(stage.AbsoluteSize.X*.18,15,44)
		local bee=image(field,parts,r[3],UDim2.new(),UDim2.fromOffset(d,d))
		bee.ImageRectOffset=Vector2.new(r[1],r[2])
		bee.ImageRectSize=Vector2.new(r[3],r[4])
		bee.Name="NectarBee"
		bee.ZIndex=21
		bee.Visible=false
		local conn
		conn=run.PreRender:Connect(function()
			local t=(os.clock()-t0-launch)/(cue-launch)
			if t>=1 or not stage.Parent or not dest.Parent or not field.Parent then
				conn:Disconnect()
				bee:Destroy()
				return
			end
			if t<0 then return end
			local start=stage.AbsolutePosition+origin*(stage.AbsoluteSize.X/1440)
			local stop=dest.AbsolutePosition+dest.AbsoluteSize*.5
			local arc=math.sin(math.pi*t)
			local pt=start:Lerp(stop,t)-field.AbsolutePosition
			bee.Position=UDim2.fromOffset(pt.X,pt.Y-arc*d*(if move=="Swarm" then 2.0 else .8))
			bee.Rotation=math.deg(math.atan2(stop.Y-start.Y,stop.X-start.X))+40*t-20
			bee.Visible=true
		end)
		bee.Destroying:Once(function() conn:Disconnect() end)
		game:GetService("Debris"):AddItem(bee,cue+.1)
	end
	
	task.delay(cue,function()
		if not (ok and field.Parent and src.Parent and dest.Parent) then return end
		local p=dest.AbsolutePosition+dest.AbsoluteSize*.5-field.AbsolutePosition
		local d=math.clamp(dest.AbsoluteSize.Y*.64,25,100)
		local v=image(field,parts,1,UDim2.fromOffset(p.X,p.Y),UDim2.fromOffset(d,d))
		v.ZIndex=20
		local r=motion.regions.Flash
		v.ImageRectOffset=Vector2.new(r[1],r[2])
		v.ImageRectSize=Vector2.new(r[3],r[4])
		v.ScaleType=Enum.ScaleType.Stretch
		tween:Create(v,TweenInfo.new(.24/speed),{Size=UDim2.fromOffset(d*1.55,d*1.55),Rotation=-28,ImageTransparency=1}):Play()
		game:GetService("Debris"):AddItem(v,.30/speed)
	end)
	return cue
end
return Art
