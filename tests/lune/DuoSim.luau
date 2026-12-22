-- Duo Tower balance helpers for Lune: hero line-up search and floor climbs with the real fight code.
-- Used by tests/lune/duo.luau. Nothing here is loaded by the game.
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local Config = require(Shared.Progression.Config)

local DuoSim = {}

-- Every hero a player can own (no limited event heroes).
local POOL = {}
for id, def in HeroData do
	if type(def) == "table" and def.rarity and not def.event then
		table.insert(POOL, id)
	end
end
table.sort(POOL)
DuoSim.POOL = POOL

-- Puts heroes in their suggested rows; flex heroes fill whichever row is short.
function DuoSim.layout(ids: { string }, maxFront: number): { Front: { string }, Back: { string } }
	local front, back, flex = {}, {}, {}
	for _, id in ids do
		local row = HeroData[id].suggestedRow or HeroData[id].row
		if HeroData[id].rowBuff and HeroData[id].rowBuff.Front and HeroData[id].rowBuff.Back then
			table.insert(flex, id)
		elseif row == "Front" then
			table.insert(front, id)
		else
			table.insert(back, id)
		end
	end
	for _, id in flex do
		table.insert(if #front < maxFront then front else back, id)
	end
	while #front > maxFront do
		table.insert(back, table.remove(front))
	end
	if #front == 0 then
		table.insert(front, table.remove(back, 1))
	end
	return { Front = front, Back = back }
end

function DuoSim.randomTeam(rng: any, size: number, exclude: { [string]: boolean }?): { string }
	local picked, used = {}, {}
	while #picked < size do
		local id = POOL[rng:NextInteger(1, #POOL)]
		if not used[id] and not (exclude and exclude[id]) then
			used[id] = true
			table.insert(picked, id)
		end
	end
	return picked
end

local function multFor(ids: { string }, mult: number): { [string]: number }
	local m = {}
	for _, id in ids do
		m[id] = mult
	end
	return m
end

-- One fight, both sides on auto. a / b are layouts of heroes. Returns "win" when a wins.
-- partner: optional second team on side a (a Duo pair), aMult / bMult scale health and attack.
function DuoSim.fight(a, b, aMult: number, bMult: number, partner, seed: number?): (string, number)
	if seed then
		math.randomseed(seed)
	end
	local all = {}
	for _, row in { a.Front, a.Back, if partner then partner.Front else {}, if partner then partner.Back else {} } do
		for _, id in row do
			table.insert(all, id)
		end
	end
	local enemyIds = {}
	for _, row in { b.Front, b.Back } do
		for _, id in row do
			table.insert(enemyIds, id)
		end
	end
	local battle = BattleEngine.new(a, b, {
		heroMult = multFor(all, aMult),
		partnerTeam = partner,
		partnerMult = multFor(all, aMult),
		pvp = { roundLimit = 60, limitRule = "health" },
		enemyMult = multFor(enemyIds, bMult),
	})
	while true do
		local _, canAct = battle:startTurn()
		if canAct then
			battle:resolveAction(nil)
		end
		local result = battle:endTurn()
		if result then
			return result, battle.round
		end
	end
end


local DuoTower = require(Shared.Progression.DuoTower)
DuoSim.DuoTower = DuoTower

-- One Duo Tower floor exactly as BattleService runs it, both pairs on auto. Returns "win" if the pair wins.
function DuoSim.floorFight(a, b, mult: number, n: number): string
	local floor = DuoTower.floor(n)
	local ruleIds = {}
	for _, rule in floor.rules do
		table.insert(ruleIds, rule.id)
	end
	local all = {}
	for _, row in { a.Front, a.Back, b.Front, b.Back } do
		for _, id in row do
			table.insert(all, id)
		end
	end
	local battle = BattleEngine.new(a, floor.enemies, {
		heroMult = multFor(all, mult),
		partnerTeam = b,
		partnerMult = multFor(all, mult),
		enemyScale = floor.scale,
		enemyHpScale = floor.hpScale,
		enemyHeroMult = floor.heroMult,
		enemyHeroStars = floor.heroStars,
		rules = ruleIds,
	})
	while true do
		local _, canAct = battle:startTurn()
		if canAct then
			battle:resolveAction(nil)
		end
		local result = battle:endTurn()
		if result then
			return result
		end
	end
end

-- How far a pair climbs: tries each floor up to `tries` times, stops at the first floor it can't beat.
function DuoSim.climb(a, b, mult: number, tries: number, cap: number): number
	local n = 1
	while n <= cap do
		local won = false
		for _ = 1, tries do
			if DuoSim.floorFight(a, b, mult, n) == "win" then
				won = true
				break
			end
		end
		if not won then
			return n - 1
		end
		n += 1
	end
	return cap
end

DuoSim.Random = Random
DuoSim.Config = Config
DuoSim.HeroData = HeroData
DuoSim.BattleEngine = BattleEngine
return DuoSim
