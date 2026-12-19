-- Checks Smart Auto's per-ability conditions (src/shared/Combat/AutoUse.luau, read by SmartAuto.luau).
-- Run without Studio: `lune run tests/lune/rules` in the repo folder. An error means a rule broke.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local Evolutions = require(Shared.Combat.Evolutions)
local SmartAuto = require(Shared.Combat.SmartAuto)
local AutoUse = require(Shared.Combat.AutoUse)

-- 1. Every hero ability and every evolution ability has one valid condition, and no entry is left over.
local function checkCondition(id: string)
	local c = AutoUse.Abilities[id]
	assert(c, "AutoUse.luau has no condition for ability " .. id .. ": add one (use { when = \"scored\" } for none)")
	assert(AutoUse.KINDS[c.when], id .. ": unknown condition kind " .. tostring(c.when))
	local function count(n: number?, needed: boolean)
		if n == nil then
			assert(not needed, id .. ": " .. c.when .. " needs atLeast")
		else
			assert(n >= 1 and n % 1 == 0, id .. ": atLeast must be a whole number, 1 or more")
		end
	end
	if c.when == "allyLow" then
		assert(type(c.below) == "number" and c.below > 0 and c.below <= 1, id .. ": allyLow needs below between 0 and 1")
		assert(c.row == nil or c.row == "Front" or c.row == "Back", id .. ": allyLow row must be Front or Back")
	elseif c.when == "enemyActsNext" then
		count(c.atLeast, false)
	elseif c.when == "enemyCount" then
		count(c.atLeast, true)
	elseif c.when == "enemiesWith" then
		assert(c.effect and AutoUse.EFFECTS[c.effect], id .. ": enemiesWith needs a known effect")
		count(c.atLeast, true)
	end
end

local known: { [string]: boolean } = {}
for _, def in HeroData do
	for _, ability in def.abilities do
		checkCondition(ability.id)
		known[ability.id] = true
	end
end
for id in Evolutions.Abilities do
	checkCondition(id)
	known[id] = true
end
for id in AutoUse.Abilities do
	assert(known[id], "AutoUse.luau has a condition for " .. id .. ", which is no hero or evolution ability")
end
-- The moves Auto never used before must have a real condition now.
for _, id in { "Taunt", "EnGarde", "Snowglobe", "EvoMarionette", "EvoCollector", "EvoLastBastion" } do
	assert(AutoUse.Abilities[id].when ~= "scored", id .. " needs a condition, or Auto never uses it")
end

-- Helpers ---------------------------------------------------------------------------------------------

-- Plays a fight on auto until it is this hero's turn and it can act.
local function turnOf(b: any, heroId: string): any
	for _ = 1, 200 do
		local _, can = b:startTurn()
		local u = b.current
		if can and u.side == "P" and u.def.id == heroId then
			return u
		end
		if can then
			b:resolveAction(nil)
		end
		assert(b:endTurn() == nil, "sample fight ended before " .. heroId .. "'s turn")
	end
	error("no turn for " .. heroId)
end

local function indexOf(u: any, abilityId: string): number
	for i, ability in u.def.abilities do
		if ability.id == abilityId then
			return i
		end
	end
	error(u.def.id .. " has no ability " .. abilityId)
end

-- Every ability ready and every living unit at full health, so only the test's own changes count.
local function reset(b: any, u: any)
	for i in u.cooldowns do
		u.cooldowns[i] = 0
	end
	for _, unit in b.units do
		if unit.alive then
			unit.hp = unit.maxHp
		end
	end
end

local function has(events: { any }, kind: string): boolean
	for _, e in events do
		if e.type == kind then
			return true
		end
	end
	return false
end

-- The enemy with the highest attack that can still be stopped, put next in line so it acts before me.
local function strongestActsNext(b: any): any
	local strongest = nil
	for _, foe in b:hittable("E") do
		if not foe.frozen and foe.trapped <= 0 and (not strongest or foe.atk > strongest.atk) then
			strongest = foe
		end
	end
	assert(strongest, "sample fight has no enemy to stop")
	if not table.find(b.queue, strongest.id) then
		table.insert(b.queue, 1, strongest.id)
	end
	return strongest
end

local ENEMIES = { Front = { "Grunt", "Brute" }, Back = { "Slinger" } }

-- 2. Taunt: used when a back-row ally is below half health, not before.
do
	local b = BattleEngine.new({ Front = { "Warden" }, Back = { "Herbalist", "Stoker" } }, ENEMIES, { tieFirst = "P" })
	local warden = turnOf(b, "Warden")
	reset(b, warden)
	local taunt = indexOf(warden, "Taunt")
	assert(table.find(b:readyAbilities(warden), taunt), "Taunt should be ready")
	assert(not SmartAuto.conditionMet(b, warden, "Taunt"), "healthy back row: Taunt's condition is false")
	assert(SmartAuto.choose(b) ~= taunt, "healthy back row: Auto does not Taunt")

	local stoker
	for _, u in b.units do
		if u.def.id == "Stoker" then
			stoker = u
		end
	end
	assert(stoker and stoker.alive and stoker.row == "Back", "Stoker should stand in the back row")
	stoker.hp = math.floor(stoker.maxHp * 0.4)
	assert(SmartAuto.conditionMet(b, warden, "Taunt"), "back-row ally at 40%: Taunt's condition is true")
	assert(SmartAuto.choose(b, nil, true) ~= taunt, "measured scores alone never pick Taunt (the old gap)")
	assert(SmartAuto.choose(b) == taunt, "Auto picks Taunt when a back-row ally is below half")
	local events = b:resolveAction(nil)
	assert(has(events, "taunt") and warden.taunt > 0, "Auto's turn should Taunt")
end

-- 3a. Control (Snowglobe): trap the strongest enemy when it acts before the Keeper's next turn.
do
	local b = BattleEngine.new({ Front = { "Guard" }, Back = { "SnowglobeKeeper", "Herbalist" } }, ENEMIES, { tieFirst = "P" })
	local keeper = turnOf(b, "SnowglobeKeeper")
	reset(b, keeper)
	local globe = indexOf(keeper, "Snowglobe")
	local strongest = strongestActsNext(b)
	assert(table.find(b:readyAbilities(keeper), globe), "Snowglobe should be ready")
	assert(SmartAuto.conditionMet(b, keeper, "Snowglobe"), "strongest enemy acts next: Snowglobe's condition is true")
	assert(SmartAuto.choose(b, nil, true) ~= globe, "measured scores alone never pick Snowglobe (the old gap)")
	assert(SmartAuto.choose(b) == globe, "Auto picks Snowglobe on the enemy that acts next")
	local events = b:resolveAction(nil)
	assert(has(events, "trapped") and strongest.trapped > 0, "Auto's turn should trap the strongest enemy")
end

-- 3b. Control (Puppeteer's Marionette evolution): the strongest enemy skips its next turn.
do
	local b = BattleEngine.new({ Front = { "Guard" }, Back = { "Puppeteer", "Herbalist" } }, ENEMIES, { tieFirst = "P", heroEvo = { Puppeteer = "A" } })
	local puppeteer = turnOf(b, "Puppeteer")
	reset(b, puppeteer)
	local marionette = indexOf(puppeteer, "EvoMarionette")
	local strongest = strongestActsNext(b)
	assert(table.find(b:readyAbilities(puppeteer), marionette), "Marionette should be ready")
	assert(SmartAuto.choose(b, nil, true) ~= marionette, "measured scores alone never pick Marionette (the old gap)")
	assert(SmartAuto.choose(b) == marionette, "Auto picks Marionette on the enemy that acts next")
	local events = b:resolveAction(nil)
	assert(has(events, "frozen") and strongest.frozen, "Auto's turn should stop the strongest enemy")
end

-- 4. Conditions false: the picks are the measured ones, exactly as before.
do
	-- One enemy left: Snowglobe's condition (at least 2 enemies) is false, so no trap that stalls the fight.
	local b = BattleEngine.new({ Front = { "Guard" }, Back = { "SnowglobeKeeper" } }, { Front = { "Brute" }, Back = {} }, { tieFirst = "P" })
	local keeper = turnOf(b, "SnowglobeKeeper")
	reset(b, keeper)
	strongestActsNext(b)
	assert(not SmartAuto.conditionMet(b, keeper, "Snowglobe"), "one enemy left: Snowglobe's condition is false")
	assert(SmartAuto.choose(b) == SmartAuto.choose(b, nil, true), "one enemy left: same pick as before")
end
do
	-- Whole fights: on every turn where no ready ability's condition holds, Auto picks exactly as before.
	local fights = {
		{ { Front = { "Warden", "Duelist" }, Back = { "SnowglobeKeeper", "Herbalist", "Stoker" } }, nil },
		{ { Front = { "Guard", "Warden" }, Back = { "Puppeteer", "Lamplighter", "Pyre" } }, { Puppeteer = "A", Warden = "B" } },
		{ { Front = { "Guard" }, Back = { "Tracker", "Pyre", "Herbalist" } }, nil },
	}
	local checked, plainTurns = 0, 0
	for n, fight in fights do
		local b = BattleEngine.new(fight[1], ENEMIES, { tieFirst = if n % 2 == 0 then "E" else "P", heroEvo = fight[2] })
		local over = nil
		local turns = 0
		while not over do
			turns += 1
			assert(turns < 3000, "sample fight never ended")
			local _, can = b:startTurn()
			local u = b.current
			if can and u.side == "P" then
				local anyMet = false
				for _, i in b:readyAbilities(u) do
					anyMet = anyMet or SmartAuto.conditionMet(b, u, u.def.abilities[i].id)
				end
				if not anyMet and #b:readyAbilities(u) > 0 then
					plainTurns += 1
					assert(SmartAuto.choose(b) == SmartAuto.choose(b, nil, true), "no condition holds, so Auto must pick as before")
				end
				checked += 1
			end
			if can then
				b:resolveAction(nil)
			end
			over = b:endTurn()
		end
	end
	assert(checked > 0 and plainTurns > 0, "sample fights should have hero turns to compare")
end

print("Smart Auto checks passed")
