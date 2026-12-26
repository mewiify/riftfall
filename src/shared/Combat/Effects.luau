--!strict
-- The shared effects every hero draws from (D-020, D-076, D-091).
-- Numbers are placeholders to tune during playtesting.

local Effects = {}

Effects.BURN_TICKS = 2 -- how many of the victim's turns a Burn lasts unless the source says otherwise
Effects.PYRE_ATTACK_BURN_TICKS = 3 -- Pyre's normal attacks Burn for this many turns
Effects.FLARE_BURN_TICKS = 2 -- Flare Burns for this many turns
Effects.BURN_RATIO = 0.5 -- each Burn tick deals this share of the burner's attack
Effects.POISON_RATIO = 0.15 -- each Poison tick deals this share of the poisoner's attack
Effects.POISON_TICKS = 3 -- how many of the victim's turns a Poison lasts
Effects.POISON_WEAKEN = 0.1 -- a Poisoned unit deals this much less damage (does not stack)
Effects.REGEN_RATIO = 0.06 -- each Regen tick heals this share of max health
Effects.REGEN_TICKS = 2 -- how many of the owner's turns a Regen lasts
Effects.CHILL_SLOW = 0.4 -- a Chilled unit loses this share of its speed
Effects.CHILL_TICKS = 2 -- how many of the victim's turns a Chill lasts
Effects.RALLY_BONUS = 0.35 -- a Rallied unit deals this much more damage
Effects.RALLY_TICKS = 2 -- how many of the owner's turns a Rally lasts unless the source says otherwise
Effects.MARK_BONUS = 0.25 -- Marked targets take this much extra damage from all attacks
Effects.SHIELD_REDUCTION = 0.5 -- a Shield blocks this share of each hit until it breaks

-- Star passives: heroes whose passive gives an effect can make that effect stronger (passive.powers names it,
-- passive.power is how much). Rally, Mark and Regen add it to the normal share below; Poison and Copy (Puppeteer's
-- copied Burn and Poison) deal that much more damage.
Effects.POWER_BASE = { Rally = Effects.RALLY_BONUS, Mark = Effects.MARK_BONUS, Regen = Effects.REGEN_RATIO } :: { [string]: number }

local function percent(share: number): string
	return string.format("%.0f%%", share * 100)
end

-- Plain-language text shown in the UI (pillar 3: readable at a glance). Built from the numbers above,
-- so the two can never disagree.
Effects.Info = {
	Burn = {
		name = "Burn",
		color = Color3.fromRGB(255, 140, 40),
		text = `Deals {percent(Effects.BURN_RATIO)} of the applying unit's attack as damage every turn it is active.`,
	},
	Poison = {
		name = "Poison",
		color = Color3.fromRGB(150, 215, 60),
		text = `Deals {percent(Effects.POISON_RATIO)} of the applying unit's attack as damage every turn for {Effects.POISON_TICKS} turns. A Poisoned unit deals {percent(Effects.POISON_WEAKEN)} less damage.`,
	},
	Regen = {
		name = "Regen",
		color = Color3.fromRGB(90, 230, 150),
		text = `Heals {percent(Effects.REGEN_RATIO)} of max health every turn for {Effects.REGEN_TICKS} turns.`,
	},
	Chill = {
		name = "Chill",
		color = Color3.fromRGB(140, 220, 255),
		text = `{percent(Effects.CHILL_SLOW)} less speed for {Effects.CHILL_TICKS} turns, so the unit acts later in the round.`,
	},
	Frozen = {
		name = "Frozen",
		color = Color3.fromRGB(140, 220, 255),
		text = "Skips its next turn.",
	},
	Trapped = {
		name = "Trapped",
		color = Color3.fromRGB(140, 220, 255),
		text = "Inside a snow globe: it skips its turn and enemies can't hit it until the globe breaks.",
	},
	Rally = {
		name = "Rally",
		color = Color3.fromRGB(255, 205, 80),
		text = `Deals {percent(Effects.RALLY_BONUS)} more damage for {Effects.RALLY_TICKS} turns, unless the text says otherwise.`,
	},
	Shield = {
		name = "Shield",
		color = Color3.fromRGB(90, 170, 255),
		text = `Blocks {percent(Effects.SHIELD_REDUCTION)} of incoming damage until it breaks. A 20% Shield can soak up damage equal to 20% of its owner's max health.`,
	},
	Taunt = {
		name = "Taunt",
		color = Color3.fromRGB(255, 110, 110),
		text = "Enemies must aim their single-target attacks at this unit.",
	},
	Mark = {
		name = "Mark",
		color = Color3.fromRGB(200, 90, 255),
		text = `Takes {percent(Effects.MARK_BONUS)} more damage from all attacks until hit by an ability.`,
	},
}

Effects.Hooks = {
	battleStart = "The battle starts, before anyone acts. Target: me.",
	turnStart = "I start a turn I can act in (every = 3: only every 3rd one). Target: me.",
	hit = "I hit an enemy with an attack or ability. Target: that enemy.",
	hurt = "An enemy hits me with an attack or ability. Target: that enemy.",
	kill = "I defeat an enemy, my Burn and Poison included. Target: none, it has fallen.",
	lowHealth = "I drop below a share of my max health (below = 0.5). Target: me, or with who = \"team\" that ally.",
	effectApplied = "I put an effect on someone (effect = \"Chill\": only that one). Target: that unit.",
	combo = "I set off a bonus-damage combo, like hitting a Marked enemy. Target: that enemy.",
	shieldBreak = "A Shield I gave breaks. Target: the enemy whose hit broke it, or nobody.",
}

-- Turns round down, so a step of 0.5 is one more turn at 3 stars and again at 5.
function Effects.atStars(data: any, stars: number): any
	local out = table.clone(data)
	for key, value in data do
		if type(value) == "table" and key ~= "perStar" then
			out[key] = Effects.atStars(value, stars)
		end
	end
	for name, step in data.perStar or {} do
		local grown = data[name] + step * (stars - 1)
		out[name] = if name == "turns" then math.floor(grown) else grown
	end
	return out
end

-- Fills the numbers into a hero text: {v} value, {t} team, {w} bonus, {p} power ({base} at 1 star), {cap}, {a} the ambush, {1} the first
-- trigger's own value. All but {cap} show as percentages.
function Effects.fillText(text: string, entry: any): string
	local function percentOf(token: string, share: number?)
		if share then
			text = string.gsub(text, "{" .. token .. "}", tostring(math.floor(share * 100 + 0.5)))
		end
	end
	percentOf("v", entry.value)
	percentOf("t", entry.team)
	percentOf("w", entry.bonus)
	percentOf("p", if entry.power then entry.power + (Effects.POWER_BASE[entry.powers] or 0) else nil)
	percentOf("base", Effects.POWER_BASE[entry.powers])
	percentOf("a", entry.ambush and entry.ambush.value)
	if entry.cap then
		text = string.gsub(text, "{cap}", tostring(entry.cap))
	end
	for i, t in entry.triggers or {} do
		percentOf(tostring(i), t.value)
	end
	return text
end

-- A hero's passive in words, with the numbers it has at that many stars.
function Effects.passiveText(passive: any, stars: number?): string
	if not passive.template or not stars or not (stars > 1) then
		return passive.text
	end
	local grown = Effects.atStars(passive, stars)
	local text = passive.template .. (if passive.starText then " " .. passive.starText else "")
	return Effects.fillText(text, grown) .. (passive.evolvedText or "")
end

-- Only the numbers that grow with stars, as they are at that many stars and in the order the text says them,
-- like { "31%", "7%" }.
function Effects.starNumbers(passive: any, stars: number): { string }
	local out: { string } = {}
	if not passive.template then
		return out
	end
	local one, two, now = Effects.atStars(passive, 1), Effects.atStars(passive, 2), Effects.atStars(passive, stars)
	for token in string.gmatch(passive.template .. (passive.starText or ""), "{%w+}%%?") do
		if Effects.fillText(token, one) ~= Effects.fillText(token, two) then
			table.insert(out, Effects.fillText(token, now))
		end
	end
	return out
end

return Effects
