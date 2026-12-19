-- Checks for the summon table (src/shared/Progression/SummonTable.luau) and its rules (Summoning): the odds of every
-- banner, the guarantees, the star costs, and changing the numbers live. Run: lune run tests/lune/rules
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local SummonTable = require(Shared.Progression.SummonTable)
local Summoning = require(Shared.Progression.Summoning)
local Config = require(Shared.Progression.Config)
local Rules = require(Shared.Progression.Rules)
local EventTower = require(Shared.Progression.EventTower)
local Events = require(Shared.Events)
local HeroData = require(Shared.Combat.HeroData)
local RANK = Config.RarityRank

local function copy(t: any): any
	local new = table.clone(t)
	for k, v in new do
		new[k] = if type(v) == "table" then copy(v) else v
	end
	return new
end

-- Every banner's odds add up to 100% and only give things that exist
assert(Summoning.problem(SummonTable) == nil, Summoning.problem(SummonTable))
for id, banner: any in SummonTable.banners do
	local total = 0
	for _, entry in banner.odds do
		total += entry.chance
		assert(if id == "Rift" then RANK[entry.rarity] else entry.rarity == "Event" or entry.rarity == "Normal", id .. " odds: " .. entry.rarity)
		assert(Summoning.chance(id, entry.rarity) == entry.chance, "the screens read the same number")
	end
	assert(math.abs(total - 100) < 1e-6, `{id} odds add up to 100, got {total}`)
end
for _, event in Events.list do
	assert((SummonTable.banners :: any)[event.id], event.id .. " banner has odds")
end
assert(Config.RarityOdds == SummonTable.banners.Rift.odds and Config.Pity == SummonTable.banners.Rift.pity, "the game reads this table")

-- Rolls match the odds
local rng = Random.new(11)
local ROLLS = 200000
for id, banner: any in SummonTable.banners do
	local got: { [string]: number } = {}
	for _ = 1, ROLLS do
		local rarity = Summoning.roll(banner.odds, rng)
		got[rarity] = (got[rarity] or 0) + 1
	end
	for _, entry in banner.odds do
		assert(math.abs((got[entry.rarity] or 0) / ROLLS * 100 - entry.chance) < 0.5, `{id} {entry.rarity} comes as often as listed`)
	end
end
local Winter = Events.get("Winter")
local hits = 0
for _ = 1, ROLLS do
	local hero = EventTower.roll(Winter, rng)
	if hero then
		hits += 1
		assert((HeroData :: any)[hero].event, "the event line gives event heroes")
	end
end
assert(math.abs(hits / ROLLS * 100 - Summoning.chance("Winter", "Event")) < 0.1, "the event banner uses its odds")

-- A guarantee comes exactly on its summon, and not one earlier. worst = a roll that always gives Common.
local worst: any = { NextNumber = function() return 0 end }
for rarity, limit in Config.Pity do
	local pity = { Epic = 0, Legendary = 0, Mythic = 0 }
	for n = 1, limit * 2 do
		local got, fromPity = Summoning.rollRarity(pity, worst)
		local due = n % limit == 0
		assert((RANK[got] >= RANK[rarity]) == due or (not due and RANK[got] < RANK[rarity]), `{rarity} on summon {n}`)
		assert(fromPity == (got ~= "Common"), "only a guarantee beats the worst luck")
	end
end
local pity = { Epic = 4, Legendary = 9, Mythic = Config.Pity.Mythic - 1 }
local rarity, fromPity = Summoning.rollRarity(pity, worst)
assert(rarity == "Mythic" and fromPity and pity.Epic == 0 and pity.Legendary == 0 and pity.Mythic == 0, "a Mythic resets every counter")
pity = { Epic = 0, Legendary = 5, Mythic = 7 }
rarity, fromPity = Summoning.rollRarity(pity, worst, "Epic")
assert(rarity == "Epic" and not fromPity and pity.Epic == 0 and pity.Legendary == 6 and pity.Mythic == 8, "the first 10-summon's Epic resets only Epic")
-- With normal luck nobody ever waits longer than the limits
pity = { Epic = 0, Legendary = 0, Mythic = 0 }
for _ = 1, 50000 do
	Summoning.rollRarity(pity, rng)
	for r, limit in Config.Pity do
		assert((pity :: any)[r] < limit, r .. " guarantee is never passed")
	end
end

-- One cost for every star
assert(#SummonTable.stars == Config.MaxStars - 1, "a cost for every star up to the max")
for star, cost in SummonTable.stars do
	local hero: any = { stars = star }
	assert(Rules.starCost(hero) == cost.copies and Rules.starGoldCost(hero) == cost.gold, "star costs come from the table")
end
assert(Rules.starCost({ stars = Config.MaxStars } :: any) == nil)

-- Changing the numbers live: all or nothing
local before = copy(SummonTable)
local function refused(word: string, change: (any) -> ())
	local new = copy(before)
	change(new)
	local why = Summoning.set(new)
	assert(why and string.find(why, word, 1, true), `should be refused with "{word}", got {why}`)
	assert(Summoning.chance("Rift", "Mythic") == before.banners.Rift.odds[5].chance and Config.Pity.Epic == before.banners.Rift.pity.Epic, "a refused table changes nothing")
end
refused("Rift odds add up to", function(t) t.banners.Rift.odds[5].chance += 1 t.banners.Rift.pity.Epic = 5 end)
refused("Winter odds add up to", function(t) t.banners.Winter.odds[1].chance = 5 end)
refused("a number, 0 or more", function(t) t.banners.Rift.odds[1].chance = -1 end)
refused("a number, 0 or more", function(t) t.banners.Rift.odds[1].chance = 0 / 0 end)
refused("a number, 0 or more", function(t) t.stars[1].copies = "1" end)
refused("must be Common", function(t) t.banners.Rift.odds[1].rarity = "Mythic" end)
refused("must be a table", function(t) t.banners.Winter = nil end)
refused("unknown", function(t) t.banners.Rift.pity.Rare = 5 end)
refused("pity must go up", function(t) t.banners.Rift.pity.Epic = 100 end)
refused("whole number", function(t) t.banners.Rift.pity.Epic = 2.5 end)
refused("cost of star", function(t) t.stars[2].copies = 0 end)
assert(Summoning.set(5) ~= nil and Summoning.set(nil) ~= nil, "not a table")
local new = copy(before) -- example numbers
new.banners.Rift.odds[1].chance, new.banners.Rift.odds[5].chance = 60, 10
new.banners.Rift.pity.Epic = 7
new.stars[4] = { copies = 9, gold = 1 }
assert(Summoning.set(new) == nil)
assert(Config.RarityOdds[5].chance == 10 and Config.Pity.Epic == 7 and Rules.starCost({ stars = 4 } :: any) == 9, "every reader sees the new numbers")
new.banners.Rift.pity.Epic = 8
assert(Config.Pity.Epic == 7, "the caller's table is copied, not shared")
assert(Summoning.set(before) == nil and Config.Pity.Epic == before.banners.Rift.pity.Epic, "and back")

print("summoning: all checks passed")
