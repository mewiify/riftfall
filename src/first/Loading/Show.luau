-- Runs the parts in order, deals the random heroes, and decides when each part ends.

local Parts = require(script.Parent.Parts)

local Show = {}
Show.__index = Show

local ORDER = { "cover", "spark", "title", "hold", "ready", "fall", "home" }
local QUICK = { cover = 1.25, title = 1.8, fall = 1.2, home = 1.2 } -- speed for players who have been here before

-- heroes: how many there are. random: a Random. hasHero(i): is that hero's picture here yet?
function Show.new(heroes, random, hasHero)
	return setmetatable({
		heroes = heroes, random = random, hasHero = hasHero,
		part = "cover", t = 0, elapsed = 0, exitAt = math.huge,
		progress = 0, loaded = false, quick = false, calm = false, small = nil,
		seenLogo = false, inkLeft = false, hadTap = false, tapped = false,
		deck = {}, done = false, onPart = nil,
	}, Show)
end

-- A shuffled deck: nobody repeats until everyone has been shown. A hero whose picture is still
-- downloading waits in the deck, and the next one who is here goes first.
function Show:deal()
	if #self.deck == 0 then
		for i = 1, self.heroes do
			self.deck[i] = i
		end
		for i = self.heroes, 2, -1 do
			local j = self.random:NextInteger(1, i)
			self.deck[i], self.deck[j] = self.deck[j], self.deck[i]
		end
	end
	local skipped
	for i = #self.deck, 1, -1 do
		local hero = self.deck[i]
		if self.hasHero(hero) then
			if hero ~= self.lastHero then
				self.lastHero = hero
				return table.remove(self.deck, i)
			end
			skipped = i
		end
	end
	if skipped and #self.deck == 1 then -- the last card is the one on screen: start a new deck
		self.deck = {}
		if self.heroes > 1 then
			return self:deal()
		end
	end
	return nil
end

-- Who is on screen at time t of the hold, and for how long they have been there.
function Show:spotlight(t)
	if self.calm and self.hero then
		return self.hero, 1.5
	end
	if t >= 0.2 and t < self.exitAt and (not self.hero or t - self.heroAt >= Parts.HERO_TIME) then
		local nextHero = self:deal()
		if nextHero then
			self.hero, self.heroAt = nextHero, t
		elseif self.hero then
			self.heroAt = t - Parts.HERO_TIME * 0.5 -- nobody else is here yet, so this one stays
		end
	end
	if not self.hero then
		return nil, 0
	end
	return self.hero, t - self.heroAt
end

function Show:enter(part)
	self.hadTap = part == "fall" and self.part == "ready"
	self.part, self.t, self.exitAt, self.tapped = part, 0, math.huge, false
	if self.onPart then
		self.onPart(part)
	end
end

function Show:wants(part)
	if self.calm then
		return part == "hold" or part == "ready" or part == "home"
	elseif part == "hold" then
		return not self.loaded -- nothing waits for show
	elseif part == "spark" then
		return not self.quick
	end
	return true
end

function Show:next()
	local i = table.find(ORDER, self.part) + 1
	while ORDER[i] and not self:wants(ORDER[i]) do
		i = i + 1
	end
	if ORDER[i] then
		self:enter(ORDER[i])
	else
		self.done = true
	end
end

function Show:tap()
	if self.part == "ready" and self.t > 0.3 then
		self.tapped = true
	end
end

function Show:step(dt)
	local part = self.part
	self.t = self.t + dt * (self.quick and QUICK[part] or 1)
	self.elapsed = self.elapsed + dt
	local length = Parts.LENGTH[part]
	if self.calm and part == "home" then
		length = 0.5
	elseif part == "hold" then
		if self.loaded and self.t > 0.7 and self.exitAt == math.huge then
			self.exitAt = self.t
		end
		length = self.exitAt + (self.calm and 0.05 or 0.6)
	elseif part == "ready" then
		length = (self.tapped or self.noTap) and 0 or math.huge
	end
	if self.t >= length then
		if part == "hold" or part == "title" or part == "ready" then
			self.seenLogo = true
		end
		self.inkLeft = part == "cover"
		self:next()
	end
end

function Show:picture()
	local s = Parts.blank()
	Parts[self.part](self, self.t, s)
	return s
end

return Show
