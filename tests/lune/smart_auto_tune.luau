-- Tunes Smart Auto's weights (src/shared/Combat/SmartAuto.luau) with simulated fights. No Studio needed.
-- In the repo folder:  lune run tests/lune/smart_auto_tune [fights] [passes] [evo]
-- Score = how often a team played by Smart Auto beats the same team played by the old Auto
-- (first ready ability), over random 5-hero mirror matches, both tie-break sides. 50% = no better.
-- It prints the best weights found; copy them into SmartAuto.WEIGHTS by hand.
local process = require("@lune/process")
local game = require("./roblox")("tests/lune/Game.luau")
local BattleEngine, HeroData, EnemyData, SmartAuto, Evolutions = game.BattleEngine, game.HeroData, game.EnemyData, game.SmartAuto, game.Evolutions

local FIGHTS = tonumber(process.args[1]) or 200
local PASSES = tonumber(process.args[2]) or 2
local USE_EVO = process.args[3] == "evo" -- every hero gets a random evolution path (A or B), same on both sides

local ids = {}
for id, def in HeroData do
	if not (def :: any).event then
		table.insert(ids, id)
	end
end
table.sort(ids)
for id, def in HeroData do -- heroes can stand on the enemy side for mirror matches
	if not EnemyData[id] then
		EnemyData[id] = def
	end
end

local function teams(seed: number, n: number)
	local rng = game.Random.new(seed)
	local list = {}
	for _ = 1, n do
		local pool = table.clone(ids)
		local t = { Front = {}, Back = {} }
		for k = 1, 5 do
			local j = rng:NextInteger(1, #pool)
			table.insert(if k <= 2 then t.Front else t.Back, pool[j])
			table.remove(pool, j)
		end
		local evo = {}
		for _, id in ids do
			local options = Evolutions.ByHero[id]
			evo[id] = options[rng:NextInteger(1, #options)].key
		end
		table.insert(list, { team = t, evo = evo })
	end
	return list
end

-- Smart Auto plays side P, the old rule plays side E (it is not an Echo Duel, so E keeps the old rule).
local function fight(t, tie: string, weights): string
	local opts: any = { tieFirst = tie }
	if USE_EVO then
		opts.heroEvo, opts.enemyEvo = t.evo, t.evo
		opts.enemyHeroMult = 1 -- the Duo Tower enemy path is the one that applies enemyEvo outside Echo Duels
	end
	local b = BattleEngine.new(t.team, t.team, opts)
	if weights == "off" then
		(b :: any).smartAuto = false
	else
		(b :: any).smartWeights = weights
	end
	for _ = 1, 5000 do
		local _, canAct = b:startTurn()
		if canAct then
			b:resolveAction(nil)
		end
		local r = b:endTurn()
		if r then
			return r
		end
	end
	return "lose"
end

local function rate(list, weights): number
	local wins = 0
	for _, t in list do
		for _, tie in { "P", "E" } do
			if fight(t, tie, weights) == "win" then
				wins += 1
			end
		end
	end
	return wins / (2 * #list)
end

local list = teams(1217, FIGHTS)
local best = table.clone(SmartAuto.WEIGHTS)
local bestRate = rate(list, best)
print(string.format("start: %.1f%%", bestRate * 100))
print(string.format("old rule vs old rule (side bias): %.1f%%", rate(list, "off") * 100))
local keys = {}
for k in best do
	table.insert(keys, k)
end
table.sort(keys)
for pass = 1, PASSES do
	for _, k in keys do
		for _, factor in { 0, 0.5, 2 } do
			local trial = table.clone(best)
			trial[k] = best[k] * factor
			if trial[k] ~= best[k] then
				local r = rate(list, trial)
				if r > bestRate + 0.002 then
					best, bestRate = trial, r
					print(string.format("pass %d: %s x%s -> %.1f%%", pass, k, tostring(factor), r * 100))
				end
			end
		end
	end
end
print(string.format("best: %.1f%%", bestRate * 100))
print(string.format("check on other teams: %.1f%%", rate(teams(4242, FIGHTS), best) * 100))
for _, k in keys do
	print(string.format("\t%s = %s,", k, tostring(best[k])))
end
