-- Sparks, comet tails and the tap comet, drawn with one shared pool of small glowing dots.

local Art = require(script.Parent.Art)
local Parts = require(script.Parent.Parts)

local Light = {}
Light.__index = Light

local SPARKS, POOL = 150, 430
local GOLD, AMBER, VIOLET = 1, 2, 3
local clamp, mix, seed = Parts.ease.clamp, Parts.ease.mix, Parts.ease.seed
local pi = math.pi

function Light.new(parent, z)
	local self = setmetatable({ dots = {}, used = 0, sparks = {}, trail = {}, owed = 0, lastBurst = 0, clock = 0, random = Random.new() }, Light)
	self.sheet = {}
	for kind = 1, 3 do
		local image, offset, size = Art.cell(14 + kind)
		self.sheet[kind] = { image = image, offset = offset, size = size }
	end
	for i = 1, POOL do
		local dot = Instance.new("ImageLabel")
		dot.Name = "Dot"
		dot.BackgroundTransparency = 1
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Image = self.sheet[GOLD].image
		dot.ImageRectSize = self.sheet[GOLD].size
		dot.ImageRectOffset = self.sheet[GOLD].offset
		dot.ZIndex = z
		dot.Visible = false
		dot.Parent = parent
		self.dots[i] = { o = dot, kind = GOLD, shown = false }
	end
	local head = Instance.new("ImageLabel")
	head.Name = "CometHead"
	head.BackgroundTransparency = 1
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Image = Art.uri(Art.Scene.Arcs)
	head.ImageRectOffset = Vector2.new(768, 768)
	head.ImageRectSize = Vector2.new(256, 256)
	head.ZIndex = z + 1
	head.Visible = false
	head.Parent = parent
	self.head = head
	return self
end

function Light:dab(kind, x, y, size, alpha)
	if alpha < 0.012 or self.used >= POOL then
		return
	end
	self.used = self.used + 1
	local dot = self.dots[self.used]
	if dot.kind ~= kind then
		dot.kind = kind
		dot.o.ImageRectOffset = self.sheet[kind].offset
	end
	dot.o.Position = UDim2.fromOffset(x, y)
	dot.o.Size = UDim2.fromOffset(size, size)
	dot.o.ImageTransparency = 1 - math.min(1, alpha)
	if not dot.shown then
		dot.shown = true
		dot.o.Visible = true
	end
end

function Light:spark(x, y, vx, vy, life, size, kind)
	if #self.sparks < SPARKS then
		table.insert(self.sparks, { x = x, y = y, vx = vx, vy = vy, life = life, age = 0, size = size, kind = kind, tw = self.random:NextNumber() * 6.3 })
	end
end

-- A smooth curve from b to c, shaped by the points before and after, so a slow frame never bends the tail.
local function curve(a, b, c, d, u)
	return 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u)
end

local function keepYoung(list, limit)
	local n = 0
	for i = 1, #list do
		local p = list[i]
		if p.age < (limit or p.life) then
			n = n + 1
			list[n] = p
		end
	end
	for i = #list, n + 1, -1 do
		list[i] = nil
	end
end

-- x, y is where the star is. dt is 0 on the first frame of a part.
function Light:draw(s, x, y, part, dt)
	self.used = 0
	self.clock = self.clock + dt
	self.head.Visible = false
	if self.part ~= part then
		if part ~= "title" and part ~= "spark" then
			self.sparks, self.trail, self.lastBurst = {}, {}, 0
		end
		self.part, self.prev = part, nil
	end
	if s.fxO > 0 then
		self:move(s, s.leap and s.leap.x or x, s.leap and s.leap.y or y, part, dt)
		self:show(s)
	else
		self.sparks, self.trail = {}, {}
	end
	for i = self.used + 1, self.last or 0 do
		local dot = self.dots[i]
		if dot.shown then
			dot.shown = false
			dot.o.Visible = false
		end
	end
	self.last = self.used
end

function Light:move(s, x, y, part, dt)
	if dt <= 0 then
		return
	end
	local rnd = self.random
	local lift = -0.62 * s.flow
	local vx, vy = 0, 0
	if self.prev then
		vx, vy = (x - self.prev.x) / dt, (y - self.prev.y) / dt
	end
	self.owed = self.owed + s.spray * 0.8 * dt
	while self.owed > 1 do
		self.owed = self.owed - 1
		local a, v, q = rnd:NextNumber() * 2 * pi, 12 + 70 * rnd:NextNumber(), rnd:NextNumber()
		self:spark(x - vx * dt * q, y - vy * dt * q, math.cos(a) * v + vx * 0.1, math.sin(a) * v + vy * 0.1 + lift * (0.45 + 0.5 * rnd:NextNumber()),
			0.35 + 0.8 * rnd:NextNumber(), 5 + 12 * rnd:NextNumber() ^ 2.2, rnd:NextInteger(1, 3))
	end
	if s.burst > self.lastBurst then
		local n = part == "cover" and 30 or 50
		for i = 1, n do
			local a = i / n * 2 * pi + rnd:NextNumber() * 0.3
			local v = 90 + 460 * rnd:NextNumber() ^ 1.8
			self:spark(x, y, math.cos(a) * v, math.sin(a) * v + lift * 0.4, 0.35 + 0.6 * rnd:NextNumber(), 6 + 10 * rnd:NextNumber(), i % 3 + 1)
		end
	end
	self.lastBurst = s.burst
	local drag = math.exp(-2.3 * dt)
	for _, p in ipairs(self.sparks) do
		p.age = p.age + dt
		p.vx = p.vx * drag
		p.vy = lift * 0.7 + (p.vy - lift * 0.7) * drag
		p.x = p.x + p.vx * dt
		p.y = p.y + (p.vy + (s.flow > 0 and 0 or 26)) * dt
	end
	keepYoung(self.sparks)
	local trailing = s.tail > 0 or s.leap
	for _, p in ipairs(self.trail) do
		p.age = p.age + dt * (trailing and 1 or 3)
		p.y = p.y + lift * dt
	end
	keepYoung(self.trail, s.flow > 50 and 0.62 or 0.42)
	if trailing then
		table.insert(self.trail, { x = x, y = y, age = 0 })
	end
	self.prev = { x = x, y = y }
end

function Light:show(s)
	-- Comet tail: one unbroken taper from white heat to gold to nothing.
	local keep = s.flow > 50 and 0.62 or 0.42
	local trail, room = self.trail, 170
	local total = 0
	for i = 2, #trail do
		total = total + math.sqrt((trail[i].x - trail[i - 1].x) ^ 2 + (trail[i].y - trail[i - 1].y) ^ 2)
	end
	local gap = math.max(5, total / (room / 2))
	local strength = math.min(1, gap / 3 / 1.6)
	for i = #trail, 2, -1 do
		local p, q = trail[i], trail[i - 1]
		local length = math.sqrt((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2)
		if length < 420 then
			local before, after = trail[i + 1] or p, trail[i - 2] or q
			local n = math.max(1, math.ceil(length / gap))
			for j = 0, n - 1 do
				local u = j / n
				local f = clamp(1 - mix(p.age, q.age, u) / keep)
				local x, y, a = curve(before.x, p.x, q.x, after.x, u), curve(before.y, p.y, q.y, after.y, u), s.fxO * f * f
				local coma = f ^ 9
				self:dab(AMBER, x, y, 12 + 36 * f + 46 * coma * s.ss / 0.42, 0.24 * strength * 1.6 * a)
				self:dab(GOLD, x, y, 6 + 18 * f + 12 * coma, 0.62 * strength * 1.6 * a)
			end
		end
	end
	for _, p in ipairs(self.sparks) do
		local f = 1 - p.age / p.life
		self:dab(p.kind, p.x, p.y, p.size * (0.5 + 0.5 * f), s.fxO * f ^ 0.8 * math.min(1, p.age * 11) * (0.65 + 0.35 * math.sin(p.age * 24 + p.tw)))
	end
	if s.leap then
		self:flare(s.leap.x, s.leap.y, 110, s.fxO)
	end
	if s.comet > 0 then
		self:tapComet(s.cometU or s.tapT * 0.235 + 0.02, s.comet * s.fxO)
	end
end

function Light:flare(x, y, size, alpha)
	self.head.Visible = true
	self.head.Position = UDim2.fromOffset(x, y)
	self.head.Size = UDim2.fromOffset(size, size)
	self.head.ImageTransparency = 1 - alpha
end

-- A comet circling the words: bright head, a tail that thins and cools, and dust that scatters as it ages.
function Light:tapComet(u, o)
	local N = 88
	for i = N, 1, -1 do
		local f = i / N
		local x, y, near = Parts.comet(u - f * 0.66)
		local k, size = 1 - f, 0.7 + 0.45 * near
		self:dab(AMBER, x, y, (8 + 26 * k) * size, 0.3 * o * k * k)
		self:dab(GOLD, x, y, (5 + 10 * k * k) * size, 0.8 * o * k ^ 1.5)
	end
	local dust = 190
	for i = 0, dust - 1 do
		local at = i / dust
		local f = ((u - at) % 1) / 0.86
		if f < 1 then
			local lap = math.floor(u - at)
			local a, b, z = seed(i + lap * 7.3), seed(i * 1.7 + 31 + lap * 3.1), seed(i * 2.3 + 77)
			local x, y, near = Parts.comet(at)
			local wide = 1.5 + 15 * f ^ 0.7
			self:dab(z < 0.6 and GOLD or AMBER, x + (a + b - 1) * 2 * wide, y + (seed(i * 3.1 + 9 + lap) - 0.5) * 1.6 * wide + 9 * f * f,
				(4 + 7.5 * z * z) * (0.75 + 0.45 * near), o * (1 - f) ^ 1.35 * math.min(1, f * 40) * (0.6 + 0.4 * math.sin(self.clock * (5 + 9 * z) + i)))
		end
	end
	local x, y, near = Parts.comet(u)
	self.cometAt = { x = x, y = y }
	self:dab(AMBER, x, y, 80 * (0.8 + 0.4 * near), 0.4 * o)
	self:flare(x, y, 92 * (0.78 + 0.4 * near) * (1 + 0.05 * math.sin(self.clock * 11)), o)
end

return Light
