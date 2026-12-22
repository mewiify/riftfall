--!strict
-- The rotating featured heroes of the normal gem banner (Gabr, 2026-12-18). Who is featured comes from the clock
-- alone, so every server and every player sees the same heroes and nothing is saved. No Roblox services in here.

local Config = require(script.Parent.Config)
local HeroData = require(script.Parent.Parent.Combat.HeroData)

local Featured = {}

-- Heroes a normal summon can give, by rarity, in a fixed order. Shard heroes and event heroes
-- (separate event collection, D-054) never come from normal summons.
local pools: { [string]: { string } } = {}
for id, def in HeroData do
	if not Config.ShardHeroes[id] and not (def :: any).event then
		pools[def.rarity] = pools[def.rarity] or {}
		table.insert(pools[def.rarity], id)
	end
end
for _, list in pools do
	table.sort(list)
end

function Featured.pool(rarity: string): { string }
	return pools[rarity] or {}
end

-- The featured hero per featured rarity. now = UTC seconds.
function Featured.current(now: number): { [string]: string }
	local turn = math.floor((now - Config.Featured.epoch) / Config.Featured.periodSeconds)
	local heroes = {}
	for _, rarity in Config.Featured.rarities do
		local pool = Featured.pool(rarity)
		if #pool > 0 then
			heroes[rarity] = pool[turn % #pool + 1]
		end
	end
	return heroes
end

function Featured.upNext(now: number): { [string]: string }
	return Featured.current(now + Config.Featured.periodSeconds)
end

function Featured.secondsLeft(now: number): number
	local period = Config.Featured.periodSeconds
	return period - (now - Config.Featured.epoch) % period
end

-- "42:13" until the next change.
function Featured.clock(now: number): string
	local left = math.ceil(Featured.secondsLeft(now))
	return string.format("%d:%02d", left // 60, left % 60)
end

-- "Riftwalker, Pyre": the names of current() or upNext(), in the order of Config.Featured.rarities.
function Featured.names(heroes: { [string]: string }): string
	local names = {}
	for _, rarity in Config.Featured.rarities do
		if heroes[rarity] then
			table.insert(names, HeroData[heroes[rarity]].name)
		end
	end
	return table.concat(names, ", ")
end

-- The share of a rarity's summons that gives this hero, with `star` as the featured hero of its pool (nil = none).
function Featured.part(pool: { string }, star: string?, id: string): number
	if #pool == 1 then
		return 1
	elseif not star then
		return 1 / #pool
	end
	return if id == star then Config.Featured.share else (1 - Config.Featured.share) / (#pool - 1)
end

-- Every summonable hero with its chance in percent per summon right now, best rarity first. Guarantees come on top.
function Featured.heroOdds(now: number): { { id: string, rarity: string, chance: number, featured: boolean } }
	local current = Featured.current(now)
	local odds = {}
	for i = #Config.RarityOdds, 1, -1 do
		local entry = Config.RarityOdds[i]
		local pool, star = Featured.pool(entry.rarity), current[entry.rarity]
		for _, id in pool do
			table.insert(odds, { id = id, rarity = entry.rarity, chance = entry.chance * Featured.part(pool, star, id), featured = id == star })
		end
	end
	return odds
end

-- The hero for a rolled rarity. now = nil means no featured heroes (the event banner's normal pulls).
-- fromPity = a guarantee gave this rarity, which always gives the featured hero.
function Featured.pick(rarity: string, now: number?, rng: Random, fromPity: boolean): string
	return Featured.pickWith(rarity, if now then Featured.current(now)[rarity] else nil, rng, fromPity)
end

-- The same with the featured hero given (nil = none), for banners that name their own.
function Featured.pickWith(rarity: string, star: string?, rng: Random, fromPity: boolean): string
	local pool = Featured.pool(rarity)
	if not star or #pool == 1 then
		return pool[rng:NextInteger(1, #pool)]
	end
	if fromPity or rng:NextNumber() < Config.Featured.share then
		return star
	end
	local other = pool[rng:NextInteger(1, #pool - 1)] -- one of the others: the last hero stands in for the featured one
	return if other == star then pool[#pool] else other
end

return Featured
