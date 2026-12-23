local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local Effects = require(Shared.Combat.Effects)
local EnemyData = require(Shared.Combat.EnemyData)
local Evolutions = require(Shared.Combat.Evolutions)
local HeroData = require(Shared.Combat.HeroData)

local function with(passives: { [string]: any }, fn: () -> ())
	local real = {}
	for id, passive in passives do
		real[id] = HeroData[id].passive
		passive.id, passive.text = passive.id or "Test", ""
		HeroData[id].passive = passive
	end
	local ok, err = pcall(fn)
	for id, passive in real do
		HeroData[id].passive = passive
	end
	assert(ok, err)
end

local function fight(opts: any?, team: any?): any
	local o = opts or {}
	o.tieFirst = "P"
	return BattleEngine.new(team or { Front = { "Guard" }, Back = { "Herbalist" } }, { Front = { "Brute" }, Back = { "Slinger" } }, o)
end
local function unit(b: any, id: string): any
	for _, u in b.units do
		if u.def.id == id then
			return u
		end
	end
	error("no " .. id)
end
local function act(b: any, u: any, choice: number?): ({ any }, { any })
	b.queue = { u.id }
	local start, can = b:startTurn()
	return start, if can then b:resolveAction(choice or 0) else {}
end
local function count(events: { any }, kind: string, target: any?): number
	local n = 0
	for _, e in events do
		if e.type == kind and (not target or e.target == target.id) then
			n += 1
		end
	end
	return n
end

with({ Herbalist = { value = 0.1, triggers = { { on = "battleStart", give = "Shield", to = "team" } } } }, function()
	local b = fight()
	local guard, herb = unit(b, "Guard"), unit(b, "Herbalist")
	local start = act(b, guard)
	assert(guard.shield == math.floor(guard.maxHp * 0.1) and herb.shield == math.floor(herb.maxHp * 0.1), "battleStart gives the team a Shield")
	assert(count(start, "shieldGain") == 2)
	guard.shield = 0
	act(b, herb)
	assert(guard.shield == 0, "battleStart fires once")
end)

with({ Herbalist = { triggers = { { on = "turnStart", every = 3, give = "Rally", to = "front", turns = 3 } } } }, function()
	local b = fight()
	local guard, herb = unit(b, "Guard"), unit(b, "Herbalist")
	act(b, guard)
	act(b, herb)
	act(b, herb)
	assert(guard.rally == 0, "not before the 3rd turn")
	act(b, herb)
	assert(guard.rally == 3 and herb.rally == 0, "the front row gets Rally for 3 turns on the 3rd turn")
	local b2 = fight()
	herb = unit(b2, "Herbalist")
	herb.turnsTaken, herb.frozen = 2, true
	act(b2, herb)
	assert(unit(b2, "Guard").rally == 0, "a skipped turn is not a turn start")
end)

with({ Herbalist = { triggers = { { on = "hit", give = "Chill", to = "target" } } } }, function()
	local b = fight()
	local brute = unit(b, "Brute")
	act(b, unit(b, "Guard"))
	assert(brute.chill == 0, "an ally's hit is not mine")
	act(b, unit(b, "Herbalist"))
	assert(brute.chill == Effects.CHILL_TICKS, "my hit Chills its target")
end)

with({ Guard = { triggers = { { on = "hurt", give = "Mark", to = "target" } } } }, function()
	local b = fight()
	local guard, brute = unit(b, "Guard"), unit(b, "Brute")
	guard.burns = { { dmg = 5, ticks = 2, source = brute.id } }
	act(b, guard)
	assert(not brute.marked, "a Burn tick is not a hit")
	act(b, brute)
	assert(brute.marked and brute.markSource == guard.id, "the attacker is Marked")
end)
with({ Herbalist = { triggers = { { on = "hurt", who = "team", give = "Heal", to = "target", value = 0.5 } } } }, function()
	local b = fight()
	local brute = unit(b, "Brute")
	brute.hp = 1
	act(b, brute)
	assert(brute.hp > 1, "who = team: an enemy hitting an ally counts too")
end)

for _, who in { "me", "team" } do
	with({ Herbalist = { triggers = { { on = "kill", who = who, give = "Regen", to = "self", turns = 4 } } } }, function()
		local b = fight()
		local herb, brute, slinger = unit(b, "Herbalist"), unit(b, "Brute"), unit(b, "Slinger")
		brute.hp = 1
		act(b, unit(b, "Guard"))
		assert(not brute.alive and (herb.regen ~= nil) == (who == "team"), "Guard's kill, who = " .. who)
		herb.regen, slinger.hp = nil, 1
		slinger.burns = { { dmg = 5, ticks = 2, source = herb.id } }
		act(b, slinger)
		assert(not slinger.alive and herb.regen and herb.regen.ticks == 4, "my Burn's kill is mine")
	end)
end

with({ Herbalist = { triggers = { { on = "lowHealth", who = "team", below = 0.5, give = "Shield", to = "target", value = 0.2 } } } }, function()
	local b = fight()
	local guard, brute = unit(b, "Guard"), unit(b, "Brute")
	act(b, brute)
	assert(guard.shield == 0, "healthy: nothing")
	guard.hp = math.floor(guard.maxHp * 0.5)
	act(b, brute)
	assert(guard.alive and guard.shield == math.floor(guard.maxHp * 0.2), "below half: Shield")
	guard.shield = 0
	act(b, brute)
	assert(guard.shield == 0, "still low: not again")
	guard.hp = guard.maxHp
	act(b, unit(b, "Herbalist"))
	guard.hp = math.floor(guard.maxHp * 0.4)
	act(b, unit(b, "Herbalist"))
	assert(guard.shield > 0, "low again after recovering")
end)

with({ Herbalist = { id = "RegenOnAttack", triggers = {
	{ on = "effectApplied", effect = "Regen", give = "Rally", to = "target" },
	{ on = "effectApplied", effect = "Burn", give = "Mark", to = "foes" },
} } }, function()
	local b = fight()
	local guard = unit(b, "Guard")
	guard.hp -= 100
	act(b, unit(b, "Herbalist"))
	assert(guard.regen and guard.rally == Effects.RALLY_TICKS, "the ally I gave Regen also gets Rally")
	assert(not unit(b, "Brute").marked, "other effects do not count")
end)

with({ Herbalist = { triggers = { { on = "combo", give = "Burn", to = "foes", turns = 5 } } } }, function()
	local b = fight()
	local herb, brute, slinger = unit(b, "Herbalist"), unit(b, "Brute"), unit(b, "Slinger")
	act(b, herb)
	assert(#brute.burns == 0)
	brute.marked = true
	act(b, herb)
	assert(#brute.burns == 1 and #slinger.burns == 1 and slinger.burns[1].ticks == 5, "hitting a Marked enemy is a combo")
end)

with({ Herbalist = { value = 0.5, triggers = { { on = "shieldBreak", give = "Damage", to = "target" } } } }, function()
	for _, mine in { true, false } do
		local b = fight()
		local guard, herb, brute = unit(b, "Guard"), unit(b, "Herbalist"), unit(b, "Brute")
		guard.shield, guard.shieldSource = 1, if mine then herb.id else guard.id
		local before = brute.hp
		act(b, brute)
		assert(guard.shield == 0)
		assert(before - brute.hp == (if mine then math.floor(herb.atk * 0.5) else 0), "only my own Shields count")
	end
end)

for limit, expected in { battle = 1, round = 2 } do
	with({ Herbalist = { triggers = { { on = "hit", limit = limit, give = "Rally", to = "self" } } } }, function()
		local b = fight()
		local herb = unit(b, "Herbalist")
		local n = 0
		for _, round in { 1, 1, 2, 2 } do
			b.round = round
			local _, events = act(b, herb)
			n += count(events, "rallyGain", herb)
		end
		assert(n == expected, limit .. " limit fired " .. n .. " times")
	end)
end

with({
	Herbalist = { triggers = { { on = "effectApplied", give = "Burn", to = "foes" }, { on = "hit", give = "Burn", to = "target" } } },
	Guard = { triggers = { { on = "effectApplied", who = "team", give = "Rally", to = "team" } } },
}, function()
	local b = fight()
	local _, events = act(b, unit(b, "Herbalist"))
	assert(count(events, "burnApplied") == 1 and count(events, "rallyGain") == 0)
end)

for _, state in { "well", "fallen", "trapped" } do
	with({ Herbalist = { triggers = { { on = "hit", who = "team", give = "Heal", to = "weakest", value = 0.1 } } } }, function()
		local b = fight()
		local guard, herb = unit(b, "Guard"), unit(b, "Herbalist")
		guard.hp = 500
		herb.alive, herb.trapped = state ~= "fallen", if state == "trapped" then 2 else 0
		act(b, guard)
		assert(guard.hp == 500 + (if state == "well" then math.floor(guard.maxHp * 0.1) else 0), state)
	end)
end

-- Stars -------------------------------------------------------------------------

local sample = {
	id = "Test", text = "Same {v}", value = 0.1, turns = 3, team = 0,
	perStar = { value = 0.02, turns = 0.5, team = 0.08 },
	ambush = { kind = "late", value = 0.3 },
	triggers = { { on = "kill", give = "Heal", to = "self", value = 0.2, perStar = { value = 0.1 } } },
}
for stars, want in { { 0.1, 3, 0, 0.2 }, { 0.12, 3, 0.08, 0.3 }, { 0.14, 4, 0.16, 0.4 }, { 0.16, 4, 0.24, 0.5 }, { 0.18, 5, 0.32, 0.6 } } do
	local p = Effects.atStars(sample, stars)
	for i, got in { p.value, p.turns, p.team, p.triggers[1].value } do
		assert(math.abs(got - want[i]) < 1e-9, string.format("%d stars, number %d: %s", stars, i, tostring(got)))
	end
	assert(p.text == sample.text and p.ambush.value == 0.3, "text and numbers without a step stay")
end
assert(sample.value == 0.1 and sample.turns == 3 and sample.triggers[1].value == 0.2, "the hero's own data is never changed")

with({ Herbalist = { value = 0.1, perStar = { value = 0.05 }, triggers = { { on = "battleStart", give = "Shield", to = "self" } } } }, function()
	for _, case in { { nil, 0.1 }, { 1, 0.1 }, { 3, 0.2 }, { 5, 0.3 }, { 0, 0.1 }, { -4, 0.1 }, { 0 / 0, 0.1 } } :: { any } do
		local b = fight({ heroStars = { Herbalist = case[1] } })
		local herb = unit(b, "Herbalist")
		act(b, herb)
		assert(math.abs(herb.shield - herb.maxHp * case[2]) <= 1, tostring(case[1]) .. " stars")
	end
	assert(HeroData.Herbalist.passive.value == 0.1)
	local b = BattleEngine.new({ Front = {}, Back = { "Herbalist" } }, { Front = { "Herbalist" }, Back = {} }, {
		heroStars = { Herbalist = 5 }, partnerTeam = { Front = {}, Back = { "Herbalist" } }, partnerStars = { Herbalist = 2 },
		enemyHeroMult = 1, tieFirst = "P",
	})
	b:startTurn()
	for i, share in { 0.3, 0.15, 0.1 } do
		assert(math.abs(b.units[i].shield - b.units[i].maxHp * share) <= 1, "Duo unit " .. i)
	end
end)

local function grows(hero: string, values: any, opts: any?, play: (any, any) -> number): (number, number)
	local results = {}
	for _, stars in { 1, 5 } do
		local passive = table.clone(HeroData[hero].passive)
		for key, value in values do
			passive[key] = value
		end
		with({ [hero] = passive }, function()
			local b = fight({ heroStars = { [hero] = stars } }, { Front = { hero }, Back = {} })
			table.insert(results, play(b, b.units[1]))
		end)
	end
	return results[1], results[2]
end
local one, five = grows("Guard", { value = 0.1, perStar = { value = 0.1 } }, nil, function(b, u)
	b:applyDamage(u, 100, "E1", "attack", {})
	return u.maxHp - u.hp
end)
assert(one == 90 and five == 50, "Guard's damage cut")
one, five = grows("Warden", { value = 0.2, perStar = { value = 0.05 } }, nil, function(b, u)
	act(b, u)
	return u.shield / u.maxHp
end)
assert(math.abs(one - 0.2) < 0.01 and math.abs(five - 0.4) < 0.01, "Warden's Shield")
one, five = grows("Stoker", { value = 1, perStar = { value = 0.25 } }, nil, function(b, u)
	local brute = unit(b, "Brute")
	brute.burns = { { dmg = 1, ticks = 1, source = "E2" } }
	b:hit(u, brute, 10, true, {})
	return brute.maxHp - brute.hp
end)
assert(one == 20 and five == 30, "Stoker's bonus against Burning enemies")
one, five = grows("Herbalist", { turns = 2, perStar = { turns = 0.25 } }, nil, function(b, u)
	act(b, u)
	return u.regen.ticks
end)
assert(one == 2 and five == 3, "Herbalist's Regen turns")
one, five = grows("Brewer", { turns = 2, perStar = { turns = 0.5 } }, nil, function(b, u)
	b:addHero("Stoker", "Back")
	act(b, u)
	return unit(b, "Stoker").rally
end)
assert(one == 2 and five == 4, "Brewer's Rally turns")

-- Star passives (Earl, 2026-12-22): what each hero's text says at 1 and at 5 stars, and the engine using it.
local AT_STARS = {
	Herbalist = { "11%", "23%" }, Guard = { "9%", "17%" }, Stoker = { "100% more", "200% more" }, Brewer = { "", "47%" },
	Skater = { "8%", "28%" }, Drummer = { "", "47%" }, Falconer = { "44%", "60%" }, Mason = { "23%", "55%" }, Brawler = { "61%", "141%" },
	Tracker = { "", "32%" }, Acrobat = { "36%", "56%" }, Beekeeper = { "18%", "50%" }, IceFisher = { "", "65%" }, Baker = { "", "10%" },
	Bellringer = { "", "75%" }, Lancer = { "17%", "49%" }, Warden = { "20%", "32%" }, StormCaller = { "19%", "31%" }, Duelist = { "20%", "48%" },
	Puppeteer = { "", "40%" }, Sniper = { "", "20%" }, Lamplighter = { "9%", "21%" }, Pyre = { "17%", "29%" }, Alchemist = { "44%", "52%" },
	FrostKnight = { "44%", "84%" }, Conductor = { "7%", "11%" }, Riftwalker = { "20%", "24%" }, Timekeeper = { "59%", "75%" },
	SnowglobeKeeper = { "47%", "51%" },
} :: { [string]: { string } }
local SECOND = { Mason = "16%", Lancer = "26%", StormCaller = "11%", Alchemist = "14%", FrostKnight = "21%" } :: { [string]: string }
for id, def in HeroData do
	local want = AT_STARS[id]
	assert(want, id .. " has no star passive numbers")
	local text = Effects.passiveText(def.passive, 5)
	assert(Effects.passiveText(def.passive, 1) == def.passive.text and string.find(def.passive.text, want[1], 1, true), id .. " at 1 star: " .. def.passive.text)
	assert(string.find(text, want[2], 1, true) and string.find(text, SECOND[id] or "", 1, true), id .. " at 5 stars: " .. text)
	assert(not string.find(text, "[{}]"), id .. " has an unfilled number: " .. text)
end
assert(Effects.passiveText(EnemyData.ClockBoss.passive, 5) == EnemyData.ClockBoss.passive.text, "creatures have no star text")
local evolvedText = Effects.passiveText(Evolutions.def(HeroData.Guard, "Guard.A").passive, 5)
assert(string.find(evolvedText, "17%", 1, true) and string.find(evolvedText, "Bodyguard", 1, true), evolvedText)

for path, want in { ["Falconer.A"] = "80%", ["Brawler.B"] = "150%", ["Lancer.A"] = "80%" } do
	local hero = string.split(path, ".")[1]
	local def = Evolutions.def(HeroData[hero], path)
	local text = string.split(Effects.passiveText(def.passive, 5), " Evolved")[1]
	assert(string.find(text, want, 1, true), "a number the evolution sets does not grow in the text: " .. text)
	local b = fight({ heroStars = { [hero] = 5 }, heroEvo = { [hero] = string.sub(path, -1) } }, { Front = { hero }, Back = {} })
	assert(string.format("%d%%", math.round(b.units[1].def.passive.value * 100)) == want, path .. " in the fight")
end
-- An evolution needs 5 stars, so the number it sets has to beat what the 5-star passive already has.
do
	local own = HeroData.Falconer.passive :: any
	local best = own.value + 4 * own.perStar.value
	assert((Evolutions.def(HeroData.Falconer, "Falconer.A").passive :: any).value > best + 0.01, "Falconer A adds something at 5 stars")
end

local function duel(hero: string, stars: number, evo: string?): (any, any, any)
	local b = fight({ heroStars = { [hero] = stars }, heroEvo = if evo then { [hero] = evo } else nil }, { Front = { hero }, Back = { "Stoker" } })
	return b, unit(b, hero), unit(b, "Brute")
end
local function taken(b: any, by: any, foe: any): number
	local before = foe.hp
	b:hit(by, foe, 1000, false, {})
	return before - foe.hp
end
for _, case in { { 1, 0 }, { 5, 1 } } do
	local stars, grown = case[1], case[2]
	local b, u, foe = duel("Brewer", stars)
	local stoker = unit(b, "Stoker")
	foe.maxHp, foe.hp = 1e6, 1e6
	b:addRally(stoker, u.id, {})
	assert(math.abs(stoker.rallyPower - 0.12 * grown) < 1e-9 and math.abs(taken(b, stoker, foe) - (1350 + 120 * grown)) <= 1, "Brewer's Rally")
	b:addRally(stoker, "nobody", {})
	assert(math.abs(stoker.rallyPower - 0.12 * grown) < 1e-9, "a normal Rally does not weaken a stronger one")
	stoker.rally = 0
	b:addRally(stoker, "nobody", {})
	assert(stoker.rallyPower == 0, "the extra ends with the Rally")

	b, u, foe = duel("IceFisher", stars)
	foe.maxHp, foe.hp = 1e6, 1e6
	b:addMark(foe, u, {})
	assert(math.abs(taken(b, unit(b, "Stoker"), foe) - (1250 + 400 * grown)) <= 1, "Ice Fisher's Mark")

	b, u, foe = duel("Sniper", stars)
	foe.maxHp, foe.hp = 1e6, 1e6
	assert(taken(b, u, foe) == 1000, "Sniper's extra needs a Mark")
	foe.marked = true
	assert(math.abs(taken(b, u, foe) - (1250 + 200 * grown)) <= 1, "Sniper against a Marked enemy")

	b, u, foe = duel("Tracker", stars)
	u.atk = 1000
	b:addPoison(foe, u, {})
	assert(math.abs(foe.poisons[1].dmg - (150 + 48 * grown)) <= 1, "Tracker's Poison")

	b, u, foe = duel("Puppeteer", stars)
	foe.burns = { { dmg = 100, ticks = 2, source = "x" } }
	b:copyEffects(foe, u, u, {})
	b:copyEffects(u, foe, u, {})
	assert(math.abs(u.burns[1].dmg - (100 + 40 * grown)) <= 1 and foe.burns[2].dmg == u.burns[1].dmg, "Puppeteer's copies grow once")

	b, u = duel("Baker", stars)
	b:startTurn()
	local regen = unit(b, "Stoker").regen
	assert(regen and math.abs(regen.ratio - (0.06 + 0.04 * grown)) < 1e-9, "Baker's starting Regen")
	b:addRegen(unit(b, "Stoker"), u.id, {})
	assert(math.abs(unit(b, "Stoker").regen.ratio - (0.06 + 0.04 * grown)) < 1e-9, "Fresh Bread does not weaken it")

	b, u = duel("Guard", stars, "A")
	b:applyDamage(u, 100, "E1", "attack", {})
	assert(u.maxHp - u.hp == (if grown == 1 then 83 else 85), "an evolved Guard keeps the better number")
end

local evolved = Evolutions.def(HeroData.Falconer, "Falconer.A") :: any -- shared by every fight, so the real one goes back after
local realPassive = evolved.passive
evolved.passive = table.clone(realPassive)
evolved.passive.team, evolved.passive.perStar = 0.1, { value = 0.05, team = 0.1 }
for _, stars in { 5, 1 } do
	local b = fight({ heroStars = { Falconer = stars }, heroEvo = { Falconer = "A" } }, { Front = {}, Back = { "Falconer" } })
	local p = b.units[1].def.passive
	assert(b.units[1].evo == "Falconer.A" and p.value == Evolutions.Paths["Falconer.A"].passive.value)
	assert(math.abs(p.team - 0.1 * stars) < 1e-9, "numbers the path does not set still grow")
end
evolved.passive = realPassive

local HOOKS, GIVES, TARGETS = {}, {}, {}
for id in Effects.Hooks do
	table.insert(HOOKS, id)
end
for id in BattleEngine.PassiveGives do
	table.insert(GIVES, id)
end
for id in BattleEngine.PassiveTargets do
	table.insert(TARGETS, id)
end
table.sort(HOOKS)
table.sort(GIVES)
table.sort(TARGETS)

local empty = fight(nil, { Front = {}, Back = {} })
assert(empty:startTurn() and empty:endTurn() == "lose", "an empty team just loses")

local ids = {}
for id in HeroData do
	table.insert(ids, id)
end
table.sort(ids)
local rng = Random.new(181)
local function play(seed: number): (string, number)
	local pick = Random.new(seed)
	local passives, team, stars = {}, { Front = {}, Back = {} }, {}
	for i = 1, 5 do
		local id = ids[(seed * 5 + i) % #ids + 1]
		table.insert(team[if i <= 2 then "Front" else "Back"], id)
		stars[id] = pick:NextInteger(1, 5)
		local passive = table.clone(HeroData[id].passive) :: any
		passive.triggers = {}
		for _, on in HOOKS do
			local give = GIVES[pick:NextInteger(1, #GIVES)]
			local harm = give == "Burn" or give == "Poison" or give == "Chill" or give == "Mark" or give == "Damage"
			table.insert(passive.triggers, {
				on = on, who = if pick:NextInteger(1, 2) == 1 then "team" else nil, below = 0.5, value = 0.1, turns = 2, give = give,
				to = if harm then "foes" else TARGETS[pick:NextInteger(1, #TARGETS)], perStar = { value = 0.02 },
			})
		end
		passives[id] = passive
	end
	local result, fired = nil, 0
	with(passives, function()
		local b = fight({ heroStars = stars, heroMult = {}, enemyScale = 4, enemyHpScale = 12 }, team)
		for step = 1, 5000 do
			local _, can = b:startTurn()
			if can then
				local events = b:resolveAction(if step % 3 == 0 then nil else ({ 0, 1, 2, 99, -1, 2.5, 0 / 0 })[pick:NextInteger(1, 7)])
				fired += #events
			end
			for _, u in b.units do
				assert(u.hp >= 0 and u.hp <= u.maxHp and u.hp == u.hp and u.shield >= 0 and (u.alive == (u.hp > 0)), u.name .. " is in a broken state")
			end
			result = b:endTurn()
			if result then
				break
			end
		end
	end)
	assert(result, "the fight ends")
	return result :: any, fired
end
for _ = 1, 40 do
	local seed = rng:NextInteger(1, 100000)
	local r1, n1 = play(seed)
	local r2, n2 = play(seed)
	assert(r1 == r2 and n1 == n2, "the same fight plays the same way")
end

-- A typo in a trigger or a perStar would otherwise do nothing, silently.
local function checkNumbers(label: string, data: any)
	for name, step in data.perStar or {} do
		assert(type(step) == "number" and type(data[name]) == "number", label .. ": perStar." .. name .. " needs a number beside it")
	end
	for _, value in data do
		if type(value) == "table" and value ~= data.perStar then
			checkNumbers(label, value)
		end
	end
end
local function checkPassive(label: string, passive: any)
	checkNumbers(label, passive)
	for i, t in passive.triggers or {} do
		local name = label .. " trigger " .. i
		assert(Effects.Hooks[t.on], name .. ": unknown hook " .. tostring(t.on))
		assert((BattleEngine.PassiveGives :: any)[t.give], name .. ": unknown effect " .. tostring(t.give))
		assert((BattleEngine.PassiveTargets :: any)[t.to], name .. ": unknown target " .. tostring(t.to))
		assert(t.who == nil or t.who == "me" or t.who == "team", name .. ": who is me or team")
		assert(t.limit == nil or t.limit == "battle" or t.limit == "round", name .. ": limit is battle or round")
		assert(t.on ~= "lowHealth" or type(t.below) == "number", name .. ": lowHealth needs below")
	end
end
for id, def in HeroData do
	checkPassive(id, def.passive)
end
for id, def in EnemyData do
	checkPassive(id, def.passive)
end
for id, path in Evolutions.Paths do
	if path.passive then
		checkPassive(id, Evolutions.def(HeroData[path.hero], id).passive)
	end
end
assert(not pcall(checkPassive, "typo", { triggers = { { on = "onKill", give = "Heal", to = "self" } } }), "a typo is caught")
assert(not pcall(checkPassive, "typo", { perStar = { valeu = 1 } }), "a perStar typo is caught")

print("passives: all checks passed")
