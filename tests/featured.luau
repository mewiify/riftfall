-- Checks for src/shared/Progression/Featured.luau, the rotating featured heroes. Run: lune run tests/lune/rules
local Featured = require("../src/shared/Progression/Featured")
local Config = require("../src/shared/Progression/Config")
local HeroData = require("../src/shared/Combat/HeroData")

local period, share = Config.Featured.periodSeconds, Config.Featured.share
local start = Config.Featured.epoch + 500000 * period
local chance, total = {}, 0
for _, entry in Config.RarityOdds do
	chance[entry.rarity] = entry.chance
	total += entry.chance
end
assert(math.abs(total - 100) < 1e-9, "RarityOdds add up to 100")

-- Pools leave out shard, event and draft heroes
for rarity in chance do
	local pool = Featured.pool(rarity)
	assert(#pool > 0, "somebody to summon in " .. rarity)
	for _, id in pool do
		local def: any = HeroData[id]
		assert(def.rarity == rarity and not def.event and not def.draft and not Config.ShardHeroes[id], id .. " is summonable")
	end
end
assert(not table.find(Featured.pool("Mythic"), "Timekeeper") and not table.find(Featured.pool("Mythic"), "SnowglobeKeeper"))

-- The same all hour, the next one exactly on the hour, and round again after the whole pool
for _, rarity in Config.Featured.rarities do
	local pool = Featured.pool(rarity)
	local seen = {}
	for turn = 0, #pool - 1 do
		local at = start + turn * period
		local id = Featured.current(at)[rarity]
		seen[id] = true
		assert(Featured.current(at + period - 1)[rarity] == id, "the same for the whole hour")
		assert(Featured.current(at + period)[rarity] == Featured.upNext(at)[rarity], "up next comes true")
		assert(#pool == 1 or Featured.current(at + period)[rarity] ~= id, "changes on the hour")
	end
	for _, id in pool do
		assert(seen[id], id .. " gets a turn")
	end
	assert(Featured.current(start + #pool * period)[rarity] == Featured.current(start)[rarity], "wraps around")
end
assert(Featured.secondsLeft(start) == period and Featured.secondsLeft(start + period - 1) == 1)
assert(Featured.clock(start + period - 73) == "1:13" and Featured.clock(start + period - 0.5) == "0:01")

-- The odds list: everybody once, 100% together, the featured hero has its share
local sum, count = 0, 0
for _, hero in Featured.heroOdds(start) do
	sum += hero.chance
	count += 1
	local pool = Featured.pool(hero.rarity)
	assert(hero.featured == (Featured.current(start)[hero.rarity] == hero.id))
	if #pool == 1 then
		assert(hero.chance == chance[hero.rarity], "a one-hero pool gets the whole rarity")
	elseif hero.featured then
		assert(math.abs(hero.chance - share * chance[hero.rarity]) < 1e-9, "the featured share")
	end
end
assert(math.abs(sum - 100) < 1e-9, "hero odds add up to 100, got " .. sum)
local summonable = 0
for rarity in chance do
	summonable += #Featured.pool(rarity)
end
assert(count == summonable, "every summonable hero is listed")

-- Picks match the list
local rng = Random.new(7)
local PICKS = 200000
for _, rarity in { "Legendary", "Epic" } do
	local pool, star = Featured.pool(rarity), Featured.current(start)[rarity]
	local got: { [string]: number } = {}
	for _ = 1, PICKS do
		local id = Featured.pick(rarity, start, rng, false)
		got[id] = (got[id] or 0) + 1
	end
	for _, id in pool do
		local want = if not star then 1 / #pool elseif id == star then share else (1 - share) / (#pool - 1)
		assert(math.abs((got[id] or 0) / PICKS - want) < 0.01, id .. " is picked as often as listed")
	end
end
local plain = 0
for _ = 1, PICKS do
	plain += if Featured.pick("Legendary", nil, rng, true) == Featured.current(start).Legendary then 1 else 0
end
assert(math.abs(plain / PICKS - 1 / #Featured.pool("Legendary")) < 0.01, "no featured hero on the event banner")
for _ = 1, 200 do
	assert(Featured.pick("Legendary", start, rng, true) == Featured.current(start).Legendary, "a guarantee gives the featured hero")
	assert(Featured.pick("Mythic", start, rng, false) == "Riftwalker" or #Featured.pool("Mythic") > 1, "a one-hero pool")
end

print("featured: all checks passed")
