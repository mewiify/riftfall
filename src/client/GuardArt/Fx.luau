-- Guard's small effects: dust, a shield clang, glints, a gold ward. Plain on purpose; he is a common.
-- The sprites are painted into the empty corner of his own atlas when it loads (Fx.paint), so the effects
-- cost no extra image. An emitter lives in the square 1440 px space of the frame that holds it.
local Rig = require(script.Parent:WaitForChild("Rig"))

local Fx = {}
Fx.__index = Fx

local DEG = 180 / math.pi
local rng = Random.new()
local GOLD = Color3.fromRGB(255, 208, 120)
local STEEL = Color3.fromRGB(210, 218, 232)
local DUST = Color3.fromRGB(178, 160, 140)
local WARM = Color3.fromRGB(255, 240, 205)
local TINT = { gold = GOLD, steel = STEEL, dust = DUST, white = Color3.new(1, 1, 1), warm = WARM }

---------------------------------------------------------------- sprites
local function clamp01(v)
	return if v < 0 then 0 elseif v > 1 then 1 else v
end

-- Each returns coverage and brightness for a point in -1..1 across the sprite.
local SHAPES = {
	dot = function(u, v)
		local r = math.sqrt(u * u + v * v)
		return math.max(0, 1 - r) ^ 2.2, 1
	end,
	puff = function(u, v)
		local r, a = math.sqrt(u * u + v * v), math.atan2(v, u)
		local edge = 0.8 + 0.09 * math.sin(3 * a + 1.3) + 0.06 * math.sin(5 * a + 0.4) + 0.04 * math.sin(9 * a + 2)
		local cover = clamp01((edge - r) / (edge * 0.55)) ^ 1.2
		cover *= 0.84 + 0.16 * math.sin(7 * u + 3 * v) * math.sin(5 * v - 2 * u)
		return cover, 0.84 + 0.16 * clamp01(0.5 - v * 0.5)
	end,
	ring = function(u, v)
		local r = math.sqrt(u * u + v * v)
		return math.exp(-((r - 0.8) / 0.07) ^ 2), 1
	end,
	star = function(u, v)
		local ax, ay = math.abs(u), math.abs(v)
		local r = math.sqrt(u * u + v * v)
		local cover = math.max(0, 1 - ay) ^ 3 * math.exp(-(ax / 0.07) ^ 2) + math.max(0, 1 - ax) ^ 3 * math.exp(-(ay / 0.07) ^ 2)
		local d1, d2 = math.abs(u + v) * 0.7071, math.abs(u - v) * 0.7071
		cover += 0.35 * math.max(0, 1 - r) ^ 4 * (math.exp(-(d1 / 0.05) ^ 2) + math.exp(-(d2 / 0.05) ^ 2))
		cover += 0.9 * math.exp(-(r / 0.16) ^ 2)
		return math.min(1, cover), 1
	end,
	streak = function(u, v)
		local s = (u + 1) / 2
		return math.exp(-(v / 0.35) ^ 2) * s ^ 1.5 * clamp01((1 - s) * 8 - 0.15), 1
	end,
	chip = function(u, v)
		return clamp01((0.85 - math.abs(u) * 0.9 - math.abs(v)) * 6), 0.9 - 0.1 * u
	end,
	spark = function(u, v)
		local s = (u + 1) / 2
		return math.exp(-(v / 0.3) ^ 2) * s ^ 0.8 * clamp01((1 - s) * 6 - 0.15), 1
	end,
}

-- Paint every sprite into an RGBA buffer `width` pixels wide (the atlas, before it is uploaded).
function Fx.paint(pixels: buffer, width: number)
	for name, rect in Rig.sprites do
		local shape = SHAPES[name]
		if not shape then continue end
		local x0, y0, w, h = rect[1], rect[2], rect[3], rect[4]
		for py = 0, h - 1 do
			local v = (py + 0.5) / h * 2 - 1
			local row = ((y0 + py) * width + x0) * 4
			for px = 0, w - 1 do
				local cover, light = shape((px + 0.5) / w * 2 - 1, v)
				local level = math.round(255 * clamp01(light))
				local at = row + px * 4
				buffer.writeu8(pixels, at, level)
				buffer.writeu8(pixels, at + 1, level)
				buffer.writeu8(pixels, at + 2, level)
				buffer.writeu8(pixels, at + 3, math.round(255 * clamp01(cover)))
			end
		end
	end
end

---------------------------------------------------------------- emitter
function Fx.new(holder: GuiObject, content: Content)
	return setmetatable({ holder = holder, content = content, live = {}, pool = {}, layers = {} }, Fx)
end

function Fx:layer(front: boolean)
	local key = if front then "front" else "back"
	local frame = self.layers[key]
	if frame and frame.Parent then return frame end
	frame = Instance.new("Frame")
	frame.Name = if front then "GuardFxFront" else "GuardFxBack"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = if front then 16 else 1
	frame.Parent = self.holder
	self.layers[key] = frame
	return frame
end

-- One particle. Fields: sprite, x, y, size, and optionally vx, vy, gravity, drag, grow, ratio, life, delay,
-- alpha, fadeIn, fadeOut, color, rot, spin, orient (turn along its velocity), pulse (size swells and
-- shrinks), orbit {rx, ry, rate (turns a second), phase} round follow() or its start point.
function Fx:add(p)
	p.age = -(p.delay or 0)
	p.vx, p.vy = p.vx or 0, p.vy or 0
	p.life = p.life or 0.4
	p.rot = p.rot or 0
	table.insert(self.live, p)
	return p
end

function Fx:view(front: boolean)
	local view = table.remove(self.pool)
	if not view then
		view = Instance.new("ImageLabel")
		view.Name = "Fx"
		view.BackgroundTransparency = 1
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.ScaleType = Enum.ScaleType.Stretch
		view.ImageContent = self.content
	end
	view.Parent = self:layer(front)
	return view
end

function Fx:step(dt: number): boolean
	local live = self.live
	for i = #live, 1, -1 do
		local p = live[i]
		p.age += dt
		if p.age < 0 then continue end
		if p.age >= p.life then
			if p.view then
				p.view.Visible = false
				table.insert(self.pool, p.view)
			end
			table.remove(live, i)
			continue
		end
		local u = p.age / p.life
		if p.drag then
			local keep = math.exp(-p.drag * dt)
			p.vx *= keep
			p.vy *= keep
		end
		if p.gravity then p.vy += p.gravity * dt end
		p.x += p.vx * dt
		p.y += p.vy * dt
		local x, y = p.x, p.y
		if p.follow then
			local fx, fy = p.follow()
			if fx then x, y = fx, fy end
		end
		if p.orbit then
			local o = p.orbit
			local a = 2 * math.pi * (o.phase + o.rate * p.age)
			x += math.cos(a) * o.rx
			y += math.sin(a) * o.ry
		end
		local size = p.size
		if p.pulse then
			size *= math.sin(math.pi * u)
		elseif p.grow then
			size *= 1 + (p.grow - 1) * (1 - (1 - u) ^ 2)
		end
		local alpha = p.alpha or 1
		if p.fadeIn and p.fadeIn > 0 then alpha *= clamp01(p.age / p.fadeIn) end
		if p.fadeOut then
			alpha *= clamp01((p.life - p.age) / p.fadeOut)
		elseif not p.pulse then
			alpha *= (1 - u) ^ 1.4
		end
		if not p.view then
			local view = self:view(p.front ~= false)
			local rect = Rig.sprites[p.sprite]
			view.ImageRectOffset = Vector2.new(rect[1], rect[2])
			view.ImageRectSize = Vector2.new(rect[3], rect[4])
			view.ImageColor3 = p.color or WARM
			view.Visible = true
			p.view = view
		end
		local view = p.view
		view.ImageTransparency = 1 - alpha
		view.Position = UDim2.fromScale(x / 1440, y / 1440)
		view.Size = UDim2.fromScale(size / 1440, size * (p.ratio or 1) / 1440)
		view.Rotation = if p.orient then math.atan2(p.vy, p.vx) * DEG else p.rot + (p.spin or 0) * p.age
	end
	return #live > 0
end

-- Fade out and drop everything still playing.
function Fx:clear(after: number?)
	for _, p in self.live do
		p.life = math.max(0, p.age) + (after or 0)
		p.fadeOut = after
	end
end

function Fx:destroy()
	for _, frame in self.layers do frame:Destroy() end
	for _, view in self.pool do view:Destroy() end
	table.clear(self.live)
	table.clear(self.pool)
end

---------------------------------------------------------------- kinds
-- x, y are in the emitter's 1440 px space. Each returns the particles it made.
local KINDS = {}

function KINDS.dust(fx, x, y, a)
	local n, k = a.n or 4, a.size or 1
	local made = {}
	for i = 1, n do
		local side = if i % 2 == 0 then 1 else -1
		local spread = (i - (n + 1) / 2) / n
		table.insert(made, fx:add({ sprite = "puff", front = true, x = x + spread * 100 * k, y = y - 20 * k,
			vx = side * rng:NextNumber(70, 170) * k + spread * 60, vy = -rng:NextNumber(15, 55) * k, drag = 2.2,
			size = rng:NextNumber(70, 100) * k, grow = rng:NextNumber(1.7, 2.3), ratio = 0.78,
			life = rng:NextNumber(0.45, 0.7), alpha = 0.55, fadeIn = 0.05, color = TINT[a.color] or DUST,
			rot = rng:NextNumber(0, 360), spin = rng:NextNumber(-40, 40) }))
	end
	return made
end

function KINDS.ring(fx, x, y, a)
	local k = a.size or 1
	return { fx:add({ sprite = "ring", front = false, x = x, y = y - 6, size = 110 * k, grow = 4.2, ratio = 0.26,
		life = 0.42, alpha = 0.7, color = TINT[a.color] or DUST }) }
end

function KINDS.clang(fx, x, y, a)
	local k = a.size or 1
	local tint = TINT[a.color] or WARM
	local made = {
		fx:add({ sprite = "star", x = x, y = y, size = 150 * k, grow = 1.5, life = 0.2, alpha = 1, color = tint,
			rot = rng:NextNumber(0, 45), spin = 120 }),
		fx:add({ sprite = "ring", x = x, y = y, size = 70 * k, grow = 3, life = 0.22, alpha = 0.75, color = tint }),
	}
	for i = 1, math.round(5 + 2 * k) do
		local angle = math.rad(rng:NextNumber(-160, 20)) -- mostly up and out
		local speed = rng:NextNumber(520, 980) * k
		table.insert(made, fx:add({ sprite = "spark", x = x, y = y, vx = math.cos(angle) * speed,
			vy = math.sin(angle) * speed, gravity = 1700, drag = 1.5, size = rng:NextNumber(50, 80) * k, ratio = 0.25,
			orient = true, life = rng:NextNumber(0.22, 0.38), alpha = 1, color = if i % 3 == 0 then GOLD else tint }))
	end
	return made
end

function KINDS.glint(fx, x, y, a)
	local k = a.size or 1
	return { fx:add({ sprite = "star", x = x, y = y, size = 130 * k, pulse = true, life = 0.5, alpha = 1,
		color = TINT[a.color] or WARM, spin = 90 }) }
end

function KINDS.rise(fx, x, y, a)
	local k, n = a.size or 1, a.n or 8
	local tint = TINT[a.color] or GOLD
	local made = {}
	for i = 1, n do
		local big = i % 3 == 0
		table.insert(made, fx:add({ sprite = if big then "star" else "dot", front = i % 2 == 0,
			delay = (i - 1) / n * 0.45, x = x + rng:NextNumber(-280, 320) * k, y = y - rng:NextNumber(0, 260) * k,
			vx = rng:NextNumber(-20, 20), vy = -rng:NextNumber(220, 360) * k, drag = 0.6,
			size = rng:NextNumber(22, 40) * k * (if big then 1.8 else 1), life = rng:NextNumber(0.75, 1.05),
			alpha = 0.9, fadeIn = 0.25, color = tint, spin = 60 }))
	end
	return made
end

-- Stars that circle until cleared (the actor clears them when he stops reeling).
function KINDS.stars(fx, x, y, a)
	local k = a.size or 1
	local made = {}
	for i = 1, 3 do
		table.insert(made, fx:add({ sprite = "star", x = x, y = y, life = a.life or 1e6, alpha = 1, fadeIn = 0.15,
			fadeOut = 0.2, size = 60 * k, color = Color3.fromRGB(255, 226, 120), spin = 180, follow = a.follow,
			orbit = { rx = 120 * k, ry = 34 * k, rate = a.rate or 1.05, phase = (i - 1) / 3 } }))
	end
	return made
end

function KINDS.streak(fx, x, y, a)
	local n = a.n or 3
	local made = {}
	for i = 1, n do
		table.insert(made, fx:add({ sprite = "streak", front = false, delay = (i - 1) * 0.03,
			x = x + rng:NextNumber(-60, 60), y = y + (i - (n + 1) / 2) * 140 + rng:NextNumber(-30, 30),
			vx = -rng:NextNumber(700, 1000), size = rng:NextNumber(220, 320), ratio = 0.09, life = 0.24, alpha = 0.55,
			color = WARM }))
	end
	return made
end

function KINDS.ward(fx, x, y, a)
	local k = a.size or 1
	return {
		fx:add({ sprite = "dot", x = x, y = y, size = 420 * k, grow = 1.25, life = 0.45, alpha = 0.45, fadeIn = 0.05,
			color = GOLD }),
		fx:add({ sprite = "ring", x = x, y = y, size = 260 * k, grow = 2.6, life = 0.55, alpha = 0.85, color = GOLD }),
		fx:add({ sprite = "ring", x = x, y = y, size = 200 * k, grow = 2.0, life = 0.5, alpha = 0.5, color = WARM,
			delay = 0.08 }),
	}
end

-- A bash landing on its target.
function KINDS.impact(fx, x, y, a)
	local k = a.size or 1
	local made = KINDS.clang(fx, x, y, { size = 1.3 * k })
	table.insert(made, fx:add({ sprite = "ring", x = x, y = y, size = 160 * k, grow = 3.2, life = 0.3, alpha = 0.6,
		color = Color3.new(1, 1, 1) }))
	for _ = 1, 4 do
		local angle = math.rad(rng:NextNumber(-170, 10))
		local speed = rng:NextNumber(300, 600) * k
		table.insert(made, fx:add({ sprite = "chip", x = x, y = y, vx = math.cos(angle) * speed,
			vy = math.sin(angle) * speed, gravity = 1800, size = rng:NextNumber(18, 28) * k, life = 0.45, alpha = 1,
			color = DUST, rot = rng:NextNumber(0, 90), spin = rng:NextNumber(-300, 300) }))
	end
	return made
end

function Fx:spawn(kind: string, x: number, y: number, args: { [string]: any }?)
	local make = KINDS[kind]
	if not make then return {} end
	return make(self, x, y, args or {})
end

return Fx
