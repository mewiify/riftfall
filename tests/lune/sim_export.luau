-- Writes tools/battle-sim/data.json for the Rust battle simulator (see tools/battle-sim/README.md),
-- straight from the game code as it is now: every hero, enemy and evolved hero, every rule number,
-- the Smart Auto weights and the TeamPower opponents. Run it after any change to the combat code or data:
--   lune run tests/lune/sim_export [OUT]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local load = require("./roblox")
local Game = load("tests/lune/Game.luau")
local TeamPower = load("tests/lune/TeamPower.luau")
local Effects = load("src/shared/Combat/Effects.luau") -- already loaded by Game, so the same tables
local Evolutions = load("src/shared/Combat/Evolutions.luau")
local BattleEngine, HeroData, EnemyData, SmartAuto = Game.BattleEngine, Game.HeroData, Game.EnemyData, Game.SmartAuto

-- The Rust engine knows a few triggers by this name, and stops on any other.
local function trigger(p: any): string
	local t = p.triggers[1]
	assert(#p.triggers == 1 and not t.who and not t.effect and not t.every and not t.limit, p.id .. ": the Rust engine needs this trigger added")
	return t.on .. " " .. t.give .. " " .. t.to
end

local function unit(d: any, kind: string): any
	local p = d.passive
	local abilities = {}
	for _, a in d.abilities do
		table.insert(abilities, { id = a.id, cooldown = a.cooldown or 0, value = a.value or 0, hasValue = a.value ~= nil })
	end
	local row = {}
	for r, b in d.rowBuff do
		row[r] = { hp = b.hp, atk = b.atk } -- a missing number stays missing, as in the game
	end
	return {
		id = d.id,
		kind = kind,
		rarity = d.rarity,
		class = d.class or "",
		hp = d.hp,
		atk = d.atk,
		spd = d.spd,
		rowBuff = row,
		boss = d.boss == true,
		event = d.event == true,
		evo = d.evo or "",
		passive = {
			id = p.id,
			value = p.value or 0,
			hasValue = p.value ~= nil,
			team = p.team or 0,
			turns = p.turns or 0,
			hasTurns = p.turns ~= nil,
			ambush = if p.ambush then p.ambush.kind else "",
			ambushValue = if p.ambush then p.ambush.value or 0 else 0,
			trigger = if p.triggers then trigger(p) else "",
			triggerValue = if p.triggers then p.triggers[1].value or p.value or 0 else 0,
			triggerTurns = if p.triggers then p.triggers[1].turns or p.turns or 0 else 0,
		},
		abilities = abilities,
	}
end

local heroes, enemies, evolved = {}, {}, {}
for id, d in HeroData do
	heroes[id] = unit(d, "hero")
end
for id, d in EnemyData do
	enemies[id] = unit(d, "enemy")
end
for pathId, path in Evolutions.Paths do
	local u = unit(Evolutions.def(HeroData[path.hero], pathId), "hero")
	u.overrides = {} -- passive numbers the path sets itself (a change to the hero's own number does not reach them)
	for key in path.passive or {} do
		table.insert(u.overrides, key)
	end
	table.sort(u.overrides)
	evolved[pathId] = u
end

local numbers = function(t: any): any
	local out = {}
	for k, v in t do
		if type(v) == "number" then
			out[k] = v
		end
	end
	return out
end

-- Smart Auto adds up its measured results in the order Luau walks this table. Floating-point sums
-- depend on the order, so the Rust copy adds them up in the same one.
local f = SmartAuto.measure({ units = {}, queue = {}, byId = {} }, { units = {}, queue = {}, byId = {} }, "P", {})
local order = {}
for key in f do
	table.insert(order, key)
end

-- TeamPower's opponents, read back from its own export so both simulators always use the same ones.
local foes = {}
for line in string.gmatch(TeamPower.export(), "[^\n]+") do
	local w = string.split(line, " ")
	if w[1] == "foe" then
		local nf, nb = tonumber(w[5]) :: number, tonumber(w[6]) :: number
		local front, back = {}, {}
		for i = 1, nf do
			table.insert(front, w[6 + i])
		end
		for i = 1, nb do
			table.insert(back, w[6 + nf + i])
		end
		table.insert(foes, { group = w[2], low = tonumber(w[3]), high = tonumber(w[4]), Front = front, Back = back })
	end
end

local AutoUse = load("src/shared/Combat/AutoUse.luau")
local autoUse = {}
for id, c in AutoUse.Abilities do
	autoUse[id] = { when = c.when, below = c.below or 0, row = c.row or "", atLeast = c.atLeast or 1, effect = c.effect or "" }
end

local data = {
	heroes = heroes,
	enemies = enemies,
	evolved = evolved,
	effects = numbers(Effects),
	tuning = numbers(BattleEngine.Tuning),
	evoTuning = numbers(Evolutions.Tuning),
	weights = numbers(SmartAuto.WEIGHTS),
	weightOrder = order,
	autoUse = autoUse,
	autoUseBonus = AutoUse.BONUS,
	teamPower = { level = 3, steps = 7, foes = foes },
}
local out = process.args[1] or "tools/battle-sim/data.json"
fs.writeFile(out, serde.encode("json", data, true) .. "\n")
print("wrote " .. out)
