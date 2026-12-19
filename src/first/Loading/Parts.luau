-- The loading screen, in seven parts that fit together. Each part is a function of its own time t and
-- fills in one picture description s; Stage.luau draws it. Every part starts and ends on a shared pose,
-- so a part can be skipped without a jump. The space is 1280 x 720 units with (640, 360) in the middle.
--
--   cover   the star leaves the game icon and an eclipse opens over Roblox's join screen
--   spark   the star charges, and lightning breaks out of it
--   title   the star draws the logo's orbit and the letters follow
--   hold    a random hero while the game loads (the only part that stretches)
--   ready   a comet circles "Tap to begin"
--   fall    the star dives through night, storm and dawn down to the meadow
--   home    the hub slides in and the star lands in the Riftfall logo

local Parts = {}

local sin, cos, floor, pi = math.sin, math.cos, math.floor, math.pi

local function clamp(v, a, b)
	return math.max(a or 0, math.min(b or 1, v))
end
local function ramp(t, a, b)
	if a == math.huge then
		return 0
	end
	return clamp((t - a) / (b - a))
end
local function out(x)
	return 1 - (1 - x) ^ 3
end
local function into(x)
	return x * x * x
end
local function both(x)
	return x < 0.5 and 4 * x * x * x or 1 - (2 - 2 * x) ^ 3 / 2
end
local function soft(x)
	return x * x * (3 - 2 * x)
end
local function mix(a, b, k)
	return a + (b - a) * k
end
local function pulse(t, a, up, down)
	if t < a then
		return 0
	elseif t < a + up then
		return (t - a) / up
	end
	return (1 - ramp(t, a + up, a + up + down)) ^ 2
end
local function seed(i)
	local v = sin(i * 127.1 + 11.7) * 43758.5453
	return v - floor(v)
end
Parts.ease = { clamp = clamp, ramp = ramp, out = out, into = into, both = both, soft = soft, mix = mix, pulse = pulse, seed = seed }

Parts.FALL = 3.4
Parts.HERO_TIME = 3.4
Parts.LENGTH = { cover = 1.85, spark = 2.3, title = 2.1, fall = Parts.FALL, home = 1.7 } -- hold and ready end on their own
Parts.STAR_IN_LOGO = { x = 548, y = -174 }
Parts.BIG = { x = 640, y = 300, s = 0.3775 }
Parts.SMALL = { x = 292, y = 168, s = 0.192 }

-- Clouds in the fall: how fast each one passes (near = fast) and when it crosses the middle of the screen.
Parts.CLOUDS = {
	{ sheet = "CloudsNight", cell = 2, x = 230, w = 820, speed = 0.42, at = 1.02 },
	{ sheet = "CloudsNight", cell = 1, x = 1060, w = 900, speed = 0.5, at = 1.12 },
	{ sheet = "CloudDecks", cell = 1, x = 640, w = 1760, speed = 0.85, at = 1.16 },
	{ sheet = "CloudsNight", cell = 1, x = 110, w = 1180, speed = 1.15, at = 1.26 },
	{ sheet = "CloudsStorm", cell = 2, x = 1010, w = 760, speed = 0.45, at = 1.62 },
	{ sheet = "CloudsStorm", cell = 1, x = 250, w = 900, speed = 0.6, at = 1.58 },
	{ sheet = "CloudsStorm", cell = 2, x = 1180, w = 1150, speed = 0.95, at = 1.72 },
	{ sheet = "CloudsStorm", cell = 1, x = 90, w = 1250, speed = 1.2, at = 1.95 },
	{ sheet = "CloudDecks", cell = 2, x = 640, w = 1760, speed = 0.9, at = 2.22 },
	{ sheet = "CloudsDawn", cell = 2, x = 1080, w = 820, speed = 0.5, at = 2.42 },
	{ sheet = "CloudsDawn", cell = 1, x = 210, w = 900, speed = 0.62, at = 2.4 },
	{ sheet = "CloudsDawn", cell = 2, x = 60, w = 1250, speed = 1.05, at = 2.56 },
	{ sheet = "CloudsDawn", cell = 1, x = 1250, w = 1250, speed = 1.1, at = 2.66 },
	{ sheet = "CloudDecks", cell = 3, x = 640, w = 1800, speed = 0.95, at = 2.74 },
}

-- A line through Bezier curves, measured so a point can be asked for by how far along it is (0 to 1).
function Parts.line(points)
	local list, total = { { x = points[1][1], y = points[1][2], d = 0 } }, 0
	for c = 1, #points - 3, 3 do
		local a, b, e, f = points[c], points[c + 1], points[c + 2], points[c + 3]
		for i = 1, 40 do
			local u = i / 40
			local v = 1 - u
			local x = v ^ 3 * a[1] + 3 * v * v * u * b[1] + 3 * v * u * u * e[1] + u ^ 3 * f[1]
			local y = v ^ 3 * a[2] + 3 * v * v * u * b[2] + 3 * v * u * u * e[2] + u ^ 3 * f[2]
			local last = list[#list]
			total = total + math.sqrt((x - last.x) ^ 2 + (y - last.y) ^ 2)
			table.insert(list, { x = x, y = y, d = total })
		end
	end
	return function(k)
		local want = clamp(k) * total
		local lo, hi = 1, #list
		while hi - lo > 1 do
			local m = floor((lo + hi) / 2)
			if list[m].d <= want then
				lo = m
			else
				hi = m
			end
		end
		local a, b = list[lo], list[hi]
		local f = (want - a.d) / math.max(0.001, b.d - a.d)
		return mix(a.x, b.x, f), mix(a.y, b.y, f)
	end
end
-- The orbit in the logo, in the logo picture's own 2172 x 724 pixels.
Parts.orbitLine = Parts.line({ { 285, 385 }, { 380, 520 }, { 480, 600 }, { 700, 585 }, { 1000, 570 }, { 1350, 460 }, { 1500, 370 }, { 1610, 300 }, { 1650, 236 }, { 1570, 245 }, { 1540, 248 }, { 1520, 258 }, { 1515, 265 } })

-- The tap comet's path around the words.
function Parts.comet(u)
	local a = u * 2 * pi
	local c, q = cos(a) * 222, sin(a) * 52
	return 640 + c * 0.9945 + q * 0.1045, 538 - c * 0.1045 + q * 0.9945, 0.5 + 0.5 * sin(a)
end

-- Camera speed in the fall: ramps up, holds, and eases out as the meadow arrives. depth is its sum.
function Parts.speed(t)
	return 1180 * both(ramp(t, 0.5, 1.2)) * (1 - 0.94 * both(ramp(t, 2.75, 3.4)))
end
local depths = { 0 }
for i = 1, 360 do
	depths[i + 1] = depths[i] + Parts.speed(i / 100) / 100
end
function Parts.depth(t)
	local f = clamp(t / 3.6) * 360
	local i = math.min(359, floor(f))
	return mix(depths[i + 1], depths[i + 2], f - i)
end

function Parts.starRest(logo)
	return logo.x + Parts.STAR_IN_LOGO.x * logo.s, logo.y + Parts.STAR_IN_LOGO.y * logo.s
end

-- The picture before any part has changed it.
function Parts.blank()
	return {
		join = 0, joinFade = 0, ink = -1, inkO = 1, corona = 0,
		sky = 1.04, flash = 0, horizon = 0, shock = -1, far1 = 0, far2 = 0, shake = 0,
		logo = Parts.BIG, logoO = 1, wipe = 1, sw = 0, swO = 0,
		sx = nil, sy = 0, ss = 1, sr = 0, sO = 1, flare = 0.1, heat = 0, heatO = 1,
		hero = nil, heroT = 0, heroOut = 0, shade = 0, prog = 0, p = 0,
		tap = 0, tapT = 0, tapOut = 0, comet = 0, leap = nil,
		rush = 0.035, moteO = 1, dive = nil, home = -1, veil = 0,
		z1 = 0, z2 = 0, z3 = 0, reach = 2, y1 = 0, y2 = 0, y3 = 0, yk = 1, x = 0, xo = 0, aura = 0,
		spray = 0, tail = 0, flow = 0, burst = 0, fxO = 0,
	}
end

-- m is the running show (Show.luau): seenLogo, inkLeft, hadTap, exitAt, elapsed, small, target and so on.

-- Used when the title was skipped: the star glides to its place and the cover lifts.
local function arrive(m, t, s)
	local x, y = Parts.starRest(s.logo)
	local k = m.calm and 1 or both(ramp(t, 0, 0.5))
	s.sx, s.sy, s.ss = mix(640, x, k), mix(300, y, k), mix(m.inkLeft and 0.34 or 0.42, s.logo.s, k)
	s.ink, s.inkO = 1, m.inkLeft and 1 - ramp(t, 0, 0.6) or 0
end

-- 1. Hand-off: the star leaves the icon, swings round it like the logo's orbit, and an eclipse opens where it lands.
function Parts.cover(m, t, s)
	s.join, s.logoO, s.sky, s.rush, s.moteO = 1, 0, 1.12, 0, 0
	local k = both(ramp(t, 0.22, 1.05))
	local a = -0.5 - k * pi * 2.1
	local q = math.max(0, sin(pi * k)) ^ 0.75
	local ox, oy = cos(a) * 190 * q, sin(a) * 66 * q
	s.sx = mix(651.6, 640, k) + ox * 0.95 + oy * 0.3
	s.sy = mix(298.8, 300, k) - ox * 0.3 + oy * 0.95
	s.heatO = out(ramp(t, 0, 0.14))
	s.heat = mix(0.55, 0.8, ramp(t, 0.1, 0.7)) + 0.2 * pulse(t, 1, 0.07, 0.5) + 0.03 * sin(t * 13)
	s.ss = mix(0.22, 0.42, both(ramp(t, 0.05, 0.6))) + 0.16 * pulse(t, 1, 0.07, 0.5)
	s.sr, s.flare = 180 * k, 0
	s.joinFade = both(ramp(t, 0.72, 1.08))
	s.ink = mix(0.028, 1, ramp(t, 0.98, 1.78) ^ 2.4) * out(ramp(t, 0.93, 1.08))
	s.corona = out(ramp(t, 0.93, 1.08)) * (1 - ramp(t, 1.58, 1.82))
	s.fxO = 1
	s.tail = (t > 0.2 and t < 1.1) and 1 or 0
	s.spray = (t > 0.2 and t < 1.1) and 120 or t > 1.2 and 22 or 0
	s.burst = t >= 1.02 and 1 or 0
end

-- 2. Spark: the star pulls in light until it cannot hold it, and the lightning breaks out of the star itself.
function Parts.spark(m, t, s)
	local HIT = 0.85
	local before = t < HIT
	local charge = ramp(t, 0, HIT)
	local c2 = charge * charge
	local after = ramp(t, HIT, 2.3)
	s.logoO, s.ink, s.sky = 0, 1, mix(1.12, 1.04, out(after))
	local tremble = before and 3.2 * c2 or 0
	s.sx = 640 + tremble * sin(t * 83)
	s.sy = 300 - (before and 16 * both(charge) or 0) + tremble * cos(t * 97) - (before and 0 or 7 * sin(pi * after))
	-- One star throughout: it heats to white, strikes, then cools back through gold to the logo's own bronze outline.
	s.heat = before and mix(0.8, 1, c2) + 0.04 * c2 * sin(t * 61) or 1 - soft(ramp(t, HIT + 0.28, 2.29))
	s.ss = 0.42 + (before and 0.1 * c2 or 0.1 * (1 - ramp(t, HIT, HIT + 0.5)) + 0.16 * pulse(t, HIT, 0.04, 0.55))
	s.sr = mix(180, 90, both(ramp(t, HIT, 2.25)))
	s.flare = 0.25 * (1 - s.heat)
	s.rush = before and -0.15 - 0.8 * c2 or 0.035 + 0.6 * (1 - ramp(t, HIT, 1.5)) ^ 2
	s.moteO = before and ramp(t, 0, 0.3) or 1
	s.inkO = before and 1 - 0.12 * c2 or 0.88 * (1 - ramp(t, HIT, HIT + 0.07)) + 0.4 * ramp(t, HIT + 0.07, HIT + 0.3) * (1 - both(ramp(t, HIT + 0.3, 2.05)))
	-- Small arcs crawl over the star while it charges and again as it cools.
	local crawl = before and c2 or 0.7 * (1 - ramp(t, HIT + 0.5, HIT + 0.95)) * ramp(t, HIT + 0.3, HIT + 0.42)
	s.x = floor(t * 17) % 3
	s.xo = crawl * (seed(floor(t * 17)) > 0.22 and 1 or 0.15)
	-- Reach grows outward from the star, so the strike is seen leaving it.
	s.reach = before and 0 or 1.7 * ramp(t, HIT, HIT + 0.1) ^ 1.3
	s.z1 = before and 0 or 1 - ramp(t, HIT + 0.13, HIT + 0.24)
	s.z2 = 0.95 * ramp(t, HIT + 0.16, HIT + 0.24) * (1 - ramp(t, HIT + 0.36, HIT + 0.56))
	s.z3 = 0.85 * ramp(t, HIT + 0.4, HIT + 0.5) * (1 - both(ramp(t, HIT + 0.55, HIT + 1.1)))
	s.flash = pulse(t, HIT + 0.04, 0.05, 0.7)
	s.horizon = pulse(t, HIT + 0.07, 0.05, 1.3)
	s.shock = ramp(t, HIT + 0.07, HIT + 1)
	s.shake = before and 0 or 6 * (1 - ramp(t, HIT, HIT + 0.5)) ^ 2
	s.fxO, s.burst = 1, before and 0 or 2
	s.spray = (t > HIT and t < HIT + 1.1) and 55 or 0
end

-- 3. Title: the star draws the orbit, and the letters follow it.
function Parts.title(m, t, s)
	if m.inkLeft then
		s.ink, s.inkO, s.sky = 1, 1 - out(ramp(t, 0, 0.7)), mix(1.12, 1.04, out(ramp(t, 0, 1.3)))
	end
	local k = both(ramp(t, 0.4, 1.45))
	s.fxO = 1 - ramp(t, 0, 0.3)
	local big = Parts.BIG
	local function at(q)
		local x, y = Parts.orbitLine(q)
		return big.x + (x - 1086) * big.s, big.y + (y - 362) * big.s, x
	end
	local ax, ay = at(0)
	local px, py, raw = at(k)
	local rx, ry = Parts.starRest(big)
	if t < 0.4 then
		local u = both(t / 0.4)
		s.sx, s.sy = mix(640, ax, u), mix(300, ay, u) - 70 * sin(u * pi)
	elseif t < 1.45 then
		s.sx, s.sy = px, py
	else
		local u = out(ramp(t, 1.45, 1.75))
		s.sx, s.sy = mix(px, rx, u), mix(py, ry, u) - 26 * sin(u * pi)
	end
	s.ss = mix(0.42, 0.3775, ramp(t, 0, 0.4)) + 0.22 * sin(pi * ramp(t, 1.6, 1.95))
	s.sr = 90 + 270 * both(ramp(t, 0.1, 1.75))
	s.sw, s.swO = k, ramp(t, 0.4, 0.5) * (1 - ramp(t, 1.5, 1.95))
	s.wipe = t < 1.45 and clamp((raw - 120) / 2172 * ramp(t, 0.4, 0.6)) or mix(0.69, 1.08, out(ramp(t, 1.45, 1.85)))
	s.flare = 0.25 + 0.5 * sin(pi * ramp(t, 1.62, 2.1)) - 0.15 * ramp(t, 1.7, 2.1)
end

-- 4. Hold: the only part that stretches. It leaves as soon as loading ends.
function Parts.hold(m, t, s)
	local big, small = Parts.BIG, m.small or Parts.SMALL
	local leave = both(ramp(t, m.exitAt, m.exitAt + 0.6))
	local go = m.calm and (t < m.exitAt and 1 or 0) or both(ramp(t, 0, 0.6)) * (1 - leave)
	s.logo = { x = mix(big.x, small.x, go), y = mix(big.y, small.y, go), s = mix(big.s, small.s, go) }
	if not m.seenLogo then
		if t < m.exitAt then
			s.logo = small
		end
		s.logoO = out(ramp(t, 0, 0.5))
		arrive(m, t, s)
	end
	s.hero, s.heroT = m:spotlight(t)
	s.heroOut = ramp(t, m.exitAt, m.exitAt + 0.35)
	s.shade = go
	s.prog = ramp(t, 0.2, 0.6) * (1 - ramp(t, m.exitAt + 0.15, m.exitAt + 0.45))
	s.p = m.progress
end

-- 5. Ready: shown only when the hub can be shown.
function Parts.ready(m, t, s)
	if not m.seenLogo then
		s.logoO = out(ramp(t, 0, 0.5))
		arrive(m, t, s)
	end
	s.tap, s.tapT = out(ramp(t, 0.05, 0.5)), t
	if m.calm then
		return
	end
	s.comet, s.fxO = out(ramp(t, 0.1, 0.7)), 1
	local w = t % 5.2
	s.far1, s.far2 = 0.75 * pulse(w, 0.9, 0.06, 0.5), 0.7 * pulse(w, 3.3, 0.06, 0.55)
	s.flare = 0.1 + 0.14 * sin(math.min(t, 100) * 1.3) ^ 2
	s.rush = 0.05
end

-- 6. The fall: the comet wakes the star, the star leaps out of the logo, and the camera chases it down through the sky.
local STRIKES = { 0.62, 1.42, 1.98 }
function Parts.fall(m, t, s)
	local rx, ry = 640, 300
	if m.seenLogo then
		rx, ry = Parts.starRest(Parts.BIG)
	end
	s.logo = { x = 640, y = Parts.BIG.y - 260 * into(ramp(t, 0.42, 1.05)), s = Parts.BIG.s }
	s.logoO = m.seenLogo and 1 - ramp(t, 0.46, 0.76) or 0
	s.tap = (m.seenLogo and m.hadTap) and 1 - ramp(t, 0, 0.22) or 0
	s.tapT, s.tapOut = 2 + t, out(ramp(t, 0, 0.22))
	if m.inkLeft then
		s.ink, s.inkO = 1, 1 - ramp(t, 0, 0.25)
	end
	local o = m.hadTap and m.cometAt or nil
	if o and t < 0.27 then
		local u = t / 0.27
		s.leap = { x = mix(o.x, rx, both(u)) + 60 * sin(pi * u), y = mix(o.y, ry, both(u)) }
	end
	s.comet = o and 1 - ramp(t, 0, 0.16) or 0
	s.cometU = m.cometU
	-- Star path: a small leap, a steep dive, then a long weave that settles on the spot where part 7 picks it up.
	local function across(q)
		local e = 1 - both(ramp(q, 2.45, 3.32))
		return mix(mix(rx, 770, out(ramp(q, 0.26, 0.6))), 640 - 165 * sin((q - 1.12) * 2.55) * e, both(ramp(q, 0.55, 1.2)))
	end
	local env = 1 - both(ramp(t, 2.45, 3.32))
	s.sx = across(t)
	s.sy = mix(mix(ry, 150, out(ramp(t, 0.26, 0.6))), mix(360, 330 + 46 * sin(t * 2.9 + 0.6), env), both(ramp(t, 0.55, 1.2)))
	-- The logo star itself catches fire where the comet hits, and cools back to the logo star as it lands.
	local cool = soft(ramp(t, 2.3, 3.39))
	s.ss = mix(mix(0.3775, 0.47, both(ramp(t, 0.24, 0.6))), 0.3, both(ramp(t, 2.5, 3.38)))
	-- It leans into the dive, so the tail streams from its own trailing point.
	local vx = (across(t + 0.02) - across(t - 0.02)) / 0.04
	s.sr = math.deg(math.atan2(-vx, 0.62 * Parts.speed(t) + 420)) * both(ramp(t, 0.5, 0.9)) * (1 - both(ramp(t, 2.6, 3.3)))
	-- Every strike leaves the star and moves with it.
	local hit, spread, count = 0, 0, 0
	for i, at in ipairs(STRIKES) do
		local v = 0.95 * pulse(t, at, 0.04, 0.34)
		s["y" .. i] = v
		hit = math.max(hit, v)
		if t >= at then
			count = count + 1
			if t < at + 0.4 then
				spread = math.max(spread, (t - at) / 0.4)
			end
		end
	end
	s.yk = 0.75 + 0.5 * out(spread)
	s.heat = clamp((0.78 * both(ramp(t, 0.22, 0.6)) + 0.22 * math.max(hit, pulse(t, 0.26, 0.1, 0.4)) + 0.025 * sin(t * 19) * ramp(t, 0.5, 0.8)) * (1 - cool))
	s.ss = s.ss * (1 + 0.14 * hit)
	s.x = floor(t * 15) % 3
	s.xo = ramp(t, 0.3, 0.5) * (1 - ramp(t, 2.1, 2.4)) * (seed(floor(t * 15) + 5) > 0.42 and 0.85 or 0)
	s.aura = ramp(t, 0.5, 0.9) * (1 - ramp(t, 2.6, 3.1)) * (0.62 + 0.38 * hit)
	s.flash = 0.6 * s.y1
	s.flare = t < 1 and 0.12 * (1 - s.heat) or 0.16 * cool * cool
	s.shake = 4 * hit
	s.rush = 0.05 + 0.15 * ramp(t, 0.6, 1.2)
	s.moteO = 1 - 0.75 * sin(pi * ramp(t, 0.7, 3.4))
	s.dive = t
	s.fxO = (1 - ramp(t, 3.05, 3.36)) * (t < 2 and 1 or math.min(1, s.heat / 0.5))
	s.tail = (t > 0.26 and t < 3.1) and 1 or 0
	s.spray = t < 0.26 and 90 or t < 2.95 and 190 or 0
	s.flow = Parts.speed(t)
	s.burst = (t > 0.26 and t < 3) and 3 + count or 0
end

-- 7. Home: the hub slides in over the meadow, and the star flies up to finish the Riftfall logo.
function Parts.home(m, t, s)
	local b = m.target or { x = 684.8, y = 21, s = 0.114 }
	s.logoO, s.home = 0, t
	if m.calm then
		s.logoO = 1 - ramp(t, 0, 0.4)
		s.sO = s.logoO
		s.veil = ramp(t, 0, 0.5)
		return
	end
	s.dive = Parts.FALL + t
	s.veil = both(ramp(t, 0.02, 0.3)) -- the hub keeps the same meadow behind it
	s.rush = 0.035 + 0.17 * (1 - out(ramp(t, 0, 0.5)))
	local k = both(ramp(t, 0.42, 1.12))
	local q = 1 - k
	-- Dips, swings right, then climbs into the logo.
	s.sx = q ^ 3 * 640 + 3 * q * q * k * 560 + 3 * q * k * k * 900 + k ^ 3 * b.x
	s.sy = q ^ 3 * 360 + 3 * q * q * k * 470 + 3 * q * k * k * 190 + k ^ 3 * b.y
	s.ss = mix(0.3, b.s, k) + 0.12 * sin(pi * ramp(t, 1.06, 1.36))
	s.sr = 360 * k
	s.flare = 0.16 + 0.34 * sin(pi * ramp(t, 1.06, 1.5)) - 0.16 * ramp(t, 1.1, 1.5)
	if not m.target then
		s.sO = 1 - ramp(t, 1.35, 1.7)
	end
end

return Parts
