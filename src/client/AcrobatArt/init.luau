-- Client-side Acrobat textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local uploads = require(script.Parent:WaitForChild("ArtImages"))
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local uploaded = uploads.content("Acrobat", key)
	if uploaded then return uploaded end
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Acrobat atlas length")
	local size = Vector2.new(edge, edge)
	local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
	image:WritePixelsBuffer(Vector2.zero, size, rgba)
	textures[key] = image
	return Content.fromObject(image)
end
local ok, parts = pcall(function()
	return decode("Parts", 704)
end)
Art.ready = ok
if not ok then
	for _, texture in textures do texture:Destroy() end
	table.clear(textures)
	warn("Acrobat art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "AcrobatVisual"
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

-- Crop the hat, face and hair from the resting cutout.
local PORTRAIT = {x=414,y=230,size=636}
local PORTRAIT_LAYERS = {Head=true,Hat=true,StarL=true,StarR=true,Back=true,Fringe=true,LockL=true,LockR=true,Body=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "AcrobatVisual"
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
	local key=({"RibbonDance","JumpToBack","JumpToBack"})[number]
	if not key then return nil end
	local r=motion.regions[key]
	local v=image(parent,parts,r[3],UDim2.fromScale(.5,.5),UDim2.fromScale(scale or 1,scale or 1))
	v.ImageRectOffset=Vector2.new(r[1],r[2])
	v.Name=key
	return v
end

local cues={Attack=10,RibbonDance=16}

-- The atlas bake adjusts scale and the foot anchor. Measure in those coordinates.
local aimPoints={}
for move,cue in cues do
	local sum=Vector2.zero
	local count=0
	for _,p in motion[move][cue+1] do
		if p[1]=="Blue" or (move=="RibbonDance" and p[1]=="Red") then
			sum+=Vector2.new(p[2],p[3])
			count+=1
		end
	end
	aimPoints[move]=sum/count
end

function Art.actor(parent, scale, static)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Acrobat"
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
	
	local target
	local function draw(i)
		if last==i then return end
		last=i
		local offset
		local dance=clip=="RibbonDance"
		if target and target.Parent and stage.AbsoluteSize.X>0 and cues[clip] then
			local center=target.AbsolutePosition+target.AbsoluteSize*.5
			local aim=aimPoints[clip]
			offset=(center-stage.AbsolutePosition)*(1440/stage.AbsoluteSize.X)-aim
		end
		for j,p in motion[clip][i+1] do
			local v=layers[j]
			v.Visible=p[4]>.1 and p[5]>.1
			if not v.Visible then continue end
			local r=motion.regions[p[1]]
			v.ImageRectOffset=Vector2.new(r[1],r[2])
			v.ImageRectSize=Vector2.new(r[3],r[4])
			v.Size=UDim2.fromScale(p[4]/1440,p[5]/1440)
			local x,y=p[2],p[3]
			local red=p[1]=="Red"
			if offset and p[1]=="Flash" then
				v.Visible=false
			elseif offset and (p[1]=="Blue" or p[1]=="Stream" or (red and dance)) then
				-- Extend each flight arc only between release and catch.
				local start=if not dance then 6 elseif red then 5 else 9
				local stop=if not dance then 22 elseif red then 31 else 27
				local contact=cues[clip]
				local t=math.clamp(math.min((i-start)/(contact-start),(stop-i)/(stop-contact)),0,1)
				local amount=t*t*(3-2*t)
				x+=offset.X*amount
				y+=offset.Y*amount
			end
			v.Position=UDim2.fromScale(x/1440,y/1440)
			v.Rotation=p[6]
		end
	end
	local actor={}
	function actor.target(body) target=body end
	function actor.play(move,speed)
		target=nil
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
