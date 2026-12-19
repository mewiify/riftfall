--!strict
-- Numbers that can change after launch without a game update, from the live config on the Creator Hub
-- (Configs page). Each key below is a number there, for example summonCost = 100.
--
-- Every value falls back to the number written in the game (Config, Dailies, Lore, Social) when the live
-- config has no value for it, or one that is not a whole number between min and max. Nothing here is saved.
-- The game reads the numbers where it always did: apply() writes the live value into that same field,
-- on the server (LiveConfigService.server.luau) and on each player's copy (LiveValues.client.luau), so the
-- screens show what the server charges and pays.
-- Live numbers still need the same OK from Earl, Gabr or Spencer as any other number.

local Progression = script.Parent
local Shared = Progression.Parent
local Config = require(Progression:WaitForChild("Config"))
local Dailies = require(Progression:WaitForChild("Dailies"))
local Lore = require(Shared:WaitForChild("Codex"):WaitForChild("Lore"))
local Social = require(Shared:WaitForChild("Social"):WaitForChild("Social"))

export type Entry = { key: string, holder: any, field: string, min: number, max: number, default: number }

local LiveValues = {}

LiveValues.LIST = {} :: { Entry }

local function add(key: string, holder: any, field: string, min: number, max: number)
	table.insert(LiveValues.LIST, { key = key, holder = holder, field = field, min = min, max = max, default = holder[field] })
end

-- key on the Creator Hub, where the game keeps it, and the range a live value must be in.
add("summonCost", Config, "SummonCost", 1, 100000) -- gems for one summon
add("summonTenCost", Config, "SummonTenCost", 1, 1000000) -- gems for a 10-summon
add("replayGems", Config, "ReplayGems", 0, 10000) -- gems for winning a cleared campaign stage again
add("afkCapSeconds", Config, "AfkCapSeconds", 3600, 72 * 3600) -- most offline time that pays
add("dailyTaskGems", Dailies, "TASK_GEMS", 0, 100000) -- gems per daily task
add("comboGems", Lore, "COMBO_GEMS", 0, 10000) -- gems for a new Codex combo
add("giftGold", Social, "GiftGold", 0, 100000) -- gold in one friend gift

-- The number to use for `entry`, given what the live config holds (nil when it has nothing).
-- Accepts a number or numeric text; anything else, or anything out of range, gives the default.
function LiveValues.pick(entry: Entry, raw: any): number
	local value = if typeof(raw) == "string" then tonumber(raw) else raw
	if typeof(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < entry.min or value > entry.max then
		return entry.default
	end
	return value
end

-- Writes every listed value. `get(key)` returns the live value for a key, or nil. A key that errors counts as nil.
-- Returns the numbers now in use, by key.
function LiveValues.apply(get: (key: string) -> any): { [string]: number }
	local used = {}
	for _, entry in LiveValues.LIST do
		local ok, raw = pcall(get, entry.key)
		local value = LiveValues.pick(entry, if ok then raw else nil)
		entry.holder[entry.field] = value
		used[entry.key] = value
	end
	return used
end

-- Puts every value back to the number written in the game.
function LiveValues.reset()
	for _, entry in LiveValues.LIST do
		entry.holder[entry.field] = entry.default
	end
end

return LiveValues
