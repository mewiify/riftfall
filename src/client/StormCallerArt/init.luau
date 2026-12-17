-- Client-side StormCaller textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("StormCaller", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid StormCaller atlas length")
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
	warn("StormCaller art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "StormCallerVisual"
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

-- Crop the eyes and lightning crown from the resting cutout.
local PORTRAIT = {x=493,y=351,size=460}
local PORTRAIT_LAYERS = {Head=true,Crown=true,Wake=true,Brow=true,Scarf=true,ArmL=true,ArmR=true,Gem=true,Body=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "StormCallerVisual"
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
	local key=if number==1 then "StaticField" elseif number==2 then "Thunderclap" else "ChainLightning"
	local r=motion.regions[key]
	local v=image(parent,parts,r[3],UDim2.fromScale(.5,.5),UDim2.fromScale(scale or 1,scale or 1))
	v.ImageRectOffset=Vector2.new(r[1],r[2])
	v.Name=key
	return v
end

local cues={Attack=10,StaticField=16,Thunderclap=18,ChainLightning=12}
local releases={Attack=7,StaticField=10,Thunderclap=12,ChainLightning=10}

function Art.actor(parent, scale, static)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "StormCaller"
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
			v.Visible=p[4]>.1 and p[5]>.1 and not (battle and (p[1]=="Flash" or p[1]=="Bolt" or p[1]=="Thunder"))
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
		local release=releases[clip]
		if release and old<release and frame>=release and frame<cue then
			draw(release)
		elseif cue and old<cue and frame>=cue then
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

-- Visuals follow the resolved recipients, including the secondary hits of a normal attack.
function Art.cast(field,src,dest,move,speed)
	local cue=Art.impact(move)/speed
	if not (ok and releases[move]) then return cue end
	local debris=game:GetService("Debris")
	local function mark(key,at,w,h,angle)
		local r=motion.regions[key]
		local v=image(field,parts,1,UDim2.fromOffset(at.X,at.Y),UDim2.fromOffset(w,h))
		v.ImageRectOffset=Vector2.new(r[1],r[2])
		v.ImageRectSize=Vector2.new(r[3],r[4])
		v.ScaleType=Enum.ScaleType.Stretch
		v.Name="Storm"..key
		v.Rotation=angle
		v.ZIndex=21
		debris:AddItem(v,.6/speed)
		return v
	end
	local function alive()
		return field.Parent and src:IsDescendantOf(field) and dest:IsDescendantOf(field)
	end
	local function center(body)
		return body.AbsolutePosition+body.AbsoluteSize*.5-field.AbsolutePosition
	end
	local launch=releases[move]/(24*speed)
	task.delay(launch,function()
		if not alive() then return end
		local stop=center(dest)
		local d=math.clamp(dest.AbsoluteSize.Y,52,210)
		local v
		if move=="Thunderclap" then
			local size=math.max(d*.85,math.min(stop.Y,d*1.7))
			v=mark("Thunder",stop-Vector2.new(0,size*.45),d*.78,size,0)
		elseif move=="StaticField" then
			v=mark("Field",stop,d*1.18,d*.85,-14)
		else
			local start=center(src)
			local stage=src:FindFirstChild("StormCaller")
			if stage and move=="Attack" then
				-- The spark is attached to the animated tip, with the same transform as the grip.
				for _,part in motion.Attack[cues.Attack+1] do
					if part[1]=="Spark" then
						start=stage.AbsolutePosition-field.AbsolutePosition+Vector2.new(part[2],part[3])*(stage.AbsoluteSize.X/1440)
						break
					end
				end
			end
			local delta=stop-start
			v=mark("Bolt",(start+stop)*.5,math.max(1,delta.Magnitude),d*.68,math.deg(math.atan2(delta.Y,delta.X)))
		end
		v.ImageTransparency=.55
		tween:Create(v,TweenInfo.new(cue-launch),{ImageTransparency=0}):Play()
		task.delay(cue-launch,function()
			if v.Parent then tween:Create(v,TweenInfo.new(.22/speed),{ImageTransparency=1}):Play() end
		end)
	end)
	task.delay(cue,function()
		if not alive() then return end
		local d=math.clamp(dest.AbsoluteSize.Y*.64,25,100)
		local v=mark("Flash",center(dest),d,d,0)
		tween:Create(v,TweenInfo.new(.24/speed),{Size=UDim2.fromOffset(d*1.55,d*1.55),Rotation=-28,ImageTransparency=1}):Play()
	end)
	return cue
end
return Art
