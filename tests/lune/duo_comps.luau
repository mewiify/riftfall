-- Searches for strong enemy hero line-ups for the Duo Tower (an evolutionary search with the real fight code).
-- In the repo folder:  lune run tests/lune/duo_comps <size> <seed> <generations>
-- Prints JSON: the best line-ups found and their win rate against random Duo pairs at equal strength.
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")
local Sim = require("./roblox")("tests/lune/DuoSim.luau")

local size = tonumber(process.args[1]) or 10
local seed = tonumber(process.args[2]) or 1
local gens = tonumber(process.args[3]) or 20
local POP, OPP = 24, 50
local PAIR_MULT = tonumber(process.args[4]) or 2 -- the pairs are this much stronger, so only good line-ups win
local maxFront = if size >= 8 then 4 else 2
local rng = Sim.Random.new(seed)

local function key(ids)
	local c = table.clone(ids)
	table.sort(c)
	return table.concat(c, ",")
end

local function opponents(n)
	local list = {}
	for i = 1, n do
		list[i] = { Sim.layout(Sim.randomTeam(rng, 5), 2), Sim.layout(Sim.randomTeam(rng, 5), 2), rng:NextInteger(1, 2 ^ 30) }
	end
	return list
end

-- Share of fights the line-up wins against these pairs (the pair loses = the line-up wins).
local function score(ids, opp)
	local enemy = Sim.layout(ids, maxFront)
	local wins = 0
	for _, o in opp do
		local r = Sim.fight(o[1], enemy, PAIR_MULT, 1, o[2], o[3])
		if r ~= "win" then
			wins += 1
		end
	end
	return wins / #opp
end

local function mutate(ids)
	local c = table.clone(ids)
	local used = {}
	for _, id in c do
		used[id] = true
	end
	local swaps = rng:NextInteger(1, 2)
	for _ = 1, swaps do
		local i = rng:NextInteger(1, #c)
		local id
		repeat
			id = Sim.POOL[rng:NextInteger(1, #Sim.POOL)]
		until not used[id]
		used[c[i]] = nil
		used[id] = true
		c[i] = id
	end
	return c
end

local function cross(a, b)
	local pool, used, out = {}, {}, {}
	for _, id in a do table.insert(pool, id) end
	for _, id in b do table.insert(pool, id) end
	while #out < size do
		local id = pool[rng:NextInteger(1, #pool)]
		if not used[id] then
			used[id] = true
			table.insert(out, id)
		end
	end
	return out
end

local pop = {}
for i = 1, POP do
	pop[i] = { ids = Sim.randomTeam(rng, size) }
end
for g = 1, gens do
	local opp = opponents(OPP)
	for _, p in pop do
		p.fit = score(p.ids, opp)
	end
	table.sort(pop, function(x, y) return x.fit > y.fit end)
	local nextPop, seen = {}, {}
	for i = 1, POP // 3 do
		table.insert(nextPop, { ids = pop[i].ids })
		seen[key(pop[i].ids)] = true
	end
	while #nextPop < POP do
		local a = pop[rng:NextInteger(1, POP // 2)].ids
		local b = pop[rng:NextInteger(1, POP // 2)].ids
		local child = if rng:NextNumber() < 0.5 then mutate(a) else mutate(cross(a, b))
		if not seen[key(child)] then
			seen[key(child)] = true
			table.insert(nextPop, { ids = child })
		end
	end
	stdio.ewrite(string.format("gen %d best %.2f %s\n", g, pop[1].fit, key(pop[1].ids)))
	pop = nextPop
end
-- Final check of the survivors on more pairs.
local opp = opponents(200)
local out = {}
for i = 1, POP // 3 do
	local l = Sim.layout(pop[i].ids, maxFront)
	table.insert(out, { front = l.Front, back = l.Back, win = score(pop[i].ids, opp) })
end
table.sort(out, function(x, y) return x.win > y.win end)
print(serde.encode("json", out))
