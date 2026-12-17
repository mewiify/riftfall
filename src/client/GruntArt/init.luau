-- Client-side Grunt textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Grunt", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Grunt atlas length")
	local size = Vector2.new(edge, edge)
	local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
	image:WritePixelsBuffer(Vector2.zero, size, rgba)
	textures[key] = image
	return Content.fromObject(image)
end
local ok, parts = pcall(function()
	return decode("Parts", 768)
end)
Art.ready = ok
if not ok then
	for _, texture in textures do texture:Destroy() end
	table.clear(textures)
	warn("Grunt art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "GruntVisual"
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

-- Crop the hair, face and scarf from the resting cutout.
local PORTRAIT = {x=477,y=183,size=519}
local PORTRAIT_LAYERS = {Hair=true,Head=true,Back=true,Scarf=true,Body=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "GruntVisual"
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
	return portrait(parent,scale)
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Grunt"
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
	local alternate=false
	local function draw(i)
		if last==i then return end
		last=i
		for j,p in motion[clip][i+1] do
			local v=layers[j]
			v.Visible=p[4]>.1 and p[5]>.1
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
	function actor.play(move,speed)
		if move=="Attack" then
			if alternate then move="Lunge" end
			alternate=not alternate
		end
		clip=if motion[move] then move else "Idle"
		frame,rate,last=0,speed or 1,-1
		draw(0)
	end
	draw(0)
	local conn=run.PreRender:Connect(function(dt)
		if not stage.Parent or not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then return end
		local old=frame
		frame+=dt*rate*24
		if (clip=="Attack" or clip=="Lunge") and old<7 and frame>=7 then
			draw(7)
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

function Art.impact(_move)
	return 7/24
end

function Art.cast(field,src,dest,move,speed)
	local cue=Art.impact(move)/speed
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
