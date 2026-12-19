--!strict
-- Which heroes the Units page shows (Update 1: role and rarity filters). Three filters stack: row (Front / Back),
-- role (the class tag) and rarity. "All" lets everything through. No Roblox services in here, so Lune can test it.

local Config = require(script.Parent.Config)

local UnitFilter = {}

UnitFilter.ROWS = { "All", "Front", "Back" }
UnitFilter.ROLES = { "All", "Tank", "DPS", "Support", "Healer" }
UnitFilter.RARITIES = { "All", "Common", "Rare", "Epic", "Legendary", "Mythic" }

export type Filters = { row: string, role: string, rarity: string }

-- Everything shown: the state when the Units page opens.
function UnitFilter.fresh(): Filters
	return { row = "All", role = "All", rarity = "All" }
end

-- The choice after `current` in a list, wrapping back to the first ("All"). Unknown values start over.
function UnitFilter.next(list: { string }, current: string): string
	local i = table.find(list, current)
	return if i then list[i % #list + 1] else list[1]
end

-- Whether one hero passes all three filters. A hero buffed in both rows counts as Front and as Back,
-- as the row tabs always did.
function UnitFilter.matches(def: any, filters: Filters): boolean
	local both = def.rowBuff ~= nil and def.rowBuff.Front ~= nil and def.rowBuff.Back ~= nil
	if filters.row ~= "All" and def.row ~= filters.row and not both then
		return false
	end
	if filters.role ~= "All" and def.class ~= filters.role then
		return false
	end
	if filters.rarity ~= "All" and def.rarity ~= filters.rarity then
		return false
	end
	return true
end

-- The hero ids the grid shows, rarest first, then by id. all = the hero index (owned or not); otherwise owned only.
function UnitFilter.list(heroes: { [string]: any }, owned: { [string]: any }, all: boolean, filters: Filters): { string }
	local ids = {}
	for id, def in heroes do
		if (all or owned[id]) and UnitFilter.matches(def, filters) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local x, y = Config.RarityRank[heroes[a].rarity] or 0, Config.RarityRank[heroes[b].rarity] or 0
		if x ~= y then
			return x > y
		end
		return a < b
	end)
	return ids
end

-- Short text for a filter button: "Role" / "Rarity" while it shows everything, else the choice itself.
function UnitFilter.caption(kind: string, value: string): string
	if value ~= "All" then
		return value
	end
	return if kind == "role" then "Role" elseif kind == "rarity" then "Rarity" else "All"
end

return UnitFilter
