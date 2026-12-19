--!strict
-- The rules for SummonTable.luau: rolling with pity, and changing its numbers safely. No Roblox services in here.

local SummonTable = require(script.Parent.SummonTable)
local Config = require(script.Parent.Config)

local Summoning = {}

type Odds = { { rarity: string, chance: number } }
type Pity = { Epic: number, Legendary: number, Mythic: number }
local RANK = Config.RarityRank
local PITY = { "Mythic", "Legendary", "Epic" } -- highest first: the best guarantee that is due wins

function Summoning.roll(odds: Odds, rng: Random): string
	local roll, total = rng:NextNumber(0, 100), 0
	for _, entry in odds do
		total += entry.chance
		if roll < total then
			return entry.rarity
		end
	end
	return odds[1].rarity
end

local function atLeast(rarity: string, minimum: string): string
	return if RANK[rarity] >= RANK[minimum] then rarity else minimum
end

-- The rarity of one normal summon, and whether a guarantee gave it. Updates `pity`, the player's summons since
-- the last hero of each rarity or better (D-032).
function Summoning.rollRarity(pity: Pity, rng: Random, forceAtLeast: string?): (string, boolean)
	local counts, limits = pity :: any, Config.Pity :: any
	local rarity = Summoning.roll(Config.RarityOdds, rng)
	if forceAtLeast then
		rarity = atLeast(rarity, forceAtLeast)
	end
	local due: string? = nil
	for _, r in PITY do
		if counts[r] + 1 >= limits[r] then
			due = r
			rarity = atLeast(rarity, r)
			break
		end
	end
	for _, r in PITY do
		counts[r] = if RANK[rarity] >= RANK[r] then 0 else counts[r] + 1
	end
	return rarity, rarity == due
end

-- A banner's chance in percent for one line of its odds.
function Summoning.chance(banner: string, rarity: string): number
	for _, entry in (SummonTable.banners :: any)[banner].odds :: Odds do
		if entry.rarity == rarity then
			return entry.chance
		end
	end
	return 0
end

-- `new` must have the same lines as `old`, with a number wherever `old` has one.
local function sameShape(new: any, old: any, path: string): string?
	if type(new) ~= "table" then
		return path .. " must be a table"
	end
	for key in new do
		if old[key] == nil then
			return `{path}.{tostring(key)} is unknown`
		end
	end
	for key, was in old do
		local value, at = new[key], `{path}.{tostring(key)}`
		if type(was) == "table" then
			local bad = sameShape(value, was, at)
			if bad then
				return bad
			end
		elseif type(was) == "number" then
			if type(value) ~= "number" or not (value >= 0 and value < math.huge) then
				return at .. " must be a number, 0 or more"
			end
		elseif value ~= was then
			return `{at} must be {tostring(was)}`
		end
	end
	return nil
end

-- Why `new` can't be the summon table, or nil if it can. Same layout as SummonTable.luau.
function Summoning.problem(new: any): string?
	local bad = sameShape(new, SummonTable, "table")
	if bad then
		return bad
	end
	for id, banner in new.banners do
		local total = 0
		for _, entry in banner.odds do
			total += entry.chance
		end
		if math.abs(total - 100) > 1e-6 then
			return `{id} odds add up to {total}, not 100`
		end
	end
	local pity = new.banners.Rift.pity
	for rarity, limit in pity do
		if limit < 1 or limit % 1 ~= 0 then
			return rarity .. " pity must be a whole number, 1 or more"
		end
	end
	if not (pity.Epic < pity.Legendary and pity.Legendary < pity.Mythic) then
		return "pity must go up: Epic, Legendary, Mythic"
	end
	for star, cost in new.stars do
		if cost.copies < 1 or cost.copies % 1 ~= 0 or cost.gold % 1 ~= 0 then
			return `the cost of star {star + 1} must be whole numbers, with at least 1 copy`
		end
	end
	return nil
end

local function copyNumbers(from: any, to: any)
	for key, value in from do
		if type(value) == "table" then
			copyNumbers(value, to[key])
		else
			to[key] = value
		end
	end
end

-- Puts a whole new table live, or changes nothing and returns why. Only for the side it runs on: a server that
-- does this must have its players' clients do it too, or their screens keep showing the old odds.
function Summoning.set(new: any): string?
	local bad = Summoning.problem(new)
	if not bad then
		copyNumbers(new, SummonTable) -- in place: Config and the dev panel hold parts of this table
	end
	return bad
end

return Summoning
