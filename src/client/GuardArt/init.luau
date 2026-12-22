-- Client-side Guard textures shared by the battle and collection screens. He moves on a bone rig
-- (Player, Rig, Clips) cut from the Black Tower atlas; see art/HeroSheets/Guard/Motion.
local Art = {}
local tween = game:GetService("TweenService")
local images = require(script.Parent:WaitForChild("ArtImages"))
local ok, icons = pcall(function()
	return images.content("Guard", "Icons")
end)
Art.ready = ok
local motion = require(script:WaitForChild("Motion"))
local Player = require(script:WaitForChild("Player"))
local Fx = require(script:WaitForChild("Fx"))
local parts, atlas
local users = 0

local function towerPixels()
	local enc = game:GetService("EncodingService")
	local chunks = {}
	for i = 1, 9 do
		chunks[i] = require(script:WaitForChild("Tower" .. i, 8))
	end
	local packed = enc:Base64Decode(buffer.fromstring(table.concat(chunks)))
	local rgba = enc:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == 896*896*4, "Guard atlas has the wrong size")
	return rgba, 896
end
-- The small portrait is cropped into its own image, so lists and summons don't hold the whole atlas.
local cropRegion = require(script.Parent:WaitForChild("CardRegions"))(towerPixels,"Guard portrait")

local function build()
	local rgba = towerPixels()
	Fx.paint(rgba, 896) -- dust, sparks and glints go in the atlas's empty corner
	local size = Vector2.new(896, 896)
	local img = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Unit sheet Guard"), "Guard image memory unavailable")
	img:WritePixelsBuffer(Vector2.zero, size, rgba)
	atlas, parts = img, Content.fromObject(img)
end

local function acquire(view)
	if not atlas then
		local loaded, err = pcall(build)
		if not loaded then warn(err) return false end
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
	view.Name = "GuardVisual"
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

-- The visor is the focal point of the small battle portrait.
local function portrait(parent, scale)
	local frame = Instance.new("Frame")
	frame.Name = "GuardVisual"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale or 1, scale or 1)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	Instance.new("UIAspectRatioConstraint", frame).AspectRatio = 1
	local rect = motion.regions.Portrait
	local loaded, content, release = pcall(cropRegion, "Tower", "GuardPortrait", {"Tower", rect[1], rect[2], rect[3], rect[4] or rect[3]})
	if not loaded then warn(content) frame:Destroy() return nil end
	local v = image(frame, content, rect[3], UDim2.fromScale(.5,.5), UDim2.fromScale(1,1))
	v.ImageRectSize = Vector2.zero -- the crop is the whole image
	frame.Destroying:Once(release)
	frame.Parent = parent
	return frame
end

-- 0 portrait, 1 Protect, 2 impact, 3 kite shield
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end

	if number == 3 then number = 0 end
	local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
	return view
end

-- The full figure. play(move, speed) runs any clip in Clips; static actors are posed with sample().
function Art.actor(parent, scale, static)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Guard"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromScale(scale or 1, scale or 1)
	stage.BackgroundTransparency = 1
	Instance.new("UIAspectRatioConstraint", stage).AspectRatio = 1
	if not acquire(stage) then stage:Destroy() return nil end
	stage.Parent = parent
	return Player.actor(stage, parts, parent, static)
end

-- Seconds from the start of a move to its hit.
Art.impact = Player.impact
Art.attackCue = Player.impact("Attack")

-- A move with no target, played with its own effects: BattleEnter, Victory, LevelUp and so on.
function Art.perform(_field, source, move, speed)
	local actor = Player.find(source)
	if actor then actor.play(move, speed or 1, true) end
	return function() end
end

-- Place the effect on the actual recipient from the server's shieldGain or damage event. The bash
-- carries him to the target; the ward lands on the ally.
function Art.cast(field,src,dest,move,speed)
	speed = speed or 1
	local protect = move == "Protect"
	local actor = Player.find(src)
	if actor and not protect and dest ~= src then actor.aim(field, dest) end
	local cue = Player.impact(if protect then "Protect" else "Attack") / speed
	task.delay(cue,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local finish = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,30,180)*(if protect then 1.35 else .9)
		local v = Art.icon(field,if protect then 1 else 2)
		if v then
			v.ZIndex = 14
			v.Position = UDim2.fromOffset(finish.X,finish.Y)
			v.Size = UDim2.fromOffset(size*.55,size*.55)
			local duration = if protect then .52 else .28
			tween:Create(v,TweenInfo.new(.125/speed,Enum.EasingStyle.Quad),{Size=UDim2.fromOffset(size,size)}):Play()
			task.delay(.13/speed,function()
				if not v.Parent then return end
				local goal = size*(if protect then 1.12 else 1.38)
				tween:Create(v,TweenInfo.new((duration-.13)/speed),{ImageTransparency=1,Size=UDim2.fromOffset(goal,goal)}):Play()
			end)
			game:GetService("Debris"):AddItem(v,(duration+.04)/speed)
		end
		if parts then
			local side = if actor and actor.stage.AbsoluteSize.X > 1 then actor.stage.AbsoluteSize.X else dest.AbsoluteSize.Y * 2
			local spawns = if protect
				then { { "ward", 720, 720, { size = 0.9 } }, { "rise", 720, 980, { n = 6, size = 0.8, color = "gold" } } }
				else { { "impact", 660, 690, { size = 1 } } }
			Player.burst(field, dest, parts, side, spawns, speed)
		end
	end)
	return cue
end
return Art
