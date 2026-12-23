-- Riftwalker's bone rig and effects. Same build as Pyre: small pieces that follow bones, and one effect layer
-- behind the units and one in front. Rig, Clips and Fx are generated; this file only plays them.
local run = game:GetService("RunService")
local Rig = require(script.Parent:WaitForChild("Rig"))
local Spotlight = require(script.Parent.Parent:WaitForChild("Spotlight"))
local clipFolder, fxFolder = script.Parent:WaitForChild("Clips"), script.Parent:WaitForChild("Fx")

local Player = {}
-- The 1440 px artboard places him exactly where the first v2 rig stood.
local GROUND_X, GROUND_Y, FIGURE = 724.5, 1394, 0.9
local OTHERS_GROUND = 1306 -- where the other heroes' feet stand on their artboards
local DRAWN = 0.27 -- screen pixels per art pixel when the effects were drawn on a 1280 x 720 stage
local BONES = #Rig.bones
local HIPS, TORSO, SWORD, WRIST, ELBOW
for i, bone in Rig.bones do
	if bone[1] == "Hips" then HIPS = i elseif bone[1] == "Torso" then TORSO = i elseif bone[1] == "Sword" then SWORD = i elseif bone[1] == "Wrist" then WRIST = i elseif bone[1] == "Elbow" then ELBOW = i end
end
local DEG = 180 / math.pi
-- The handle sits beside the line of the forearm. When the forearm turns over (grip goes from 1 to -1) it crosses to the other side.
local WX, WY = Rig.bones[WRIST][3], Rig.bones[WRIST][4]
local SX, SY = Rig.bones[SWORD][3], Rig.bones[SWORD][4]
local armX, armY = WX - Rig.bones[ELBOW][3], WY - Rig.bones[ELBOW][4]
local armLength = math.sqrt(armX * armX + armY * armY)
armX /= armLength
armY /= armLength
local ALONG, ACROSS = (SX - WX) * armX + (SY - WY) * armY, (SX - WX) * armY - (SY - WY) * armX
local LEVEL = -49.4 / DEG -- the sword is drawn level; this is how it points in the rest pose
local LC, LS = math.cos(LEVEL), math.sin(LEVEL)
local WHITE, NIGHT = Color3.new(1, 1, 1), Color3.fromRGB(26, 10, 44)

local sheets = {}
Player.ready = false
function Player.setup(images)
	local ok, problem = pcall(function()
		for i, name in Rig.sheets do
			sheets[i] = images.content("Riftwalker", name)
		end
	end)
	Player.ready = ok
	if not ok then warn("Riftwalker motion sheets are not registered in ArtImages yet. ", problem) end
end

local clips = {}
for _, name in Rig.clips do clips[name] = false end
local function load(name)
	if clips[name] == nil then name = "Idle" end
	if not clips[name] then clips[name] = require(clipFolder:WaitForChild(name)) end
	return clips[name], name
end

-- Straight lines between keys: frame, value, frame, value... at 60 fps.
local function sample(keys, t)
	local count = #keys // 2
	if t <= keys[1] then return keys[2] end
	if t >= keys[count * 2 - 1] then return keys[count * 2] end
	local low, high = 1, count
	while high - low > 1 do
		local mid = (low + high) // 2
		if keys[mid * 2 - 1] <= t then low = mid else high = mid end
	end
	local a = (t - keys[low * 2 - 1]) / (keys[high * 2 - 1] - keys[low * 2 - 1])
	return keys[low * 2] + (keys[high * 2] - keys[low * 2]) * a
end

local CHANNELS = { x = 0, y = 0, scale = 1, fade = 1, hipX = 0, hipY = 0, grip = 1, blade = 1, airX = 0, airY = 0 }
local function within(ranges, t)
	if ranges then
		for _, range in ranges do
			if t >= range[1] and t < range[2] then return true end
		end
	end
	return false
end
local actors = setmetatable({}, { __mode = "k" }) -- body frame -> actor, so effects can move him to a target

local function label(parent, sheet, z)
	local view = Instance.new("ImageLabel")
	view.BackgroundTransparency = 1
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.ScaleType = Enum.ScaleType.Stretch
	view.ZIndex = z
	if sheet then view.ImageContent = sheets[sheet] end
	view.Parent = parent
	return view
end

function Player.actor(parent, scale, static)
	if not Player.ready then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Riftwalker"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromScale(scale or 1, scale or 1)
	stage.BackgroundTransparency = 1
	Instance.new("UIAspectRatioConstraint", stage).AspectRatio = 1
	stage.Parent = parent

	local raised = false
	local views, swords = {}, {}
	for i, piece in Rig.pieces do
		local view = label(stage, piece[3], i * 2)
		view.Name = if piece[1] == "Face" then "Face" .. piece[2] else piece[2]
		view.ImageRectOffset = Vector2.new(piece[4], piece[5])
		view.ImageRectSize = Vector2.new(piece[6], piece[7])
		views[i] = view
	end
	local painted = label(stage, 7, 1)
	painted.Name = "Strike"
	painted.Visible = false

	local clip, name = load("Idle")
	local elapsed, rate = 0, 1
	local turn, held = table.create(BONES, 0), table.create(BONES, 0)
	local now, was, fade = {}, nil, 0
	for key, value in CHANNELS do now[key] = value end
	local xx, xy, px, py = table.create(BONES, 1), table.create(BONES, 0), table.create(BONES, 0), table.create(BONES, 0)
	local group, spread = nil, 1 -- a CanvasGroup while he fades, so overlapping pieces fade as one figure
	local target, field = nil, nil

	local function mount(faded)
		if faded and not group then
			group = Instance.new("CanvasGroup")
			group.Name = "Fade"
			group.BackgroundTransparency = 1
			group.AnchorPoint = Vector2.new(0.5, 0.5)
			group.Position = UDim2.fromScale(0.5, 0.5)
			group.Size = UDim2.fromScale(2.4, 2.4)
			group.Parent = stage
			spread = 2.4
			for _, view in views do view.Parent = group end
		elseif not faded and group then
			for _, view in views do view.Parent = stage end
			group:Destroy()
			group, spread = nil, 1
		end
	end
	local function place(view, x, y, w, h, degrees)
		view.Position = UDim2.fromScale(0.5 + (x / 1440 - 0.5) / spread, 0.5 + (y / 1440 - 0.5) / spread)
		view.Size = UDim2.fromScale(w / 1440 / spread, h / 1440 / spread)
		view.Rotation = degrees
	end

	local actor = { stage = stage }
	local tone = 0
	local function draw()
		local t = elapsed * 60
		local shade = if clip.shade then sample(clip.shade, t) else 0
		if shade ~= tone then -- a dark shape in the summon until the light hits him
			tone = shade
			local color = WHITE:Lerp(NIGHT, shade)
			for _, view in views do view.ImageColor3 = color end
		end
		for i = 1, BONES do
			local keys = clip.bones[i]
			turn[i] = if keys then sample(keys, t) else 0
		end
		for key, rest in CHANNELS do now[key] = if clip[key] then sample(clip[key], t) else rest end
		if was then -- ease out of the previous pose so a new move never snaps
			local w = math.clamp(elapsed / fade, 0, 1)
			if w >= 1 then
				was = nil
			else
				w = w * w * (3 - 2 * w)
				for i = 1, BONES do turn[i] = held[i] + ((turn[i] - held[i] + 180) % 360 - 180) * w end
				for key in CHANNELS do now[key] = was[key] + (now[key] - was[key]) * w end
			end
		end
		for i, bone in Rig.bones do
			local a = turn[i] / DEG
			local c, s = math.cos(a), math.sin(a)
			local owner, x, y = bone[2], bone[3], bone[4]
			local wx, wy
			if owner == 0 then
				wx, wy = x + now.x, y + now.y
			else
				local lx, ly = x, y
				if i == HIPS then
					lx += now.hipX
					ly += now.hipY
				elseif i == SWORD then
					lx = WX + armX * ALONG + armY * ACROSS * now.grip
					ly = WY + armY * ALONG - armX * ACROSS * now.grip
				end
				local pc, ps = xx[owner], xy[owner]
				wx, wy = pc * lx - ps * ly + px[owner], ps * lx + pc * ly + py[owner]
				if i == SWORD then
					wx += now.airX
					wy += now.airY
				end
				c, s = pc * c - ps * s, ps * c + pc * s
			end
			xx[i], xy[i] = c, s
			px[i], py[i] = wx - (c * x - s * y), wy - (s * x + c * y)
		end
		-- slide to the target and back
		local shift = 0
		if clip.dash and target and field and target.Parent and stage.AbsoluteSize.X > 0 then
			local side = stage.AbsoluteSize.X
			local unit = side * FIGURE / 1440
			local from = parent.AbsolutePosition.X + parent.AbsoluteSize.X * 0.5
			local to = target.AbsolutePosition.X + target.AbsoluteSize.X * 0.5
			local way = if to >= from then 1 else -1
			shift = (to - from - way * clip.stop * unit / DRAWN) * sample(clip.dash, t)
		end
		-- Only the run moves him here: a screen may have raised the figure so that its feet meet the shadow. That
		-- is worked out for the other heroes, who stand higher on their artboards, so he goes up a little more.
		local high = stage.Position.Y.Scale
		if high < 0.5 and not raised then
			raised = true
			high -= (GROUND_Y - OTHERS_GROUND) / 1440 * stage.Size.Y.Scale
		end
		stage.Position = UDim2.new(0.5, shift, high, 0)
		actor.shift = shift

		local pose = nil
		if clip.swap and not was then
			for _, swap in clip.swap do
				if elapsed >= swap[2] and elapsed < swap[3] then pose = swap break end
			end
		end
		mount(now.fade < 0.995)
		if group then group.GroupTransparency = 1 - now.fade end
		painted.Visible = pose ~= nil
		if pose then
			local art = Rig.poses[pose[1]]
			local sprite = Rig.sprites[art[1]]
			local u = math.clamp((elapsed - pose[2]) / (pose[3] - pose[2]), 0, 1)
			local size = Rig.poseScale * FIGURE * (1 + 0.07 * (1 - math.clamp((elapsed - pose[2]) / 0.12, 0, 1)))
			painted.ImageContent = sheets[sprite[1]]
			painted.ImageRectOffset = Vector2.new(sprite[2], sprite[3])
			painted.ImageRectSize = Vector2.new(sprite[4], sprite[5])
			place(painted, GROUND_X + (sprite[4] / 2 - art[2]) * size + pose[4] * FIGURE / DRAWN * (1 - (1 - u) ^ 3), GROUND_Y + (sprite[5] / 2 - art[3]) * size, sprite[4] * size, sprite[5] * size, 0)
		end
		local face = clip.face[2]
		for i = 1, #clip.face, 2 do
			if clip.face[i] <= elapsed then face = clip.face[i + 1] end
		end
		local k = FIGURE * now.scale
		local over = now.grip < 0
		local hand = if within(clip.open, elapsed) then "HandO" elseif over then "HandF" else "Hand"
		local sword = if over then "SwordF" else "Sword"
		local side = within(clip.side, elapsed)
		for i, piece in Rig.pieces do
			local view = views[i]
			local kind, shown = piece[1], true
			if kind == "Face" then
				shown = piece[2] == face
			elseif kind == "Hand" then
				shown = piece[2] == hand
			elseif kind == "Sword" then
				shown = piece[2] == sword
			elseif kind == "NearShin" or kind == "NearBoot" then
				shown = (piece[2] == "Side") == side
			end
			view.Visible = not pose and shown
			if not view.Visible then continue end
			local c, s, x, y = 0, 0, 0, 0
			for j = 12, #piece, 2 do
				local b, w = piece[j], piece[j + 1]
				c += xx[b] * w
				s += xy[b] * w
				x += px[b] * w
				y += py[b] * w
			end
			if kind == "Sword" then -- turn the level drawing onto the blade and shorten it along its length
				local c2, s2 = c * LC - s * LS, s * LC + c * LS
				local thick = 0.4 + 0.6 * now.blade
				local ux, uy = (piece[8] - SX) * now.blade, (piece[9] - SY) * thick
				place(view, GROUND_X + (c * SX - s * SY + x + c2 * ux - s2 * uy) * k, GROUND_Y + (s * SX + c * SY + y + s2 * ux + c2 * uy) * k, piece[10] * now.blade * k, piece[11] * thick * k, math.atan2(s2, c2) * DEG)
				continue
			end
			local size = math.sqrt(c * c + s * s) * k
			local ax, ay = piece[8], piece[9]
			place(view, GROUND_X + (c * ax - s * ay + x) * k, GROUND_Y + (s * ax + c * ay + y) * k, piece[10] * size, piece[11] * size, math.atan2(s, c) * DEG)
		end
	end

	function actor.play(move, speed, inBattle)
		was = table.clone(now)
		for i = 1, BONES do held[i] = turn[i] end
		clip, name = load(move or "Idle")
		fade = if name == "Hit" or name == "HeavyHit" then 0.05 elseif name == "Idle" then 0.3 else 0.12
		if now.fade < 0.5 or (clip.fade and sample(clip.fade, 0) < 0.5) then was = nil end
		elapsed, rate = 0, speed or 1
		target = nil
		draw()
	end
	-- Who the current move is aimed at. Attack and Void Step travel there.
	function actor.aim(on, body)
		field, target = on, body
	end
	-- Holds one exact moment, from 0 to 1. The summon cutscene drives him with its own clock.
	function actor.sample(move, phase)
		clip, name = load(move)
		was = nil
		elapsed = math.clamp(phase, 0, 0.999999) * clip.length
		draw()
	end
	function actor.seconds(move)
		return load(move).length
	end
	function actor.clip()
		return name
	end
	draw()
	actors[parent] = actor
	if static then return actor end
	local connection = run.PreRender:Connect(function(dt)
		if not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then return end
		elapsed += dt * rate
		if elapsed >= clip.length then
			if clip.loop then
				elapsed %= clip.length
			elseif clip.hold then
				elapsed = clip.length
			else
				actor.play("Idle", 1)
				return
			end
		end
		draw()
	end)
	stage.Destroying:Once(function() connection:Disconnect() end)
	return actor
end

-- Seconds from the start of a move to its hit.
function Player.impact(move)
	return (clips[move] ~= nil and load(move).contact) or 0.42
end

---------------------------------------------------------------- effects
local REACH = 0.4 -- how far above and below the battlefield an effect may spill, as a share of its height
local PIXEL
for i, sprite in Rig.sprites do
	if sprite[4] == 8 and sprite[5] == 8 then PIXEL = i end
end
local frames = {} -- clip -> decoded frames
local function decode(move, index)
	local cache = frames[move]
	if not cache then
		local source = require(fxFolder:WaitForChild(move))
		if Rig.fx[move] > 1 then -- long effects are stored in several files
			source = table.clone(source)
			for part = 2, Rig.fx[move] do
				for _, text in require(fxFolder:WaitForChild(move .. part)) do table.insert(source, text) end
			end
		end
		cache = { source = source }
		frames[move] = cache
	end
	local frame = cache[index]
	if frame then return frame, #cache.source end
	local text = cache.source[index]
	if not text then return nil, #cache.source end
	frame = { {}, {} }
	for side, part in string.split(text, "|") do
		if part ~= "" then
			for _, entry in string.split(part, " ") do
				local values = string.split(entry, ",")
				for i, value in values do values[i] = tonumber(value) end
				table.insert(frame[side], values)
			end
		end
	end
	cache[index] = frame
	return frame, #cache.source
end

local function layer(field, z)
	local frame = Instance.new("Frame")
	frame.Name = "RiftwalkerEffect"
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(0, -REACH)
	frame.Size = UDim2.fromScale(1, 1 + 2 * REACH)
	frame.ClipsDescendants = true
	frame.ZIndex = z
	frame.Parent = field
	return { frame = frame, pool = {} }
end

local function ground(body, field)
	local point = body.AbsolutePosition + body.AbsoluteSize * 0.5 - field.AbsolutePosition
	for _, child in body:GetChildren() do
		if child:IsA("Frame") and child:FindFirstChildWhichIsA("UIAspectRatioConstraint") then
			local side = child.AbsoluteSize.X
			local center = child.AbsolutePosition.Y + side * 0.5 - field.AbsolutePosition.Y
			local feet = (if actors[body] then GROUND_Y else OTHERS_GROUND) / 1440 - 0.5
			return Vector2.new(point.X, center + side * feet), side * FIGURE / 1440
		end
	end
	return point + Vector2.new(0, body.AbsoluteSize.Y * 0.464), nil
end

-- info: { source = body, targets = {bodies}, only = "foe" to draw just the part that sits on the target }
local function playEffect(field, move, speed, info)
	if not Player.ready or not Rig.fx[move] then return end
	local behind, front = layer(field, 0), layer(field, 14)
	local links = Rig.links[move]
	local t, shown, connection = 0, -1, nil
	-- On the battle screen the dark wash covers the whole screen, with him lit above it (Spotlight).
	local spotlit, spot, washColor, washAlpha = Spotlight.usable(field), nil, nil, 1
	local function paint(side, list)
		local size = field.AbsoluteSize
		local dy = size.Y * REACH
		local cover = math.max(size.X / 1280, size.Y / 720)
		local home, unit, me = nil, cover * DRAWN, nil
		if info.source then
			home, unit = ground(info.source, field)
			unit = unit or cover * DRAWN
			local actor = actors[info.source]
			me = home + Vector2.new(if actor then actor.shift or 0 else 0, 0)
		end
		local k = unit / DRAWN
		local used = 0
		for _, v in list do
			local anchor = v[9]
			if info.only and anchor ~= 3 then continue end
			if v[1] == PIXEL and spotlit then
				washColor = if v[8] > 0 then Rig.tints[v[8]] else WHITE
				washAlpha = math.min(washAlpha, 1 - v[7] / 100)
				continue
			end
			local x, y, w, h, spin = v[2], v[3], v[4], v[5], v[6]
			local s = k
			if anchor == 0 then
				s = cover
				x, y = size.X * 0.5 + (x - 640) * s, size.Y * 0.5 + (y - 360) * s
			elseif anchor == 1 or anchor == 2 then
				if not home then continue end
				local at = if anchor == 1 then me else home
				x, y = at.X + x * s, at.Y + y * s
			elseif anchor == 3 then
				local body = info.targets[1]
				if not body or not body.Parent then continue end
				local at = ground(body, field)
				x, y = at.X + x * s, at.Y + y * s
			else -- threads: turn and stretch the drawn line so it still ends on the real target
				local body = info.targets[anchor - 3]
				local drawn = links and links[anchor - 3]
				if not body or not body.Parent or not drawn then continue end
				local to = ground(body, field) - home
				local n = drawn[1] * drawn[1] + drawn[2] * drawn[2]
				local a, b = (to.X * drawn[1] + to.Y * drawn[2]) / n, (to.Y * drawn[1] - to.X * drawn[2]) / n
				x, y = home.X + a * x - b * y, home.Y + b * x + a * y
				spin += math.atan2(b, a) * DEG
			end
			used += 1
			local view = side.pool[used]
			if not view then
				view = label(side.frame, nil, used)
				side.pool[used] = view
			end
			if v[1] == PIXEL then -- a flat wash of color over the whole field
				view.ImageTransparency = 1
				view.BackgroundColor3 = if v[8] > 0 then Rig.tints[v[8]] else WHITE
				view.BackgroundTransparency = 1 - v[7] / 100
				view.Rotation = 0
				view.Position = UDim2.fromScale(0.5, 0.5)
				view.Size = UDim2.fromScale(1, 1)
			else
				local sprite = Rig.sprites[v[1]]
				view.BackgroundTransparency = 1
				view.ImageContent = sheets[sprite[1]]
				view.ImageRectOffset = Vector2.new(sprite[2], sprite[3])
				view.ImageRectSize = Vector2.new(sprite[4], sprite[5])
				view.ImageColor3 = if v[8] > 0 then Rig.tints[v[8]] else WHITE
				view.ImageTransparency = 1 - v[7] / 100
				view.Position = UDim2.fromOffset(x, y + dy)
				view.Size = UDim2.fromOffset(w * s, h * s)
				view.Rotation = spin
			end
			view.Visible = true
		end
		for i = used + 1, #side.pool do side.pool[i].Visible = false end
	end
	local stopped = false
	local function stop()
		if stopped then return end
		stopped = true
		if connection then connection:Disconnect() end
		if spot then spot.finish() end
		behind.frame:Destroy()
		front.frame:Destroy()
	end
	local function step()
		local index = math.floor(t * 30) + 1
		local frame, count = decode(move, index)
		if not frame and info.loop then
			t %= count / 30
			frame = decode(move, 1)
		end
		if not frame or not field.Parent or (info.source and not info.source.Parent) then stop() return end
		if index ~= shown then
			shown = index
			washAlpha = 1
			paint(behind, frame[1])
			paint(front, frame[2])
			if washColor and washAlpha < 1 and not spot then
				spot = Spotlight.begin(field, info.source, { behind.frame, front.frame })
			end
			if spot then spot.wash(washColor or WHITE, washAlpha) end
		end
	end
	connection = run.PreRender:Connect(function(dt)
		-- With a clock the effect follows someone else's timeline, so a slow frame never puts it out of step.
		t = if info.clock then math.max(0, info.clock()) * speed else t + dt * speed
		step()
	end)
	if info.clock then t = math.max(0, info.clock()) * speed end
	step()
	return stop
end
Player.effect = playEffect

-- One call per damaged enemy, like every other hero. The full-screen part only plays once per use.
local lastCast = setmetatable({}, { __mode = "k" })
function Player.cast(field, source, target, move, speed)
	local wait = Player.impact(move) / speed
	if not Player.ready or not source or not target then return wait end
	local now = os.clock()
	local last = lastCast[source]
	if last and last.move == move and now - last.at < 0.1 then
		playEffect(field, move, speed, { source = source, targets = { target }, only = "foe" })
	else
		lastCast[source] = { move = move, at = now }
		local actor = actors[source]
		if actor and actor.aim then actor.aim(field, target) end
		playEffect(field, move, speed, { source = source, targets = { target } })
	end
	return wait
end

-- Rift Power. bodies are up to three enemies that just gained a debuff.
function Player.passive(field, source, bodies, speed)
	local actor = actors[source]
	if actor and (actor.clip() == "Idle" or actor.clip() == "Breathe") then actor.play("RiftPower", speed or 1, true) end
	return playEffect(field, "RiftPower", speed or 1, { source = source, targets = bodies })
end

-- A move with its own effect and no target: BattleEnter, Victory, Revive, LevelUp, Defeat, HeavyHit and so on.
-- For Empowered, call the function it returns to switch the aura off.
function Player.perform(field, source, move, speed)
	local actor = actors[source]
	if actor then actor.play(move, speed or 1, true) end
	return playEffect(field, move, speed or 1, { source = source, targets = {}, loop = move == "Empowered" })
end

-- Seconds he takes to fall, or nil for a body the full set didn't draw.
function Player.fall(source)
	return if actors[source] then load("Defeat").length else nil
end

-- The full card-tearing summon, then the looping pose. Returns a function that ends it.
function Player.summon(field, speed, clock)
	if not Player.ready then return function() end end
	local holder = Instance.new("Frame")
	holder.Name = "RiftwalkerSummon"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = 7
	holder.Parent = field
	local size = field.AbsoluteSize
	local cover = math.max(size.X / 1280, size.Y / 720)
	local side = cover * DRAWN * 1.5 * 1440 / FIGURE
	holder.Size = UDim2.fromOffset(side, side)
	holder.Position = UDim2.fromOffset(size.X * 0.5 - side * (GROUND_X / 1440 - 0.5), size.Y * 0.5 + (652 - 360) * cover - side * (GROUND_Y / 1440 - 0.5))
	if clock then
		-- Driven by the summon screen: the card, the tear and his walk all follow its clock.
		local actor = Player.actor(holder, 1, true)
		local first, after = load("Summon").length, load("SummonLoop").length
		local fx, phase = nil, nil
		local function step()
			local t = math.max(0, clock())
			local now = if t < first then "Summon" else "SummonLoop"
			if now ~= phase then
				phase = now
				if fx then fx() end
				fx = playEffect(field, now, 1, { targets = {}, loop = now == "SummonLoop",
					clock = if now == "Summon" then clock else function() return clock() - first end })
			end
			if now == "Summon" then actor.sample("Summon", t / first) else actor.sample("SummonLoop", ((t - first) / after) % 1) end
		end
		local link = run.PreRender:Connect(step)
		step()
		return function()
			link:Disconnect()
			if fx then fx() end
			holder:Destroy()
		end
	end
	local actor = Player.actor(holder, 1)
	actor.play("Summon", speed or 1)
	local stop = playEffect(field, "Summon", speed or 1, { targets = {} })
	local over = false
	task.delay(load("Summon").length / (speed or 1), function()
		if over or not holder.Parent then return end
		actor.play("SummonLoop", 1)
		if stop then stop() end
		stop = playEffect(field, "SummonLoop", 1, { targets = {}, loop = true })
	end)
	return function()
		over = true
		if stop then stop() end
		holder:Destroy()
	end
end

return Player
