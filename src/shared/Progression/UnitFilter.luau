--!strict
-- Which heroes the Units page shows, and in what order (Update 1: filter and sort popup, like the unit
-- inventory in Roblox tower defense games). The row tabs stay on the page; the Filter button opens a popup
-- where classes and rarities are switched on and off (several at once, none on = all of them) and the
-- sort order is picked. Heroes in the party always come first (Gabr, 2026-12-19: "your equipped units are at
-- the top of the unit list not scattered"), then the player's favorites (Earl, 2026-12-22). No Roblox services in here, so Lune can test it.

local Config = require(script.Parent.Config)
local Rules = require(script.Parent.Rules)

local UnitFilter = {}

UnitFilter.ROWS = { "All", "Front", "Back" }
UnitFilter.CLASSES = { "Tank", "DPS", "Support", "Healer" }
UnitFilter.RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
UnitFilter.SORTS = { "Rarity", "Power", "Class", "Level" }

export type Filters = {
	row: string,
	classes: { [string]: boolean },
	rarities: { [string]: boolean },
	sort: string,
}

local CLASS_ORDER = {}
for i, name in UnitFilter.CLASSES do
	CLASS_ORDER[name] = i
end

-- Everything shown: the state when the Units page opens. The sort carries over if one is given.
function UnitFilter.fresh(sort: string?): Filters
	return {
		row = "All",
		classes = {},
		rarities = {},
		sort = if sort and table.find(UnitFilter.SORTS, sort) then sort else "Rarity",
	}
end

-- Switch one class or rarity on or off.
function UnitFilter.toggle(set: { [string]: boolean }, value: string)
	set[value] = if set[value] then nil :: any else true
end

-- How many classes and rarities are switched on (the number on the Filter button).
function UnitFilter.count(filters: Filters): number
	local n = 0
	for _ in filters.classes do
		n += 1
	end
	for _ in filters.rarities do
		n += 1
	end
	return n
end

-- Text for the Filter button: "Filter" while everything shows, "Filter (2)" with two switched on.
function UnitFilter.caption(filters: Filters): string
	local n = UnitFilter.count(filters)
	return if n > 0 then "Filter (" .. n .. ")" else "Filter"
end

-- Switch every class and rarity off (the row tab and the sort stay as they are).
function UnitFilter.clear(filters: Filters)
	table.clear(filters.classes)
	table.clear(filters.rarities)
end

-- The party as a set of hero ids: { Front = {...}, Back = {...} } -> { [id] = true }.
function UnitFilter.equipped(party: any): { [string]: boolean }
	local set = {}
	if party then
		for _, row in { party.Front, party.Back } do
			for _, id in row or {} do
				set[id] = true
			end
		end
	end
	return set
end

-- Whether one hero passes. A hero buffed in both rows counts as Front and as Back, as the row tabs always did.
-- Classes and rarities with nothing switched on let every hero through.
function UnitFilter.matches(def: any, filters: Filters): boolean
	local both = def.rowBuff ~= nil and def.rowBuff.Front ~= nil and def.rowBuff.Back ~= nil
	if filters.row ~= "All" and def.row ~= filters.row and not both then
		return false
	end
	if next(filters.classes) ~= nil and not filters.classes[def.class] then
		return false
	end
	if next(filters.rarities) ~= nil and not filters.rarities[def.rarity] then
		return false
	end
	return true
end

-- The hero ids the grid shows, in order. all = the hero index (owned or not); otherwise owned only.
-- Heroes in `equipped` (the party) come first, then `favorites`, then the rest, each part in the chosen sort:
-- Rarity: rarest first. Power (the number on the unit card) and Level: highest first, heroes the player does not
-- own last. Class: Tank, DPS, Support, Healer, each rarest first (Gabr, 2026-12-19: sort by class, power, rarity). Ties go rarest first, then by id, so the order never jumps.
function UnitFilter.list(
	heroes: { [string]: any },
	owned: { [string]: any },
	all: boolean,
	filters: Filters,
	equipped: { [string]: boolean }?,
	favorites: { [string]: boolean }?
): { string }
	local party, pinned = equipped or {}, favorites or {}
	local ids = {}
	for id, def in heroes do
		if (all or owned[id]) and UnitFilter.matches(def, filters) then
			table.insert(ids, id)
		end
	end
	local sort = filters.sort
	local function key(id: string): number
		local h = owned[id]
		if sort == "Class" then
			return -(CLASS_ORDER[heroes[id].class] or #UnitFilter.CLASSES + 1)
		elseif sort == "Level" then
			return if h then h.level or 1 else 0
		elseif sort == "Power" then
			return if h then h.power or Rules.power(id, h) else 0
		end
		return 0
	end
	table.sort(ids, function(a, b)
		local pa, pb = party[a] == true, party[b] == true
		if pa ~= pb then
			return pa
		end
		local fa, fb = pinned[a] == true, pinned[b] == true
		if fa ~= fb and not pa then -- the party keeps its own order
			return fa
		end
		local ka, kb = key(a), key(b)
		if ka ~= kb then
			return ka > kb
		end
		local x, y = Config.RarityRank[heroes[a].rarity] or 0, Config.RarityRank[heroes[b].rarity] or 0
		if x ~= y then
			return x > y
		end
		return a < b
	end)
	return ids
end

return UnitFilter
