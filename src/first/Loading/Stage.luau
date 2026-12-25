-- Builds the loading screen's pictures once, then draws a picture description from Parts.luau every frame.
-- Everything sits on one canvas of 1280 x 720 units, scaled to fit. Skies and covers fill the whole screen.

local Art = require(script.Parent.Art)
local Heroes = require(script.Parent.Heroes)
local Light = require(script.Parent.Light)
local Parts = require(script.Parent.Parts)

local E = Parts.ease
local ramp, out, both, mix, clamp = E.ramp, E.out, E.both, E.mix, E.clamp
local offset = UDim2.fromOffset
local NIGHT, GOLD, CREAM = Color3.fromHex("070A1C"), Color3.fromHex("FFDE93"), Color3.fromHex("FFF8E9")

local Stage = {}
Stage.__index = Stage

local function make(class, parent, name, z, props)
	local o = Instance.new(class)
	o.Name = name
	o.ZIndex = z
	o.BorderSizePixel = 0
	if class ~= "Frame" then
		o.BackgroundTransparency = 1
	end
	for key, value in pairs(props or {}) do
		o[key] = value
	end
	o.Parent = parent
	return o
end

local MIDDLE = Vector2.new(0.5, 0.5)
-- A picture placed by its middle. rect is {x, y, w, h} inside the sheet.
local function picture(parent, name, z, image, rect, props)
	local o = make("ImageLabel", parent, name, z, { AnchorPoint = MIDDLE, Image = image, Visible = false })
	if rect then
		o.ImageRectOffset, o.ImageRectSize = Vector2.new(rect[1], rect[2]), Vector2.new(rect[3], rect[4])
	end
	for key, value in pairs(props or {}) do
		o[key] = value
	end
	return o
end

local function fades(...) -- see-through amount at each point along a gradient
	local list = {}
	for _, p in ipairs({ ... }) do
		table.insert(list, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(list)
end

local function show(o, alpha) -- pictures
	local on = alpha > 0.004
	if o.Visible ~= on then
		o.Visible = on
	end
	if on then
		o.ImageTransparency = 1 - math.min(1, alpha)
	end
	return on
end
local function cover(o, alpha) -- plain colour
	local on = alpha > 0.004
	if o.Visible ~= on then
		o.Visible = on
	end
	if on then
		o.BackgroundTransparency = 1 - math.min(1, alpha)
	end
	return on
end
local function place(o, x, y, w, h, turn)
	o.Position = offset(x, y)
	o.Size = offset(w, h)
	if turn then
		o.Rotation = turn
	end
end

local ICON_BOX = 150
local LOGO_W, LOGO_H = 2172, 724
local GLOW, RING = { 0, 0, 512, 512 }, { 512, 0, 512, 512 }

-- A line made of short bars, lit up to any point along it.
local function bars(parent, name, z, line, count, thick, color, glow)
	local list = {}
	for i = 1, count do
		local x1, y1 = line((i - 1) / count)
		local x2, y2 = line(i / count)
		local long = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
		list[i] = {
			x = (x1 + x2) / 2, y = (y1 + y2) / 2, long = long, turn = math.deg(math.atan2(y2 - y1, x2 - x1)),
			bar = make("Frame", parent, name, z, { AnchorPoint = MIDDLE, BackgroundColor3 = color, Visible = false }),
			glow = glow and picture(parent, name .. "Glow", z - 1, glow.image, glow.rect, { ImageColor3 = glow.color }) or nil,
			thick = thick,
		}
	end
	return list
end

function Stage.new(gui)
	local self = setmetatable({ gui = gui, drift = 0, motes = {}, clouds = {}, heat = {}, strikes = {}, storm = {}, arcs = {} }, Stage)
	local uri = {}
	for name, id in pairs(Art.Scene) do
		uri[name] = Art.uri(id)
	end

	local root = make("Frame", gui, "Stage", 1, { Size = offset(1280, 720), AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1 })
	self.root = root
	self.scale = Instance.new("UIScale")
	self.scale.Parent = root
	local function full(name, z, color)
		return make("Frame", root, name, z, { AnchorPoint = MIDDLE, Position = offset(640, 360), BackgroundColor3 = color, Visible = false })
	end

	self.fulls = {}
	local function sheet(name, z, color)
		local o = full(name, z, color)
		table.insert(self.fulls, o)
		return o
	end
	local function gradient(o, stops)
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		local keys = {}
		for i, c in ipairs(stops) do
			keys[i] = ColorSequenceKeypoint.new(c[1], Color3.fromHex(c[2]))
		end
		g.Color = ColorSequence.new(keys)
		g.Parent = o
	end

	-- Skies
	self.floor = sheet("Night", 1, NIGHT)
	self.dawn = sheet("Dawn", 2, Color3.new(1, 1, 1))
	gradient(self.dawn, { { 0, "C79AD6" }, { 0.48, "FFC3A6" }, { 1, "FFF0CF" } })
	self.stormSky = sheet("Storm", 3, Color3.new(1, 1, 1))
	gradient(self.stormSky, { { 0, "141A58" }, { 0.55, "3B2C98" }, { 1, "7B54CF" } })
	self.sky = picture(root, "Sky", 4, uri.Sky)
	self.horizon = picture(root, "Horizon", 5, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("B79BFF") })
	self.horizonCore = picture(root, "HorizonCore", 6, uri.Glow, GLOW)
	self.shock = picture(root, "Shock", 6, uri.Glow, RING, { ImageColor3 = Color3.fromHex("E9DBFF") })
	self.farGlow1 = picture(root, "FarGlow", 5, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("A79BFF") })
	self.farGlow2 = picture(root, "FarGlow", 5, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("A79BFF") })
	self.farBolt1 = picture(root, "FarBolt", 6, uri.Glow, { 0, 512, 490, 460 })
	self.farBolt2 = picture(root, "FarBolt", 6, uri.Glow, { 512, 512, 490, 459 })
	self.flash = sheet("Flash", 7, Color3.fromHex("CDBBFF"))
	self.meadow = picture(root, "Meadow", 8, uri.Meadow)
	self.meadowEdge = Instance.new("UIGradient")
	self.meadowEdge.Rotation = 90
	self.meadowEdge.Enabled = false
	self.meadowEdge.Parent = self.meadow

	-- Clouds, with the star's glow between the far and near ones
	for i, c in ipairs(Parts.CLOUDS) do
		local deck = c.sheet == "CloudDecks"
		local rect = deck and { 0, (c.cell - 1) * 341, 825, 341 } or { 0, (c.cell - 1) * 512, 990, 511 }
		self.clouds[i] = picture(root, "Cloud", 10 + i + (i > 9 and 1 or 0), uri[c.sheet], rect, { Size = offset(c.w, c.w * 620 / (deck and 1500 or 1200)) })
	end
	self.aura = picture(root, "Aura", 20, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("A593FF") })
	self.mist = sheet("Mist", 30, NIGHT)

	-- Roblox's join screen, the eclipse, light motes
	self.shade = full("Shade", 31, NIGHT)
	local dim = Instance.new("UIGradient")
	dim.Rotation = 90
	dim.Transparency = fades({ 0, 1 }, { 1, 0.15 })
	dim.Parent = self.shade
	self.join = sheet("Join", 32, Color3.fromHex("1B1D23"))
	self.iconBox = make("Frame", root, "IconBox", 33, { AnchorPoint = MIDDLE, Position = offset(640, 320), Size = offset(ICON_BOX, ICON_BOX), BackgroundColor3 = Color3.fromHex("101330"), Visible = false })
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 26)
	round.Parent = self.iconBox
	self.icon = picture(root, "Icon", 34, uri.Icon)
	local function text(name, z, x, y, w, h, size, color, font, weight, align)
		return make("TextLabel", root, name, z, {
			Position = offset(x, y), Size = offset(w, h), TextSize = size, TextColor3 = color, Text = "", Visible = false, TextWrapped = true,
			FontFace = if typeof(font) == "string" then Font.new(font, weight) else Font.fromEnum(font, weight), TextXAlignment = align or Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		})
	end
	-- Montserrat is not an Enum.Font item (indexing it errors and stopped the whole loading screen), so it is
	-- named by its built-in font family instead. text() takes either.
	local W, X = Enum.FontWeight, Enum.TextXAlignment
	local F = { Merriweather = Enum.Font.Merriweather, Montserrat = "rbxasset://fonts/families/Montserrat.json" }
	self.joinName = text("JoinName", 34, 340, 420, 600, 34, 28, Color3.new(1, 1, 1), F.Montserrat, W.Bold, X.Center)
	self.joinName.Text = "Riftfall"
	self.joinNote = text("JoinNote", 34, 340, 458, 600, 26, 18, Color3.fromHex("C3C7D1"), F.Montserrat, W.Medium, X.Center)
	self.joinNote.Text = "Joining from Roblox"
	self.disc = make("Frame", root, "Eclipse", 35, { AnchorPoint = MIDDLE, BackgroundColor3 = NIGHT, Visible = false })
	local circle = Instance.new("UICorner")
	circle.CornerRadius = UDim.new(0.5, 0)
	circle.Parent = self.disc
	self.ink = sheet("Ink", 35, NIGHT)
	self.corona = picture(root, "Corona", 36, uri.Glow, RING)
	local tints = { "FFDFA0", "C9A4FF", "FFF3D8" }
	local random = Random.new(7)
	for i = 1, 36 do
		self.motes[i] = {
			o = picture(root, "Mote", 37, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex(tints[i % 3 + 1]) }),
			a = math.rad(i * 137.5 % 360), r = random:NextNumber(),
		}
	end
	self.moteClock = 0

	-- Hero spotlight: one picture and one tip, changed as heroes are dealt
	self.hero = picture(root, "Hero", 40, "", { 0, 0, 784, 840 })
	self.heroName = text("HeroName", 41, 92, 300, 420, 68, 56, GOLD, F.Merriweather, W.Regular)
	self.heroName.TextWrapped = false
	self.heroTip = text("HeroTip", 41, 92, 382, 420, 170, 22, CREAM, F.Montserrat, W.Medium)
	self.heroTip.LineHeight = 1.2

	-- Logo, its orbit and the progress line
	self.logo = picture(root, "Logo", 45, uri.Logo)
	self.wipe = Instance.new("UIGradient")
	self.wipe.Rotation = 5
	self.wipe.Enabled = false
	self.wipe.Parent = self.logo
	local big = Parts.BIG
	self.swoosh = bars(root, "Orbit", 47, function(k)
		local x, y = Parts.orbitLine(k)
		return big.x + (x - 1086) * big.s, big.y + (y - 362) * big.s
	end, 64, 7, Color3.fromHex("FFF3D0"), { image = uri.Glow, rect = GLOW, color = Color3.fromHex("FFD98A") })
	self:measure()
	self.progressName = text("ProgressName", 48, 92, 676, 500, 26, 19, CREAM, F.Montserrat, W.Bold)
	self.progressNumber = text("ProgressNumber", 48, 988, 676, 200, 26, 19, GOLD, F.Montserrat, W.Bold, X.Right)

	-- Star light and lightning
	self.flare = picture(root, "Flare", 50, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("D9BFF2") })
	self.flareCore = picture(root, "FlareCore", 51, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("FFF6DC") })
	self.streak = picture(root, "Streak", 51, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("F1DDFF") })
	for i = 1, 3 do
		self.strikes[i] = picture(root, "Strike", 52, uri["Strike" .. i])
		self.storm[i] = picture(root, "Burst", 52, uri.Arcs, { (i - 1) % 2 * 512, math.floor((i - 1) / 2) * 512, 512, 512 })
		self.arcs[i] = picture(root, "Arc", 53, uri.Arcs, { 512 + (i - 1) % 2 * 256, 512 + math.floor((i - 1) / 2) * 256, 256, 256 })
	end

	-- Tap prompt
	self.tapShade = picture(root, "TapShade", 55, uri.Glow, GLOW, { ImageColor3 = Color3.fromHex("0B0D2B") })
	self.tap = text("Tap", 56, 640, 538, 420, 52, 36, Color3.new(1, 1, 1), F.Merriweather, W.Bold, X.Center)
	self.tap.AnchorPoint = MIDDLE
	self.tap.TextYAlignment = Enum.TextYAlignment.Center
	self.tap.Text = "Tap to begin"
	self.tap.TextStrokeColor3 = Color3.fromHex("0B0D2B")
	self.tapShine = Instance.new("UIGradient")
	self.tapShine.Rotation = 15
	self.tapShine.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("FFE3A3")), ColorSequenceKeypoint.new(0.42, Color3.fromHex("FFE3A3")),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.58, Color3.fromHex("FFE3A3")), ColorSequenceKeypoint.new(1, Color3.fromHex("FFE3A3")),
	})
	self.tapShine.Parent = self.tap

	self.light = Light.new(root, 60)

	-- The star: 15 stages from the logo's own star to white heat. Two neighbours are blended at a time.
	for i = 0, 14 do
		local image, at, size = Art.cell(i)
		self.heat[i] = picture(root, "Star", 70, image, { at.X, at.Y, size.X, size.Y })
	end

	self:fit()
	self.link = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:fit()
	end)
	return self
end

-- The progress line sits under the hero, lower and shorter on portrait screens.
-- ReplicatedFirst loads before the battle atlas is available. Keep only a small, flat copy.
function Stage:prepareEmbedded(id)
	local img
	local ok = pcall(function()
		local enc = game:GetService("EncodingService")
		local data = require(script.Parent:WaitForChild(id .. "1", 8)) .. require(script.Parent:WaitForChild(id .. "2", 8))
		local rgba = enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(data)), (Enum :: any).CompressionAlgorithm.Zstd)
		local size = Vector2.new(280, 300)
		assert(buffer.len(rgba) == size.X * size.Y * 4, "Unexpected spotlight size")
		img = assert(game:GetService("AssetService"):CreateEditableImage({Size = size}), "Spotlight image unavailable")
		img:WritePixelsBuffer(Vector2.zero, size, rgba)
	end)
	if not ok or not self.gui.Parent then
		if img then img:Destroy() end
		return false
	end
	self.embedded = self.embedded or {}
	self.embedded[id] = img
	self.gui.Destroying:Once(function() img:Destroy() end)
	return true
end

function Stage:progressAt(k)
	if not self.progressLine then
		self.progressLine = Parts.line({ { 92, 606 }, { 400, 690 }, { 880, 692 }, { 1188, 588 } })
	end
	local x, y = self.progressLine(k)
	if self.tall then
		return 640 + (x - 640) * 0.68, y + self.low - 765
	end
	return x, y
end

function Stage:measure()
	for _, b in ipairs(self.progress or {}) do
		b.bar:Destroy()
		b.lit:Destroy()
	end
	self.low = self.low or 720
	self.progress = bars(self.root, "Progress", 46, function(k)
		return self:progressAt(k)
	end, 72, 3, CREAM)
	for _, b in ipairs(self.progress) do
		b.bar.Size, b.bar.Position, b.bar.Rotation = offset(b.long, 3), offset(b.x, b.y), b.turn
		b.lit = make("Frame", self.root, "ProgressLit", 47, { AnchorPoint = MIDDLE, BackgroundColor3 = Color3.fromHex("FFD98A"), Size = offset(b.long + 1, 6), Position = offset(b.x, b.y), Rotation = b.turn, Visible = false })
	end
end

function Stage:fit()
	local size = self.gui.AbsoluteSize
	local w, h = math.max(1, size.X), math.max(1, size.Y)
	self.tall = w < h
	local k = self.tall and w / 860 or math.min(w / 1280, h / 720)
	self.scale.Scale = k
	self.w, self.h = w / k, h / k -- the screen, in stage units
	self.low = 360 + self.h / 2 -- its bottom edge
	self.grow = math.max(self.w / 1280, self.h / 720) -- how much a 1280 x 720 sky must grow to fill it
	for _, o in ipairs(self.fulls) do
		o.Size = offset(self.w + 4, self.h + 4)
	end
	self.shade.Size = offset(self.w + 4, self.h * 0.42)
	self.shade.Position = offset(640, self.low - self.h * 0.21 + 2)
	self.small = nil
	if self.tall then
		-- Portrait: logo, hero, tip and progress from top to bottom. The hero takes the room that is left.
		self.heroH = math.min(823, self.h - 700)
		self.small = { x = 640, y = self.low - 440 - self.heroH - 130, s = 0.3 }
		place(self.heroName, 240, self.low - 420, 800, 84)
		self.heroName.TextSize = 70
		place(self.heroTip, 240, self.low - 326, 800, 190)
		self.heroTip.TextSize = 32
		place(self.progressName, 270, self.low - 58, 500, 40)
		place(self.progressNumber, 810, self.low - 58, 200, 40)
		self.progressName.TextSize, self.progressNumber.TextSize = 30, 30
	else
		place(self.heroName, 92, 300, 420, 68)
		self.heroName.TextSize = 56
		place(self.heroTip, 92, 382, 420, 170)
		self.heroTip.TextSize = 22
		place(self.progressName, 92, 676, 500, 26)
		place(self.progressNumber, 988, 676, 200, 26)
		self.progressName.TextSize, self.progressNumber.TextSize = 19, 19
	end
	self:measure()
end

-- The hub crops the same meadow a little differently, so the fall lands on the hub's own picture.
function Stage:landOn(picture)
	local size = picture.AbsoluteSize / self.scale.Scale
	local x, y = self:toCanvas(picture.AbsolutePosition + picture.AbsoluteSize / 2)
	local w = math.max(size.X, size.Y * 16 / 9)
	self.landing = { x = x, y = y, w = w, h = w * 9 / 16 }
end

-- Where a point on the screen is on the canvas, so the star can land on the hub's own logo.
function Stage:toCanvas(point)
	local k = self.scale.Scale
	local at = (point - self.gui.AbsolutePosition - self.gui.AbsoluteSize / 2) / k
	return at.X + 640, at.Y + 360
end

function Stage:draw(show_, dt)
	show_.small = self.small -- where this screen keeps the small logo
	local s, part, t = show_:picture(), show_.part, show_.t
	self.drift = self.drift + dt
	local drift = self.drift
	local jx, jy = s.shake * math.sin(drift * 71), s.shake * math.sin(drift * 93 + 1)
	local lid = 1 - s.veil

	-- Skies. T is the time since the fall began.
	local T = s.dive
	local depth = T and Parts.depth(T) or 0
	cover(self.floor, part == "home" and lid or 1)
	local g = self.grow * (s.sky + 0.00055 * depth)
	local ox, oy = 640 + 6 * self.grow, 360 + 240 * self.grow -- the sky grows from just below its horizon
	local function skyPoint(x, y)
		return ox + (x - 646) * g + jx, oy + (y - 600) * g + jy - depth * 0.16
	end
	local x, y = skyPoint(640, 360)
	place(self.sky, x, y, 1280 * g, 720 * g)
	show(self.sky, (T and 1 - ramp(T, 1.12, 1.3) or 1) * (part == "home" and lid or 1))
	x, y = skyPoint(640, 600)
	show(self.horizon, clamp(s.horizon) * 0.8)
	place(self.horizon, x, y, 1700 * g, 620 * g)
	show(self.horizonCore, clamp(s.horizon) * 0.8)
	place(self.horizonCore, x, y, 620 * g, 200 * g)
	local ring = (s.shock > 0 and s.shock < 1) and 1 - s.shock or 0
	local wide = (0.08 + 1.5 * out(clamp(s.shock))) * g
	show(self.shock, ring * 0.8)
	place(self.shock, x, y, 1100 * wide, 132 * wide)
	local function far(glow, bolt, v, gx, gy, bx, by, bw, bh)
		local fx, fy = skyPoint(gx, gy)
		show(glow, 0.75 * v)
		place(glow, fx, fy, 760 * g, 420 * g)
		fx, fy = skyPoint(bx, by)
		show(bolt, ramp(v, 0.35, 0.8))
		place(bolt, fx, fy, bw * g, bh * g)
	end
	far(self.farGlow1, self.farBolt1, s.far1, 190, 495, 265, 480, 230, 216)
	far(self.farGlow2, self.farBolt2, s.far2, 1110, 485, 1085, 469, 250, 234)
	cover(self.flash, s.flash > 0.01 and 0.22 * s.flash or 0)
	cover(self.stormSky, (T and T > 0.5 and T < 2.4) and 1 - both(ramp(T, 2, 2.36)) or 0)
	cover(self.dawn, (T and T > 1.9 and T < 3.4) and 1 or 0)
	for i, c in ipairs(Parts.CLOUDS) do
		local o, alpha = self.clouds[i], 0
		if T then
			local cy = 360 + (Parts.depth(c.at) - depth) * c.speed
			local half = o.Size.Y.Offset / 2
			if cy - half < self.low and cy + half > 720 - self.low then
				alpha = ramp(T, 0.45, 0.75) * ramp(T, c.at - 0.66, c.at - 0.42) * (1 - ramp(T, 3.08, 3.36))
				o.Position = offset(c.x + jx * c.speed, cy + jy * c.speed)
			end
		end
		show(o, alpha)
	end
	if T then
		self.mist.BackgroundColor3 = Color3.fromHex(T < 1.7 and "2C3190" or T < 2.5 and "C79AE0" or "FFE6C8")
	end
	cover(self.mist, T and 0.5 * math.sin(math.pi * ramp(T, 0.95, 1.5)) + 0.42 * math.sin(math.pi * ramp(T, 2, 2.5)) + 0.3 * math.sin(math.pi * ramp(T, 2.5, 3.1)) or 0)

	-- The meadow rises into place under a soft edge, then lands exactly where the hub keeps it.
	if show(self.meadow, (T and T > 2.3) and lid or 0) then
		local land = out(ramp(T, 2.3, Parts.FALL)) -- still by the time it fades into the hub
		local below = 640 * self.h / 720 * (1 - both(ramp(T, 2.3, 3.34)))
		local m = mix(1.14, 1, land)
		local l = self.landing or { x = 640, y = 360, w = 1280 * self.grow, h = 720 * self.grow }
		local w, h = l.w * m, l.h * m
		place(self.meadow, l.x, l.y + 44 * (1 - land) + below, w, h)
		local soft = below > 0.5
		if self.meadowEdge.Enabled ~= soft then
			self.meadowEdge.Enabled = soft
		end
		if soft then
			local a = clamp(math.min(50, below * 0.2) / h, 0.0005, 0.4)
			local b = clamp(math.min(300, below * 1.1) / h, a + 0.0005, 0.8)
			self.meadowEdge.Transparency = fades({ 0, 1 }, { a, 1 }, { b, 0 }, { 1, 0 })
		end
	end

	-- Join screen and eclipse
	local joined = s.join > 0
	cover(self.join, joined and 1 or 0)
	self.iconBox.Visible, self.joinName.Visible, self.joinNote.Visible = joined, joined, joined
	if joined then
		local icon = 1 - ramp(t, 0.78, 1.08)
		local shrink = 1 - 0.07 * s.joinFade
		cover(self.iconBox, icon)
		show(self.icon, icon)
		place(self.iconBox, 640, 320, ICON_BOX * shrink, ICON_BOX * shrink)
		place(self.icon, 640, 320, 136 * shrink, 136 * shrink)
		self.joinName.TextTransparency, self.joinNote.TextTransparency = s.joinFade, s.joinFade
	else
		self.icon.Visible = false
	end
	local reach = math.max(1, math.sqrt(self.w ^ 2 + (self.h + 120) ^ 2) / 2 / 1000) -- big enough to swallow any screen
	local open = math.max(0, s.ink) * reach
	local whole = s.ink >= 1
	cover(self.ink, whole and s.inkO or 0)
	cover(self.disc, (s.ink > 0 and not whole) and s.inkO or 0)
	place(self.disc, 640, 300, 2130 * open, 2130 * open)
	show(self.corona, s.corona)
	place(self.corona, 640, 300, 2800 * open, 2800 * open)

	-- Light motes share one clock so they never restart between parts.
	self.moteClock = self.moteClock + (self.calm and 0 or dt * s.rush)
	local moteFade = s.moteO * (s.home >= 0 and math.max(0, 1 - s.home) or 1)
	for _, m in ipairs(self.motes) do
		local f = (m.r + self.moteClock) % 1
		local a = math.min(0.9, f * 1.4) * (1 - ramp(f, 0.86, 1)) * moteFade
		if show(m.o, a) then
			local d, stretch, size = 24 + f * f * 860, 1 + math.abs(s.rush) * 20 * f, 14 * (0.35 + 0.75 * f)
			local my = math.sin(m.a) * d * 0.72 - ((not s.dive and s.logoO < 1) and 60 * (1 - f) or 0)
			place(m.o, 640 + math.cos(m.a) * d, 360 + my, size * stretch, size / math.sqrt(stretch), math.deg(math.atan2(math.sin(m.a) * 0.72, math.cos(m.a))))
		end
	end

	self:drawHold(s, drift)
	self:drawLogo(s, part)
	self:drawStar(s, part, t, dt)
	show_.cometAt = self.light.cometAt

	-- Tap prompt
	local tap = s.tap
	self.tap.Visible = tap > 0.004
	show(self.tapShade, 0.75 * tap)
	if tap > 0.004 then
		local open_ = (1 + 0.5 * s.tapOut) * mix(0.94, 1, math.min(1, tap))
		place(self.tapShade, 640, 538, 620 * open_, 200 * open_)
		self.tap.TextSize = 36 * open_
		self.tap.Size = offset(420 * open_, 60 * open_)
		self.tap.TextTransparency = 1 - tap
		self.tap.TextStrokeTransparency = 1 - 0.55 * tap
		self.tapShine.Offset = Vector2.new(show_.calm and -1 or mix(-0.9, 0.9, ramp(s.tapT % 2.6, 0.5, 1.5)), 0)
	end
end

-- Hero spotlight and progress. Heroes arrive as a shadow first, then in colour.
function Stage:drawHold(s, drift)
	cover(self.shade, s.shade)
	local i, heroT = s.hero, s.heroT
	local leaving = i and clamp(ramp(heroT, Parts.HERO_TIME - 0.3, Parts.HERO_TIME)) or 0
	local a = i and out(ramp(heroT, 0, 0.45)) or 0
	local o = (1 - leaving) * (1 - s.heroOut)
	if i and self.heroOn ~= i then
		self.heroOn = i
		local hero = Heroes[i]
		if self.embedded and self.embedded[hero.id] then
			self.hero.ImageRectSize = Vector2.zero
			self.hero.ImageContent = Content.fromObject(self.embedded[hero.id])
		else
			self.hero.ImageRectSize = Vector2.new(784, 840)
			self.hero.Image = Art.uri(Art.Heroes[hero.id])
		end
		self.heroName.Text, self.heroTip.Text = hero.name, hero.tip
	end
	if show(self.hero, a * o) then
		local slide = 90 * (1 - a) - 60 * (leaving + s.heroOut)
		local bob = math.sin(drift * 1.5) * (self.calm and 0 or 5)
		if self.tall then
			place(self.hero, 640 + slide, self.low - 440 - self.heroH / 2 + bob, self.heroH * 784 / 840, self.heroH)
		else
			place(self.hero, 890 + Heroes[i].nudge + slide, 344 + bob, 560, 600)
		end
		local light = mix(0.05, 1, both(ramp(heroT, 0.25, 0.8)))
		self.hero.ImageColor3 = Color3.new(light, light, light)
	end
	local words = i and out(ramp(heroT, 0.35, 0.8)) * o or 0
	self.heroName.Visible, self.heroTip.Visible = words > 0.004, words > 0.004
	if words > 0.004 then
		local left = (self.tall and 240 or 92) - 30 * (1 - out(ramp(heroT, 0.35, 0.8)))
		self.heroName.Position = offset(left, self.heroName.Position.Y.Offset)
		self.heroTip.Position = offset(left, self.heroTip.Position.Y.Offset)
		self.heroName.TextTransparency, self.heroTip.TextTransparency = 1 - words, 1 - words
	end

	local on = s.prog > 0.004
	if on or self.progressOn then
		local lit = s.p * #self.progress
		for n, b in ipairs(self.progress) do
			cover(b.bar, 0.28 * s.prog)
			cover(b.lit, s.prog * clamp(lit - n + 1))
		end
		self.progressName.Visible, self.progressNumber.Visible = on, on
		self.progressName.TextTransparency, self.progressNumber.TextTransparency = 1 - s.prog, 1 - s.prog
		local words_ = s.p < 0.35 and "Loading the world" or s.p < 0.8 and "Loading heroes" or "Opening your home screen"
		if self.progressName.Text ~= words_ then
			self.progressName.Text = words_
		end
		local number = math.floor(s.p * 100) .. "%"
		if self.progressNumber.Text ~= number then
			self.progressNumber.Text = number
		end
	end
	self.progressOn = on
end

function Stage:drawLogo(s, part)
	local l = s.logo
	if show(self.logo, s.logoO) then
		place(self.logo, l.x, l.y, LOGO_W * l.s, LOGO_H * l.s)
		local wiping = s.wipe < 1
		if self.wipe.Enabled ~= wiping then
			self.wipe.Enabled = wiping
		end
		if wiping then
			local b = clamp(s.wipe, 0.002, 0.998)
			local a = clamp(s.wipe - 0.07, 0.001, b - 0.0005)
			self.wipe.Transparency = fades({ 0, s.wipe > 0.002 and 0 or 1 }, { a, s.wipe > 0.07 and 0 or 1 }, { b, 1 }, { 1, 1 })
		end
	end
	local v = part == "title" and s.logoO * s.swO or 0
	if v > 0 or self.orbitOn then
		local lit = s.sw * #self.swoosh
		for i, b in ipairs(self.swoosh) do
			local a = v * clamp(lit - i + 1)
			if cover(b.bar, a) then
				place(b.bar, b.x, b.y, b.long + 1, b.thick, b.turn)
				place(b.glow, b.x, b.y, 46, 46)
			end
			show(b.glow, 0.3 * a)
		end
	end
	self.orbitOn = v > 0
end

function Stage:drawStar(s, part, t, dt)
	local x, y, k, alpha = s.sx, s.sy, s.ss, s.sO
	if not x then -- the star is resting in the logo
		x, y = Parts.starRest(s.logo)
		k, alpha = s.logo.s, s.logoO
	end
	local hot = s.heat > 0.0005
	if hot then
		alpha = s.heatO
	end
	-- Progress rides on a small star of its own.
	if not self.bead then
		local image, at, size = Art.cell(0)
		self.bead = picture(self.root, "Bead", 49, image, { at.X, at.Y, size.X, size.Y })
	end
	if show(self.bead, s.prog) then
		local bx, by = self:progressAt(s.p)
		place(self.bead, bx, by, 184, 184, self.drift * 40 % 360)
	end
	local q = clamp(s.heat) * 14
	local i = math.min(13, math.floor(q))
	local f = q - i
	for j = 0, 14 do
		local v = j == i and (1 - f) ^ 0.7 or j == i + 1 and f ^ 0.7 or 0
		if show(self.heat[j], v * alpha) then
			place(self.heat[j], x, y, 640 * k, 640 * k, s.sr)
		end
	end

	local flare = clamp(s.flare) * s.sO * (s.logoO > 0 and alpha or 1)
	local grow = 0.25 + s.flare * 0.95
	show(self.flare, 0.5 * flare)
	place(self.flare, x, y, 600 * grow, 600 * grow)
	show(self.flareCore, flare)
	place(self.flareCore, x, y, 240 * grow, 240 * grow)
	show(self.streak, flare)
	place(self.streak, x, y, 1280 * grow, 9 * grow)

	show(self.aura, 0.34 * s.aura)
	place(self.aura, x, y, 1500, 1500)
	-- The first strike grows out of the star, so it is seen leaving it.
	local grown = s.reach < 1.6 and clamp(s.reach / 1.1, 0.05, 1) or 1
	for n = 1, 3 do
		local size = n == 1 and grown or 1
		show(self.strikes[n], s["z" .. n])
		place(self.strikes[n], 640, 300 + 60 * size, 1280 * size, 720 * size)
		show(self.storm[n], s["y" .. n])
		place(self.storm[n], x, y, 760 * s.yk, 760 * s.yk)
		if show(self.arcs[n], n == s.x + 1 and s.xo or 0) then
			local size_ = 320 * (0.6 + 0.9 * s.ss)
			place(self.arcs[n], x, y, size_, size_, math.floor(t * 17) * 67 % 360)
		end
	end
	self.light:draw(s, x, y, part, dt)
end

function Stage:destroy()
	self.link:Disconnect()
	self.gui:Destroy()
end

return Stage
