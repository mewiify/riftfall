-- Pyre's fire: Fireball, Flare and Detonate. Ported from the Godot scenes in ChatGPT/riftfall/art/heroes/pyre/Fx.
-- Every picture is worked out from the time since the cast began, so battle speed cannot break the timing.
-- Distances are artboard pixels. One character is about 1300 tall.
local run = game:GetService("RunService")
local Inferno = require(script.Parent:WaitForChild("Inferno"))
local Effects = {}

local sheets = {}
local rates, ground, figure
local ready = false

-- sheet, x, y, cell width, cell height, columns, frames
local ART = {
	boom = { "Boom", 0, 0, 256, 256, 4, 16 },
	pillar = { "Pillar", 0, 0, 170, 319, 6, 18 },
	hit = { "Flames", 0, 0, 158, 158, 6, 18 },
	burn = { "Flames", 0, 474, 127, 149, 8, 12 },
	ball = { "Flames", 0, 774, 248, 124, 4, 8 },
	sigil = { "Sprites", 0, 0, 448, 134, 2, 6 },
	staff = { "Sprites", 0, 404, 96, 190, 8, 8 },
	ring = { "Sprites", 0, 596, 254, 254, 4, 4 },
	star = { "Sprites", 0, 852, 170, 170, 1, 1 },
	rays = { "Sprites", 173, 852, 170, 170, 1, 1 },
	glow = { "Sprites", 346, 852, 128, 128, 1, 1 },
	ruby = { "Sprites", 477, 852, 96, 128, 1, 1 },
	glint = { "Sprites", 576, 852, 96, 96, 1, 1 },
	petal = { "Sprites", 675, 852, 48, 80, 1, 1 },
	shard = { "Sprites", 726, 852, 34, 50, 1, 1 },
	shade = { "Sprites", 898, 0, 124, 124, 1, 1 },
	streak = { "Sprites", 770, 854, 250, 32, 1, 1 },
}
-- When each baked drawing starts, in seconds after the hit.
local BOOM = { 0, 0.012, 0.025, 0.042, 0.062, 0.09, 0.12, 0.16, 0.20, 0.25, 0.30, 0.36, 0.42, 0.50, 0.58, 0.68, 0.80 }
local PILLAR = { 0, 0.025, 0.05, 0.075, 0.105, 0.14, 0.175, 0.21, 0.25, 0.30, 0.345, 0.395, 0.45, 0.50, 0.56, 0.63, 0.70, 0.79, 0.90 }
local HIT = { 0, 0.01, 0.022, 0.037, 0.055, 0.075, 0.10, 0.125, 0.155, 0.19, 0.225, 0.26, 0.30, 0.34, 0.385, 0.435, 0.49, 0.55, 0.62 }

local ORANGE = Color3.fromRGB(255, 125, 40)
local GOLD = Color3.fromRGB(255, 194, 82)
local CREAM = Color3.fromRGB(255, 242, 194)
local WHITE = Color3.new(1, 1, 1)
local SHADE = Color3.fromRGB(30, 8, 30)
local BANDS = { { 1, Color3.fromRGB(107, 21, 38) }, { 0.84, Color3.fromRGB(228, 70, 30) }, { 0.58, Color3.fromRGB(255, 160, 40) }, { 0.3, Color3.fromRGB(255, 240, 168) } }

function Effects.setup(images, playRates, groundLine, figureScale)
	rates, ground, figure = playRates, groundLine, figureScale
	local ok, problem = pcall(function()
		for _, name in { "Boom", "Pillar", "Flames", "Sprites" } do
			sheets[name] = images.content("Pyre", name)
		end
	end)
	ready = ok
	if not ok then warn("Pyre effect sheets unavailable. ", problem) end
end

local function ramp(t, a, b) return math.clamp((t - a) / (b - a), 0, 1) end
local function smooth(t, a, b)
	local u = ramp(t, a, b)
	return u * u * (3 - 2 * u)
end
local function bell(t, a, b, c, d) return smooth(t, a, b) * (1 - smooth(t, c, d)) end
local function out3(u) return 1 - (1 - math.clamp(u, 0, 1)) ^ 3 end
local function out5(u) return 1 - (1 - math.clamp(u, 0, 1)) ^ 5 end
local function in3(u) return math.clamp(u, 0, 1) ^ 3 end
local function lerp(a, b, u) return a + (b - a) * u end
local function back(u)
	u = math.clamp(u, 0, 1) - 1
	return 1 + 2.7 * u * u * u + 1.7 * u * u
end
-- Repeatable random number from 0 to 1.
local function rnd(i, k)
	return (math.sin(i * 12.9898 + (k or 0) * 78.233 + 4.1) * 43758.5453) % 1
end
local function frameAt(times, t)
	if t < 0 or t >= times[#times] then return nil end
	for i = #times - 1, 1, -1 do
		if t >= times[i] then return i end
	end
	return nil
end

-- A layer that effects draw into. Pieces are kept between frames and hidden when unused.
-- How far, as a share of the battlefield height, effects may reach above and below it.
local REACH = 0.4
local Canvas = {}
Canvas.__index = Canvas
local function canvas(field, z)
	local frame = Instance.new("Frame")
	frame.Name = "PyreEffect"
	frame.BackgroundTransparency = 1
	-- Clip at the battlefield's left and right edges so fire never spills over the side menus.
	-- The layer reaches past the top and bottom, so rising flames still have room.
	frame.Position = UDim2.fromScale(0, -REACH)
	frame.Size = UDim2.fromScale(1, 1 + 2 * REACH)
	frame.ClipsDescendants = true
	frame.ZIndex = z
	frame.Parent = field
	return setmetatable({ frame = frame, field = field, dy = 0, pool = {}, used = 0, bars = {}, barsUsed = 0 }, Canvas)
end
function Canvas:begin()
	self.used, self.barsUsed = 0, 0
	self.dy = self.field.AbsoluteSize.Y * REACH
end
function Canvas:finish()
	for i = self.used + 1, #self.pool do self.pool[i].Visible = false end
	for i = self.barsUsed + 1, #self.bars do self.bars[i].Visible = false end
end
-- x, y: screen position inside the field. w, h: size in screen pixels.
function Canvas:put(name, x, y, w, h, angle, alpha, color, frame)
	if alpha ~= nil and alpha <= 0.01 or w < 0.5 or h < 0.5 then return end
	self.used += 1
	local view = self.pool[self.used]
	if not view then
		view = Instance.new("ImageLabel")
		view.BackgroundTransparency = 1
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.ScaleType = Enum.ScaleType.Stretch
		view.Parent = self.frame
		self.pool[self.used] = view
	end
	local art = ART[name]
	local index = (frame or 1) - 1
	view.ZIndex = self.used
	view.ImageContent = sheets[art[1]]
	view.ImageRectOffset = Vector2.new(art[2] + index % art[6] * art[4] + 1, art[3] + index // art[6] * art[5] + 1)
	view.ImageRectSize = Vector2.new(art[4] - 2, art[5] - 2)
	view.Position = UDim2.fromOffset(x, y + self.dy)
	view.Size = UDim2.fromOffset(w, h)
	view.Rotation = math.deg(angle or 0)
	view.ImageTransparency = 1 - (alpha or 1)
	view.ImageColor3 = color or WHITE
	view.Visible = true
end
function Canvas:bar(x, y, w, h, angle, color)
	self.barsUsed += 1
	local view = self.bars[self.barsUsed]
	if not view then
		view = Instance.new("Frame")
		view.BorderSizePixel = 0
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.ZIndex = 0
		view.Parent = self.frame
		self.bars[self.barsUsed] = view
	end
	view.BackgroundColor3 = color
	view.Position = UDim2.fromOffset(x, y + self.dy)
	view.Size = UDim2.fromOffset(w, h)
	view.Rotation = math.deg(angle)
	view.Visible = true
end

-- Painted smear behind a fast point, such as the staff head.
local function smear(layer, points, now, keep, width)
	while #points > 0 and now - points[1][1] > keep do table.remove(points, 1) end
	if #points < 2 or (points[1][2] - points[#points][2]).Magnitude < width * 0.5 then return end
	for _, band in BANDS do
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local w = width * 2 * band[1] * math.clamp(1 - (now - b[1]) / keep, 0, 1) ^ 1.2
			local d = b[2] - a[2]
			if w >= 1 and d.Magnitude > 0.5 then
				local mid = (a[2] + b[2]) / 2
				layer:bar(mid.X, mid.Y, d.Magnitude + w * 0.22, w, math.atan2(d.Y, d.X), band[2])
			end
		end
	end
end

-- Run one effect. step(t, behind, front) draws the frame for that moment, in clip seconds.
local function play(field, length, rate, step)
	-- Behind sits under every unit, front sits over them and their health bars.
	local behind, front = canvas(field, 0), canvas(field, 14)
	local t = 0
	local connection
	local function draw()
		behind:begin()
		front:begin()
		step(t, behind, front)
		behind:finish()
		front:finish()
	end
	local function stop()
		connection:Disconnect()
		behind.frame:Destroy()
		front.frame:Destroy()
	end
	connection = run.PreRender:Connect(function(dt)
		t += dt * rate
		if t >= length or not behind.frame.Parent or not field.Parent then
			stop()
			return
		end
		draw()
	end)
	draw()
end

local function center(object, field)
	return object.AbsolutePosition + object.AbsoluteSize * 0.5 - field.AbsolutePosition
end

-- Screen pixels per artboard pixel for a unit, and the ground between its feet.
local function stand(unit, field)
	local stage
	for _, child in unit:GetChildren() do
		if child:IsA("Frame") and child:FindFirstChildWhichIsA("UIAspectRatioConstraint") then stage = child break end
	end
	if stage then
		local side = stage.AbsoluteSize.X
		return side * figure / 1440, center(stage, field) + Vector2.new(0, side * (ground / 1440 - 0.5))
	end
	local size = unit.AbsoluteSize
	return nil, center(unit, field) + Vector2.new(0, size.Y * 0.464)
end

-- Steady flames on a burning unit.
local function burn(front, t, length, u, feet)
	if t < 0 or t > length then return end
	local s = back(ramp(t, 0, 0.22)) * (1 - in3(ramp(t, length - 0.4, length)))
	local h = 800 * u * math.max(s, 0.01)
	front:put("burn", feet.X, feet.Y + 40 * u - h / 2, 680 * u * (0.7 + 0.3 * s), h, 0, math.min(1, s * 1.4), nil, math.floor(t * 18) % 12 + 1)
end

local function fireball(field, speed, info)
	local GO, LAND = 0.405, 0.645
	local start
	play(field, LAND + 1.9, speed * rates.Attack, function(t, behind, front)
		local u, feet = info.target()
		local me = info.unit()
		local hand = info.hand()
		local chest = feet - Vector2.new(0, 540 * u)
		if t < GO then
			-- Heat gathers in her palm.
			local k = t / GO
			front:put("glow", hand.X, hand.Y, lerp(400, 870, k) * me, lerp(400, 870, k) * me, 0, 0.55 * k, ORANGE)
			if t > 0.04 and t < 0.37 then
				local q = ramp(t, 0.05, 0.36)
				local r = 256 * lerp(3, 0.6, 0.5 * (in3(q) + q)) * me
				front:put("ring", hand.X, hand.Y, r, r, 0, bell(t, 0.04, 0.14, 0.3, 0.37), nil, 2)
			end
			for i = 0, 9 do
				local a = (t - 0.02 * i) / 0.22
				if a > 0 and a < 1 then
					local ang = i * 1.9 + a * 1.8
					local r = 260 * (1 - a * a) * me
					local s = math.sin(a * math.pi) * me
					front:put("shard", hand.X + math.cos(ang) * r, hand.Y + math.sin(ang) * r, 38 * s, 58 * s, ang)
				end
			end
			local g = 430 * bell(t, 0.27, 0.33, 0.35, 0.405) * me
			front:put("glint", hand.X, hand.Y, g, g, t * 2)
			return
		end
		start = start or hand
		local way = chest - start
		local function path(k) return start + way * k - Vector2.new(0, 280 * me * k * (1 - k)) end
		if t < LAND + 0.4 then
			for i = 0, 17 do
				local k = (i + 0.5) / 18
				local age = t - GO - k * (LAND - GO)
				local life = 0.28 + 0.22 * rnd(i)
				if age > 0 and age < life then
					local a = age / life
					local p = path(k) + Vector2.new(0, (rnd(i, 1) - 0.5) * 150 * (0.35 + a) - 90 * a * a) * me
					local s = (0.75 + rnd(i, 3) * 0.7) * (1 - a) * me
					front:put("shard", p.X, p.Y, 60 * s, 90 * s, (rnd(i, 2) - 0.5) * 3 * a + 1.57)
				end
			end
		end
		if t < LAND then
			local k = ramp(t, GO, LAND)
			local e = lerp(k, k * k, 0.35)
			local p, q = path(e), path(e + 0.02)
			local grow = lerp(0.55, 1, out3(k * 2.2)) * me
			local ang = math.atan2(q.Y - p.Y, q.X - p.X)
			local ringAge = ramp(t, GO, GO + 0.24)
			front:put("ring", start.X, start.Y, 256 * lerp(0.25, 1, out3(ringAge)) * me, 512 * lerp(0.4, 1, out3(ringAge)) * me, math.atan2(way.Y, way.X), 1 - in3(ringAge), nil, if ringAge < 0.5 then 2 else 3)
			front:put("glow", p.X, p.Y, 1100 * grow, 800 * grow, ang, 0.5, ORANGE)
			-- The fireball's core sits right of the middle of its drawing.
			local w = 1024 * grow * lerp(0.75, 1, out3(k * 1.6))
			local shift = w * (0.5 - 400 / 512)
			front:put("ball", p.X + math.cos(ang) * shift, p.Y + math.sin(ang) * shift, w, 512 * grow, ang, 1, nil, math.floor((t - GO) * 30) % 8 + 1)
		else
			local a = t - LAND
			front:put("glow", chest.X, chest.Y, 1500 * u, 1500 * u, 0, 0.6 * (1 - out3(a / 0.5)), ORANGE)
			burn(front, a - 0.08, 1.75, u, feet)
			local f = frameAt(HIT, a)
			if f then front:put("hit", chest.X, chest.Y, 1120 * u, 1120 * u, 0, 1, nil, f) end
		end
	end)
end

local function flareCast(field, speed, info)
	local BURST = 0.92
	play(field, 1.9, speed * rates.Flare, function(t, behind, front)
		local u, feet = info.unit()
		local on = bell(t, 0.06, 0.34, 1.15, 1.5)
		local area = field.AbsoluteSize
		behind:put("shade", area.X * 0.5, area.Y * 0.5, area.X * 1.5, area.Y * 1.9, 0, 0.5 * bell(t, 0, 0.35, 0.95, 1.6), SHADE)
		behind:put("glow", feet.X, feet.Y, 1900 * u, 570 * u, 0, on * 0.5, ORANGE)
		local s = 1024 * lerp(0.5, 1.28, back(ramp(t, 0.06, 0.42))) * (1 + 0.16 * out3(ramp(t, BURST, BURST + 0.3))) * u
		behind:put("sigil", feet.X, feet.Y, s, s * 0.3, 0, on, GOLD:Lerp(CREAM, bell(t, BURST - 0.1, BURST, BURST + 0.05, BURST + 0.3)), math.floor(t * 9) % 6 + 1)
		local r = 256 * lerp(3.2, 5.4, out3(ramp(t, 0.2, 0.6))) * u
		behind:put("ring", feet.X, feet.Y, r, r * 0.3, 0, bell(t, 0.2, 0.45, 1, 1.4), nil, 2)
		if t > BURST and t < BURST + 0.5 then
			local k = (t - BURST) / 0.5
			local w = 256 * lerp(3, 22, out3(k)) * u
			behind:put("ring", feet.X, feet.Y, w, w * 0.3, 0, 1 - in3(k), nil, if k < 0.35 then 2 else 3)
		end
		for i = 0, 11 do
			local a = (t - 0.28 - 0.05 * i) / 0.34
			if a > 0 and a < 1 then
				behind:put("streak", feet.X + (rnd(i, 6) - 0.5) * 900 * u, feet.Y - 1300 * a * u, 300 * math.sin(a * math.pi) * u, 18 * u, -math.pi / 2, 0.85, GOLD)
			end
		end
		-- Petals climb in a spiral, then scatter with the burst.
		local blown = out3(ramp(t, BURST, BURST + 0.5))
		for i = 0, 25 do
			local a = t - (0.16 + 0.5 * i / 26)
			local life = 1.1 + 0.5 * rnd(i, 1)
			if a > 0 and a < life then
				local ang = i * 2.399 + a * (3.4 + rnd(i, 2))
				local reach = lerp(430, 330, ramp(a, 0, 0.6)) + 620 * blown * (0.5 + rnd(i, 3))
				local y = -40 - 1250 * a * (0.7 + 0.5 * rnd(i, 4)) - 260 * blown + 900 * math.max(t - BURST - 0.1, 0) ^ 2 + math.sin(ang) * 90
				local size = (0.55 + 0.4 * rnd(i, 5)) * smooth(a, 0, 0.12) * (1 - in3(a / life)) * u
				local layer = if math.sin(ang) > 0 then front else behind
				layer:put("petal", feet.X + math.cos(ang) * reach * u, feet.Y + y * u, 96 * size, 160 * size * (0.75 + 0.25 * math.sin(a * 14 + i)), ang * 1.4)
			end
		end
		-- The staff fire swells and bursts.
		local top = info.staff()
		local grow = bell(t, 0.4, 0.86, 1.1, 1.5)
		if grow > 0.01 then
			front:put("glow", top.X, top.Y, lerp(700, 1600, grow) * u, lerp(700, 1600, grow) * u, 0, grow * 0.55, ORANGE)
			local k = (0.5 + grow + 0.8 * bell(t, BURST - 0.02, BURST + 0.05, BURST + 0.12, BURST + 0.45)) * u
			front:put("staff", top.X, top.Y - 170 * k, 192 * k, 384 * k, 0, math.min(1, grow * 2), nil, math.floor(t * 16) % 8 + 1)
		end
		local b = t - BURST
		if b > 0 and b < 0.4 then
			local w = 512 * lerp(0.6, 2.7, out5(b / 0.4)) * u
			front:put("ring", top.X, top.Y, w, w, 0, 1 - in3(b / 0.4), nil, if b < 0.1 then 2 elseif b < 0.25 then 3 else 4)
			for i = 0, 12 do
				local a = b / 0.24
				if a < 1 then
					local ang = i * math.pi * 2 / 13 + (rnd(i, 7) - 0.5) * 0.3
					local d = lerp(150, 640, out5(a)) * u
					front:put("streak", top.X + math.cos(ang) * d, top.Y + math.sin(ang) * d, 384 * (1 - a) * u, 38 * (1 - a * a) * u, ang, 1, if i % 2 == 1 then CREAM else GOLD)
				end
			end
			if b < 0.22 then
				local k = 512 * lerp(0.6, 1.5, out5(b / 0.09)) * (1 - in3(ramp(b, 0.08, 0.22))) * u
				front:put("star", top.X, top.Y, k, k, b * 2)
			end
			if b < 0.07 then front:put("rays", top.X, top.Y, 1120 * u, 1120 * u) end
		end
	end)
end

local function flareHit(field, speed, info, order)
	local WARN, RISE = 0.60, 0.94 + 0.04 * order
	play(field, RISE + 2.3, speed * rates.Flare, function(t, behind, front)
		if t < WARN then return end
		local u, feet = info.target()
		local a = t - RISE
		local near = ramp(t, WARN, RISE)
		local s = 1024 * lerp(1.35, 0.8, out3(near)) * (1 + 0.35 * out3(ramp(a, 0, 0.2))) * u
		behind:put("sigil", feet.X, feet.Y, s, s * 0.3, 0, smooth(near, 0, 0.5) * (1 - smooth(a, 0.25, 0.6)), ORANGE:Lerp(CREAM, ramp(near, 0.5, 1)), 6 - math.floor(t * 11) % 6)
		behind:put("glow", feet.X, feet.Y, 1280 * u, 384 * u, 0, 0.6 * near * (1 - smooth(a, 0.35, 0.9)), ORANGE)
		if a < 0 then return end
		if a < 0.42 then
			local w = 256 * lerp(1.5, 7.2, out5(a / 0.42)) * u
			behind:put("ring", feet.X, feet.Y, w, w * 0.3, 0, 1 - in3(a / 0.42), nil, if a < 0.12 then 1 elseif a < 0.28 then 2 else 3)
		end
		behind:put("glow", feet.X, feet.Y - 560 * u, 1664 * u, 2560 * u, 0, 0.5 * (1 - smooth(a, 0.1, 0.8)), ORANGE)
		burn(front, a - 0.3, 1.95, u, feet)
		local f = frameAt(PILLAR, a)
		if f then front:put("pillar", feet.X, feet.Y - 930 * u, 1120 * u, 2100 * u, 0, 1, nil, f) end
	end)
end

-- Detonate from Gabr's video. The older drawing below still plays until its sheets are uploaded.
local function inferno(field, speed, info)
	local HIT = 0.95 / rates.Detonate
	local draw
	play(field, Inferno.length(HIT), speed, function(t, behind, front)
		local u, feet = info.target()
		local area = field.AbsoluteSize
		behind:put("shade", area.X * 0.5, area.Y * 0.5, area.X * 1.5, area.Y * 1.9, 0, 0.6 * bell(t, 0, 0.27, HIT, HIT + 0.46), SHADE)
		draw = draw or Inferno.battle(front.frame, HIT)
		draw(t, u, feet, front.dy)
	end)
end

local function detonate(field, speed, info)
	if Inferno.available("battle") then
		inferno(field, speed, info)
		return
	end
	local HIT_AT = 0.95
	local points = {}
	play(field, HIT_AT + 1.25, speed * rates.Detonate, function(t, behind, front)
		local u, feet = info.target()
		local me = info.unit()
		local c = feet - Vector2.new(0, 540 * u)
		local area = field.AbsoluteSize
		behind:put("shade", area.X * 0.5, area.Y * 0.5, area.X * 1.5, area.Y * 1.9, 0, 0.6 * bell(t, 0, 0.35, 0.95, 1.6), SHADE)
		-- Her staff cuts a burning arc.
		if t > 0.83 and t < 1.2 then
			if t < 1.06 then table.insert(points, { t, info.staff() }) end
			smear(front, points, t, 0.15, 115 * me)
		end
		local a = t - HIT_AT
		if a < 0 then
			local charge = ramp(t, 0.15, HIT_AT)
			local g = 256 * lerp(2, 4.5, charge) * (1 - 0.6 * ramp(t, 0.84, 0.94)) * u
			front:put("glow", c.X, c.Y, g, g, 0, charge * 0.6, ORANGE)
			for n, q in { { 0.18, 0.60 }, { 0.46, 0.90 } } do
				if t > q[1] and t < q[2] then
					local k = ramp(t, q[1], q[2])
					local w = 256 * lerp(7.2, 0.7, k * k * 0.6 + k * 0.4) * u
					front:put("ring", c.X, c.Y, w, w, t * (if n == 1 then 1 else -1), bell(k, 0, 0.2, 0.9, 1), nil, if k < 0.45 then 3 else 2)
				end
			end
			-- Every flame on the enemy is pulled into the ruby.
			for i = 0, 25 do
				local k = (t - 0.14 - 0.018 * i) / (0.36 + 0.12 * rnd(i))
				if k > 0 and k < 1 then
					local ang = i * 2.399 + k * k * 3.6
					local r = lerp(520 + 260 * rnd(i, 1), 20, k * k * (2 - k)) * u
					local s = (0.6 + 0.4 * rnd(i, 2)) * smooth(k, 0, 0.2) * (1 - 0.6 * k) * u
					front:put("petal", c.X + math.cos(ang) * r, c.Y + math.sin(ang) * r * 0.85, 96 * s, 160 * s, ang + math.pi + 0.5)
				end
			end
			for i = 0, 15 do
				local k = (t - 0.40 - 0.026 * i) / 0.15
				if k > 0 and k < 1 then
					local ang = i * 2.399 + 1
					local r = lerp(820, 90, k * k) * u
					front:put("streak", c.X + math.cos(ang) * r, c.Y + math.sin(ang) * r, 410 * math.sin(k * math.pi) * u, 23 * u, ang + math.pi, 1, GOLD)
				end
			end
			if t > 0.10 then
				local s = lerp(2.4, 1, out5(ramp(t, 0.10, 0.28))) * (1 + 0.22 * ramp(t, 0.3, 0.8)) * lerp(1, 0.35, in3(ramp(t, 0.83, HIT_AT))) * u
				local q = 11 * ramp(t, 0.5, 0.85) * u
				front:put("ruby", c.X + math.sin(t * 110) * q, c.Y + math.cos(t * 87) * q, 182 * s, 243 * s, 0, smooth(t, 0.10, 0.20))
				front:put("glow", c.X, c.Y, 420 * s, 420 * s, 0, in3(ramp(t, 0.6, HIT_AT)), CREAM)
			end
			local g2 = 540 * (bell(t, 0.20, 0.27, 0.29, 0.42) + 1.7 * bell(t, 0.82, 0.90, 0.93, 0.95)) * u
			local off = (1 - ramp(t, 0.7, 0.8)) * u
			front:put("glint", c.X + 26 * off, c.Y - 52 * off, g2, g2, t * 1.4)
			return
		end
		if a < 0.55 then
			local w = 256 * lerp(2, 14, out5(a / 0.55)) * u
			behind:put("ring", feet.X, feet.Y, w, w * 0.3, 0, 1 - in3(a / 0.55), nil, if a < 0.14 then 1 elseif a < 0.34 then 2 else 3)
		end
		front:put("glow", c.X, c.Y, lerp(2560, 3580, out3(a / 0.4)) * u, lerp(2560, 3580, out3(a / 0.4)) * u, 0, 0.85 * (1 - out3(a / 0.6)), if a < 0.05 then CREAM else ORANGE)
		local f = frameAt(BOOM, a)
		if f then front:put("boom", c.X, c.Y, 1720 * u, 1720 * u, 0, 1, nil, f) end
		if a < 0.46 then
			local w = 256 * lerp(2, 11.5, out5(a / 0.46)) * u
			front:put("ring", c.X, c.Y, w, w, 0, 1 - in3(a / 0.46), nil, if a < 0.06 then 1 elseif a < 0.16 then 2 elseif a < 0.3 then 3 else 4)
		end
		for i = 0, 6 do
			local life = 0.8 + 0.3 * rnd(i, 10)
			if a < life then
				local ang = i * 2.399 + rnd(i, 6) * 2.6
				local v = 1500 + 1500 * rnd(i, 7)
				local d = v * (1 - math.exp(-3.4 * a)) / 3.4
				local s = 0.34 * smooth(a, 0.05, 0.12) * (1 - in3(a / life)) * u
				front:put("ruby", c.X + math.cos(ang) * d * u, c.Y + ((math.sin(ang) - 0.35) * d + 780 * a * a) * u, 192 * s, 256 * s, a * (6 + i) * (if i % 2 == 1 then 1 else -1))
			end
		end
	end)
end

local last = setmetatable({}, { __mode = "k" }) -- one caster effect per Flare, however many enemies it hits

function Effects.cast(field, src, dest, move, speed, actor)
	if not ready then return end
	local info = {}
	local own, ownFeet = stand(src, field)
	if not own then return end
	function info.unit()
		local u, feet = stand(src, field)
		if u then own, ownFeet = u, feet end
		return own, ownFeet
	end
	function info.hand()
		if actor then return actor.point("Palm", 389, -867) - field.AbsolutePosition end
		return ownFeet + Vector2.new(389, -867) * own
	end
	function info.staff()
		if actor then return actor.point("Staff", -412, -1122) - field.AbsolutePosition end
		return ownFeet + Vector2.new(-412, -1122) * own
	end
	if src == dest then
		-- Hero page preview: show the hit beside her, at a smaller size.
		function info.target()
			local u, feet = info.unit()
			return u * 0.42, feet + Vector2.new(520, 0) * u
		end
	else
		local feet
		function info.target()
			if dest.Parent then
				local _, now = stand(dest, field)
				feet = now
			end
			return own, feet
		end
	end
	if move == "Flare" then
		local now = os.clock()
		local recent = last[src]
		if not recent or now - recent[1] > 0.1 then
			recent = { now, 0 }
			last[src] = recent
			flareCast(field, speed, info)
		else
			recent[2] += 1
		end
		flareHit(field, speed, info, recent[2])
	elseif move == "Detonate" then
		detonate(field, speed, info)
	else
		fireball(field, speed, info)
	end
end

return Effects
