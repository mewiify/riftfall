-- Client-side Riftwalker textures shared by the battle and collection screens.
local Art = {}
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local images = require(script.Parent:WaitForChild("ArtImages"))
local ok, parts = pcall(function()
	-- Prefer the group asset when the final sheet has been registered.
	local registered, content = pcall(images.content,"Riftwalker","Parts")
	if registered then return content end
	local index = require(script:WaitForChild("Index"))
	local chunks = {}
	for i=1,index.Parts do
		chunks[i] = require(script:WaitForChild("Parts"..i))
	end
	local encoding=game:GetService("EncodingService")
	local pixels=encoding:DecompressBuffer(encoding:Base64Decode(buffer.fromstring(table.concat(chunks))),Enum.CompressionAlgorithm.Zstd)
	local edge=1024
	assert(buffer.len(pixels)==4*edge*edge,"Invalid Riftwalker sheet")
	local size=Vector2.new(edge,edge)
	local sheet=assert(require(script.Parent:WaitForChild("ImageMemory")).create(size,"Unit sheet Riftwalker (kept)"),"Image memory unavailable")
	sheet:WritePixelsBuffer(Vector2.zero,size,pixels)
	Art.sheet=sheet
	return Content.fromObject(sheet)
end)
Art.ready = ok
if not ok then warn("Riftwalker art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "RiftwalkerVisual"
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

-- Crop the eyes and circlet from the resting cutout.
local PORTRAIT = {x=526,y=446,size=402}
local PORTRAIT_LAYERS = {Head=true,Crown=true,Hair=true,Tail=true,Tie=true,Scarf=true,Upper=true,Pauldron=true,Body=true}
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "RiftwalkerVisual"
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
	local key=({"Unravel","RiftTear","VoidStep","RiftPower"})[number] or "RiftPower"
	local r=motion.regions[key]
	local v=image(parent,parts,r[3],UDim2.fromScale(.5,.5),UDim2.fromScale(scale or 1,scale or 1))
	v.ImageRectOffset=Vector2.new(r[1],r[2])
	v.Name=key
	return v
end

-- The first v2 motions. They stay as the fallback until the new sheets are uploaded and registered.
local cues={Attack=10,Unravel=16,RiftTear=18,VoidStep=12}
local releases={Attack=7,Unravel=10,RiftTear=12,VoidStep=8}

local function firstActor(parent, scale, static)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Riftwalker"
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
		v.ZIndex=if p[1]=="Rift" then 1 elseif p[1]=="Shadow" or p[1]=="Arc" then 2 else i+2
		layers[i]=v
	end
	local clip, frame, rate, last = "Idle",0,1,-1
	
	local battle=false
	local function draw(i)
		if last==i then return end
		last=i
		for j,p in motion[clip][i+1] do
			local v=layers[j]
			v.Visible=p[4]>.1 and p[5]>.1 and not (battle and (p[1]=="Flash" or p[1]=="Sigil"))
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

local function firstImpact(move)
	return (cues[move] or 7)/24
end

-- The battle engine resolves each recipient, including the low-health Void Step target.
local function firstCast(field,src,dest,move,speed)
	local cue=firstImpact(move)/speed
	if not (ok and releases[move]) then return cue end
	local debris=game:GetService("Debris")
	local function mark(key,at,w,h,angle)
		local r=motion.regions[key]
		local v=image(field,parts,1,UDim2.fromOffset(at.X,at.Y),UDim2.fromOffset(w,h))
		v.ImageRectOffset=Vector2.new(r[1],r[2])
		v.ImageRectSize=Vector2.new(r[3],r[4])
		v.ScaleType=Enum.ScaleType.Stretch
		v.Name="Riftwalker"..key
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
		if move=="RiftTear" then
			v=mark("Rift",stop,d*.74,d*1.42,14)
		elseif move=="Unravel" then
			v=mark("Sigil",stop,d*.94,d*.94,-35)
		elseif move=="VoidStep" then
			v=mark("Shadow",stop-Vector2.new(d*.28,0),d,d*.69,-12)
			tween:Create(v,TweenInfo.new(cue-launch),{Position=UDim2.fromOffset(stop.X,stop.Y)}):Play()
		else
			v=mark("Arc",stop-Vector2.new(d*.24,0),d*1.12,d*.85,-32)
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

-- Full motion set: 29 moves on a bone rig, with screen-wide effects. See Player.
local Player = require(script:WaitForChild("Player"))
Player.setup(images)
function Art.actor(parent, scale, static)
	if Player.ready then return Player.actor(parent, scale, static) end
	return firstActor(parent, scale, static)
end
function Art.impact(move)
	return if Player.ready then Player.impact(move) else firstImpact(move)
end
function Art.cast(field, src, dest, move, speed)
	if Player.ready then return Player.cast(field, src, dest, move, speed) end
	return firstCast(field, src, dest, move, speed)
end
Art.passive, Art.perform, Art.summon = Player.passive, Player.perform, Player.summon
Art.fall = Player.fall
Art.motion = Player.ready -- the full motion set loaded, not just the first cutout
return Art
