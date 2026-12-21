-- Plays the Winter Tower's floors with sample teams, so a change to the floors, their rules or the enemy numbers
-- can't make the event unbeatable (or free) without a test failing. Part of `lune run tests/lune/rules`.
local process = require("@lune/process")
local Game = require("./roblox")("tests/lune/Game.luau")
local BE, Rules, HeroData, Config, W = Game.BattleEngine, Game.Rules, Game.HeroData, Game.Config, Game.EventTower
local Winter = Game.Events.get("Winter")

-- A team of every hero at this level and star count, laid out by auto-fill (event heroes left out, since few
-- players will have one).
local function sampleTeam(level, stars)
	local owned, mult = {}, {}
	for id, hero in HeroData do
		if not (hero :: any).event then
			owned[id] = { level = level, stars = stars, dupes = 0, goldSpent = 0, coresSpent = 0 }
			mult[id] = Config.statMultiplier(level, stars)
		end
	end
	return Rules.autoFill(owned, 5), mult
end

-- The highest floor in a row this team clears, playing Auto, with this seed.
local function climb(team, mult, seed, top)
	math.randomseed(seed)
	for n = 1, top do
		local f = W.floor(Winter, n)
		local rules = {}
		for _, rule in f.rules do
			table.insert(rules, rule.id)
		end
		local battle = BE.new(team, f.enemies, { heroMult = mult, enemyScale = f.scale, enemyHpScale = f.hpScale, rules = rules })
		local result
		repeat
			local _, canAct = battle:startTurn()
			if canAct then
				battle:resolveAction(nil)
			end
			result = battle:endTurn()
		until result
		if result ~= "win" then
			return n - 1
		end
	end
	return top
end

local SEEDS = { 1, 2, 3 }
local CLEARS, TOP = 10, 120
-- Gabr 2026-12-19: the best team reaches about floor 60-65. The best maxed team (level 30, 5 stars) clears every
-- reward floor up to 50, and stops before floor 70, every time.
local maxed, maxedMult = sampleTeam(30, 5)
local LOW, HIGH = Winter.tower.milestones[#Winter.tower.milestones].floor, 69
local reached = {}
for _, seed in SEEDS do
	local best = climb(maxed, maxedMult, seed, TOP)
	table.insert(reached, best)
	assert(best >= LOW, `the best maxed team stopped on Winter Floor {best + 1} (seed {seed}); it should clear at least {LOW}`)
	assert(best < HIGH, `the best maxed team cleared {best} Winter floors (seed {seed}); it should stop around floor 60-65`)
end
-- A new player's team (level 1, 1 star) does not get far.
local fresh, freshMult = sampleTeam(1, 1)
local freshBest = climb(fresh, freshMult, 1, TOP)
assert(freshBest < CLEARS, `a level 1 team cleared {freshBest} Winter floors; the first floors are too easy`)
-- Gabr 2026-12-20: a team that has just reached 4-1 (where the Winter Tower opens) clears at least floor 5 in one
-- climb, so its first climb pays a ten-pull. Its strength is the weakest that wins 3-10 (StagePower).
local opens = Game.StagePower[Winter.tower.unlockStage].all
local newTeam, newMult = sampleTeam(1, 1)
for id in newMult do
	newMult[id] = opens
end
local newBest = {}
for _, seed in SEEDS do
	local best = climb(newTeam, newMult, seed, TOP)
	table.insert(newBest, best)
	assert(best >= 5, `a team that just reached 4-1 cleared only {best} Winter floors (seed {seed}); it should clear floor 5`)
end
print(`Winter floors checks passed (maxed team: {table.concat(reached, ", ")} floors; 4-1 team: {table.concat(newBest, ", ")}; level 1 team: {freshBest})`)
