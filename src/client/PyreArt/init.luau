-- Client-side Pyre textures shared by the battle and collection screens.
-- Her body is drawn from small pieces that follow the bones in Rig. Effects holds the fire.
-- Both were made in Godot: ChatGPT/riftfall/art/heroes/pyre. Motion now only supplies the face icon.
local Art = {}
local run = game:GetService("RunService")
local images = require(script.Parent:WaitForChild("ArtImages"))
local ok, parts, icons = pcall(function()
	return images.content("Pyre", "Parts"), images.content("Pyre", "Icons")
end)
Art.ready = ok
if not ok then warn("Pyre art unavailable. Using the original controls. ", parts) end

local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "PyreVisual"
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

-- Pyre's face icon with her full hair and upper torso: hair, head, arms and costume layers from the cutout,
-- framed on her head and shoulders. The window is in 1440px artboard coordinates.
local PORTRAIT = { x = 418, y = 145, size = 610 }
local PORTRAIT_LAYERS = { Crown = true, Cape = true, ["Hair-back"] = true, ["Arm-grip"] = true, ["Arm-cast"] = true, ["Costume"] = true, ["Head"] = true, ["Hair-front"] = true }
local portraitMotion = nil
local function portrait(parent, scale)
	portraitMotion = portraitMotion or require(script:WaitForChild("Motion"))
	local frame = Instance.new("Frame")
	frame.Name = "PyreVisual"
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

-- 0 face, 1 Flare, 2 Detonate, 3 basic fireball
function Art.icon(parent, number, scale)
	if not ok then return nil end
	if number == 0 then return portrait(parent, scale) end
	local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
	view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
	return view
end

local Rig = require(script:WaitForChild("Rig"))
local bodyReady, body = pcall(function()
	return { [0] = images.content("Pyre", "Parts"), images.content("Pyre", "Body1"), images.content("Pyre", "Body2") }
end)
if not bodyReady then warn("Pyre body sheets unavailable. ", body) end

-- Playback rates. Every hit lands inside the battle's 0.9 second action window.
local RATE = { Idle = 1, Attack = 1.2, Flare = 1.35, Detonate = 1.3, Hit = 1.2 }
-- Godot clip seconds at which each move connects.
local CONTACT = { Attack = 0.645, Flare = 0.94, Detonate = 0.95 }
-- The artboard is 1440 px. The figure stands at this height and size inside it, as before.
local GROUND, FIGURE = 1306, 0.833

local boneIndex = {}
for i, bone in Rig.bones do
	boneIndex[bone[1]] = i
end
local BONES = #Rig.bones
local HIPS, PALM = boneIndex.Hips, boneIndex.Palm

-- Straight lines between keys. Keys are stored as time, value, time, value...
local function sample(keys, t, offset, stride)
	local count = #keys / stride
	if t <= keys[1] then return keys[1 + offset] end
	local low, high = 1, count
	if t >= keys[(count - 1) * stride + 1] then return keys[(count - 1) * stride + 1 + offset] end
	while high - low > 1 do
		local mid = (low + high) // 2
		if keys[(mid - 1) * stride + 1] <= t then low = mid else high = mid end
	end
	local i, j = (low - 1) * stride + 1, (high - 1) * stride + 1
	local a = (t - keys[i]) / (keys[j] - keys[i])
	return keys[i + offset] + (keys[j + offset] - keys[i + offset]) * a
end

local actors = setmetatable({}, { __mode = "k" }) -- parent frame -> actor, for aiming effects

function Art.actor(parent, scale)
	if not ok or not bodyReady then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Pyre"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromScale(scale or 1, scale or 1)
	stage.BackgroundTransparency = 1
	Instance.new("UIAspectRatioConstraint", stage).AspectRatio = 1
	stage.Parent = parent

	local views = {}
	local face
	for i, piece in Rig.pieces do
		local view = image(stage, body[piece[2]], 1, UDim2.new(), UDim2.new())
		view.Name = piece[1]
		view.ZIndex = i
		view.ScaleType = Enum.ScaleType.Stretch
		view.ImageRectOffset = Vector2.new(piece[3], piece[4])
		view.ImageRectSize = Vector2.new(piece[5], piece[6])
		views[i] = view
		if piece[1] == "Head" then face = view end
	end

	local clip, elapsed, rate = "Idle", 0, 1
	local turn = table.create(BONES, 0) -- local rotation of each bone, degrees
	local hipX, hipY, palm = 0, 0, 1
	local from, fromX, fromY, fromPalm, fade = nil, 0, 0, 1, 0
	local shown = ""
	-- World transform of each bone, already relative to its resting joint.
	local xx, xy, px, py = table.create(BONES, 1), table.create(BONES, 0), table.create(BONES, 0), table.create(BONES, 0)

	local function pose()
		local data = Rig.clips[clip]
		local t = elapsed * 60
		for i = 1, BONES do
			local keys = data.bones[i]
			turn[i] = if keys then sample(keys, t, 1, 2) else 0
		end
		hipX, hipY = sample(data.hips, t, 1, 3), sample(data.hips, t, 2, 3)
		palm = sample(data.palm, t, 1, 2)
		-- Ease out of the previous pose, so a new move never snaps.
		if from then
			local w = math.clamp(elapsed / fade, 0, 1)
			w = w * w * (3 - 2 * w)
			if w >= 1 then
				from = nil
			else
				for i = 1, BONES do
					turn[i] = from[i] + ((turn[i] - from[i] + 180) % 360 - 180) * w
				end
				hipX, hipY, palm = fromX + (hipX - fromX) * w, fromY + (hipY - fromY) * w, fromPalm + (palm - fromPalm) * w
			end
		end
		local keys = data.face
		local name = keys[2]
		for i = 1, #keys, 2 do
			if keys[i] <= t + 0.01 then name = keys[i + 1] end
		end
		if name ~= shown then
			shown = name
			local rect = Rig.faces[name]
			face.ImageRectOffset = Vector2.new(rect[1], rect[2])
			face.ImageRectSize = Vector2.new(rect[3], rect[4])
		end
	end

	local function draw()
		pose()
		for i, bone in Rig.bones do
			local a = math.rad(turn[i])
			local c, s = math.cos(a), math.sin(a)
			if i == PALM then c, s = c * palm, s * palm end
			local parentBone, x, y = bone[2], bone[3], bone[4]
			local wx, wy
			if parentBone == 0 then
				wx, wy = x + hipX, y + hipY
			else
				local pc, ps = xx[parentBone], xy[parentBone]
				wx, wy = pc * x - ps * y + px[parentBone], ps * x + pc * y + py[parentBone]
				c, s = pc * c - ps * s, ps * c + pc * s
			end
			xx[i], xy[i] = c, s
			px[i], py[i] = wx - (c * x - s * y), wy - (s * x + c * y)
		end
		for i, piece in Rig.pieces do
			local c, s, x, y = 0, 0, 0, 0
			for k = 13, #piece, 2 do
				local b, w = piece[k], piece[k + 1]
				c += xx[b] * w
				s += xy[b] * w
				x += px[b] * w
				y += py[b] * w
			end
			local size = math.sqrt(c * c + s * s)
			local ax, ay = piece[7] + piece[9], piece[8] + piece[10]
			local cx, cy = c * ax - s * ay + x, s * ax + c * ay + y
			local view = views[i]
			view.Position = UDim2.fromScale(0.5 + cx * FIGURE / 1440, (GROUND + cy * FIGURE) / 1440)
			view.Size = UDim2.fromScale(piece[11] * size * FIGURE / 1440, piece[12] * size * FIGURE / 1440)
			view.Rotation = math.deg(math.atan2(s, c))
		end
	end

	local actor = { stage = stage }
	-- Where a point on the artboard is now, on screen. Effects use it to follow her hand and staff.
	function actor.point(boneName, x, y)
		local b = boneIndex[boneName]
		local side = stage.AbsoluteSize.X
		local wx, wy = xx[b] * x - xy[b] * y + px[b], xy[b] * x + xx[b] * y + py[b]
		return stage.AbsolutePosition + Vector2.new(side * (0.5 + wx * FIGURE / 1440), side * (GROUND + wy * FIGURE) / 1440)
	end
	function actor.play(name, speed)
		if name == "Ability" then name = "Flare" end
		if not Rig.clips[name] then name = "Idle" end
		from, fromX, fromY, fromPalm = table.clone(turn), hipX, hipY, palm
		fade = if name == "Hit" then 0.05 elseif name == "Idle" then 0.3 else 0.13
		clip = name
		rate, elapsed = (speed or 1) * RATE[name], 0
		draw()
	end
	-- Holds one exact moment of a move, from 0 to 1. The summon cutscene drives her with its own clock.
	function actor.sample(name, phase)
		clip = if Rig.clips[name] then name else "Idle"
		from = nil
		elapsed = math.clamp(phase, 0, 0.999999) * Rig.clips[clip].length
		draw()
	end
	function actor.seconds(name)
		return Rig.clips[name].length / RATE[name]
	end
	draw()
	actors[parent] = actor
	local connection = run.PreRender:Connect(function(dt)
		if not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then
			return
		end
		elapsed += dt * rate
		local length = Rig.clips[clip].length
		if elapsed >= length then
			if clip == "Idle" then
				elapsed %= length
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

-- Seconds from the start of a move to its hit, at normal battle speed.
function Art.impact(move)
	local known = if CONTACT[move] then move else "Attack"
	return CONTACT[known] / RATE[known]
end

local Effects = require(script:WaitForChild("Effects"))
Effects.setup(images, RATE, GROUND, FIGURE)
-- The full Detonate clip for the hero page.
Art.inferno = require(script:WaitForChild("Inferno"))

function Art.cast(field, src, dest, move, speed)
	if not ok or not src or not dest then return 0 end
	Effects.cast(field, src, dest, if CONTACT[move] then move else "Attack", speed, actors[src])
	return Art.impact(move) / speed
end
return Art
