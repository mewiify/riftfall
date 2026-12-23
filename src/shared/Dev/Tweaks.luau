--!strict
-- The numbers the dev panel can change while the game runs. Nothing here is saved: every number is
-- back to normal after a restart. The server changes its copy, and the panel changes the player's
-- copy to match, so the screens show the same numbers.

local Shared = script.Parent.Parent
local Combat = Shared:WaitForChild("Combat")
local HeroData = require(Combat:WaitForChild("HeroData"))
local EnemyData = require(Combat:WaitForChild("EnemyData"))
local Effects = require(Combat:WaitForChild("Effects"))
local BattleEngine = require(Combat:WaitForChild("BattleEngine"))
local Config = require(Shared:WaitForChild("Progression"):WaitForChild("Config"))

export type Tweak = {
	id: string,
	group: string, -- a hero id, an enemy id, "Rules" or "Economy"
	name: string,
	default: number,
	min: number,
	max: number,
	whole: boolean, -- only whole numbers make sense
	holder: any,
	key: any,
}

local Tweaks = {}
Tweaks.list = {} :: { Tweak }
local byId: { [string]: Tweak } = {}

local function add(group: string, name: string, holder: any, key: any, min: number, max: number, whole: boolean)
	local tweak = { id = group .. "." .. name, group = group, name = name, default = holder[key], min = min, max = max, whole = whole, holder = holder, key = key }
	table.insert(Tweaks.list, tweak)
	byId[tweak.id] = tweak
end

for _, data in { HeroData :: any, EnemyData :: any } do
	local ids = {}
	for id in data do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local def = data[id]
		add(id, "Health", def, "hp", 1, 1e6, true)
		add(id, "Attack", def, "atk", 0, 1e6, true)
		add(id, "Speed", def, "spd", 1, 1000, true)
		if def.passive.value then
			add(id, "Passive power", def.passive, "value", 0, if def.passive.id == "DamageReduction" then 1 else 20, false)
		end
		for _, ability in def.abilities do
			add(id, ability.name .. " cooldown", ability, "cooldown", 0, 20, true)
			if ability.value then
				add(id, ability.name .. " power", ability, "value", 0, 20, false)
			end
		end
	end
end

-- These are shares taken away from something, so more than all of it would turn the effect around.
local SHARES = { CHILL_SLOW = 0.95, POISON_WEAKEN = 1, SHIELD_REDUCTION = 1 }
for _, data in { Effects :: any, BattleEngine.Tuning :: any } do
	local keys = {}
	for key, value in data do
		if typeof(value) == "number" then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	for _, key in keys do
		local whole = key:find("TICKS") ~= nil or key:find("TURNS") ~= nil or key:find("LIMIT") ~= nil or key == "BOSS_SHIELD"
		local name = key:sub(1, 1) .. key:sub(2):lower():gsub("_", " ")
		add("Rules", name, data, key, if whole then 1 else 0, SHARES[key] or (if whole then 1e5 else 20), whole)
	end
end

add("Economy", "Summon 1 cost", Config, "SummonCost", 0, 1e6, true)
add("Economy", "Summon 10 cost", Config, "SummonTenCost", 0, 1e6, true)
for _, entry in Config.RarityOdds do
	add("Economy", entry.rarity .. " odds %", entry, "chance", 0, 100, false)
end
for _, rarity in { "Epic", "Legendary", "Mythic" } do
	add("Economy", rarity .. " pity", Config.Pity, rarity, 1, 1e5, true)
end
for star, cost in Config.StarCosts do
	add("Economy", `Copies for {star + 1} stars`, cost, "copies", 1, 1e5, true)
	add("Economy", `Gold for {star + 1} stars`, cost, "gold", 0, 1e7, true)
end
add("Economy", "Stats per level", Config, "LevelStatBonus", 0, 10, false)
add("Economy", "Stats per star", Config, "StarStatBonus", 0, 10, false)
add("Economy", "Level refund share", Config, "LevelRefundRatio", 0, 1, false)
add("Economy", "Player XP for level 2", Config, "PlayerXpPerLevel", 1, 1e6, true)

function Tweaks.value(tweak: Tweak): number
	return tweak.holder[tweak.key]
end

-- Returns the number that was set, or nil if the request makes no sense.
function Tweaks.set(id: any, value: any): number?
	local tweak = if typeof(id) == "string" then byId[id] else nil
	if not tweak or typeof(value) ~= "number" or value ~= value then
		return nil
	end
	local number = math.clamp(value, tweak.min, tweak.max)
	if tweak.whole then
		number = math.round(number)
	end
	tweak.holder[tweak.key] = number
	return number
end

function Tweaks.reset()
	for _, tweak in Tweaks.list do
		tweak.holder[tweak.key] = tweak.default
	end
end

-- Everything that differs from the game's own numbers, as { [id] = number }.
function Tweaks.changed(): { [string]: number }
	local changed = {}
	for _, tweak in Tweaks.list do
		if Tweaks.value(tweak) ~= tweak.default then
			changed[tweak.id] = Tweaks.value(tweak)
		end
	end
	return changed
end

return Tweaks
