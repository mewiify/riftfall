-- Client-side Duelist textures shared by the battle and collection screens.
local Art = {}
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
Art.ready = true
local motion = require(script:WaitForChild("Motion"))
local parts, atlas
local users = 0

local function rosePixels()
	local enc = game:GetService("EncodingService")
	local chunks = {}
	local index = require(script:WaitForChild("Index"))
	for i = 1, index.Parts do
		chunks[i] = require(script:WaitForChild("Parts" .. i, 8))
	end
	local packed = enc:Base64Decode(buffer.fromstring(table.concat(chunks)))
	local rgba = enc:DecompressBuffer(packed, (Enum :: any).CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == 1024*1024*4, "Duelist atlas has the wrong size")
	return rgba, 1024
end
-- The small portrait is cropped into its own image, so lists and summons don't hold the whole atlas.
local cropRegion = require(script.Parent:WaitForChild("CardRegions"))(rosePixels,"Duelist icon")

local function build()
	local rgba = rosePixels()
	if atlas then return end -- Another actor may have finished while the modules loaded.
	local size = Vector2.new(1024, 1024)
	local img = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Unit sheet Duelist"), "Duelist image memory unavailable")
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
	view.Name = "DuelistVisual"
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


local iconKeys = {"EnGarde","Flurry","StrikeBack","Attack"}
function Art.icon(parent, number, scale)
	local key = if not number or number == 0 then "Face" else iconKeys[number] or "StrikeBack"
	local r = motion.regions[key]
	local ok, content, release = pcall(cropRegion, "Parts", key, {"Parts", r[1], r[2], r[3], r[4]})
	if not ok then
		warn(content)
		return nil
	end
	local v = image(parent, content, 0, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	v.Name = if key == "Face" then "DuelistVisual" else key
	v.Destroying:Once(release)
	return v
end

local cues={Attack=10,EnGarde=16,Flurry=9,StrikeBack=6}
local releases={Attack=7,EnGarde=9,Flurry=6,StrikeBack=3}

function Art.actor(parent, scale, static)
	local stage = Instance.new("Frame")
	if not acquire(stage) then
		stage:Destroy()
		return nil
	end
	stage.Name = "Duelist"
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
		v.ZIndex=if p[1]=="Thorns" or p[1]=="Petals" then 1 else i+2
		layers[i]=v
	end
	local clip, frame, rate, last = "Idle",0,1,-1
	
	local battle=false
	local function draw(i)
		if last==i then return end
		last=i
		for j,p in motion[clip][i+1] do
			local v=layers[j]
			v.Visible=p[4]>.1 and p[5]>.1 and not (battle and p[1]=="Flash")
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
		if move=="En Garde" then move="EnGarde" end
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
		if clip=="Flurry" and old>=9 then
			cue=if old<15 then 15 else 21
			release=cue-3
		end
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

-- Later thrusts have their own contact frames, including blocked hits.
function Art.impact(move,number)
	local offset=if move=="Flurry" then 6*math.clamp((number or 1)-1,0,2) else 0
	return ((cues[move] or 7)+offset)/24
end

function Art.cast(field,src,dest,move,speed,number)
	local cue=Art.impact(move,number)/speed
	if not releases[move] or move=="EnGarde" then return cue end
	local debris=game:GetService("Debris")
	-- Hold the atlas through delayed hits, even if the source leaves the field.
	local owner = Instance.new("Folder")
	if not acquire(owner) then
		owner:Destroy()
		return cue
	end
	owner.Name = "DuelistEffects"
	owner.Parent = field
	debris:AddItem(owner, cue + .8/speed)
	local function mark(key,at,w,h,angle)
		local r=motion.regions[key]
		local v=image(field,parts,1,UDim2.fromOffset(at.X,at.Y),UDim2.fromOffset(w,h))
		v.ImageRectOffset=Vector2.new(r[1],r[2])
		v.ImageRectSize=Vector2.new(r[3],r[4])
		v.ScaleType=Enum.ScaleType.Stretch
		v.Name="Duelist"..key
		v.Rotation=angle
		v.ZIndex=21
		debris:AddItem(v,.6/speed)
		return v
	end
	local function alive()
		-- Practice uses a sibling Effects frame above Field.
		local arena=if field.Name=="Effects" then field.Parent else field
		return owner.Parent and field.Parent and src:IsDescendantOf(arena) and dest:IsDescendantOf(arena)
	end
	local function center(body)
		return body.AbsolutePosition+body.AbsoluteSize*.5-field.AbsolutePosition
	end
	local launch=cue-3/(24*speed)
	task.delay(launch,function()
		if not alive() then return end
		local stop=center(dest)
		local d=math.clamp(dest.AbsoluteSize.Y,52,210)
		local angle=if number==2 then 16 elseif number==3 then -3 else -12
		local v=mark("Trails",stop-Vector2.new(d*.22,0),d*1.08,d*.52,angle)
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
