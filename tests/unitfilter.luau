-- Checks for src/shared/Progression/UnitFilter.luau, the Units page filters (Update 1). Run: lune run tests/lune/rules
local UnitFilter = require("../src/shared/Progression/UnitFilter")
local HeroData = require("../src/shared/Combat/HeroData")
local Config = require("../src/shared/Progression/Config")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Cycling: every list starts at "All" and wraps back to it
for _, list in { UnitFilter.ROWS, UnitFilter.ROLES, UnitFilter.RARITIES } do
	check("starts at All", list[1] == "All")
	local seen, value = {}, "All"
	for _ = 1, #list do
		value = UnitFilter.next(list, value)
		seen[value] = true
	end
	check("wraps to All", value == "All")
	for _, v in list do
		check("cycle reaches " .. v, seen[v] == true)
	end
end
check("unknown value starts over", UnitFilter.next(UnitFilter.ROLES, "Wizard") == "All")

-- Every hero's class and rarity is one the filters can pick
local roles, rarities = {}, {}
for _, r in UnitFilter.ROLES do
	roles[r] = true
end
for _, r in UnitFilter.RARITIES do
	rarities[r] = true
	if r ~= "All" then
		check("rarity has a rank " .. r, Config.RarityRank[r] ~= nil)
	end
end
for rarity in Config.RarityRank do
	check("filter offers " .. rarity, rarities[rarity] == true)
end
for id, def in HeroData do
	if def.class then
		check("role filter covers " .. id, roles[def.class] == true)
		check("rarity filter covers " .. id, rarities[def.rarity] == true)
	end
end

-- Matching
local front = { row = "Front", class = "Tank", rarity = "Rare", rowBuff = { Front = {} } }
local both = { row = "Back", class = "Support", rarity = "Epic", rowBuff = { Front = {}, Back = {} } }
local f = UnitFilter.fresh()
check("fresh shows all", UnitFilter.matches(front, f) and UnitFilter.matches(both, f))
check("row", UnitFilter.matches(front, { row = "Front", role = "All", rarity = "All" })
	and not UnitFilter.matches(front, { row = "Back", role = "All", rarity = "All" }))
check("both rows count for each", UnitFilter.matches(both, { row = "Front", role = "All", rarity = "All" })
	and UnitFilter.matches(both, { row = "Back", role = "All", rarity = "All" }))
check("role", UnitFilter.matches(front, { row = "All", role = "Tank", rarity = "All" })
	and not UnitFilter.matches(front, { row = "All", role = "Healer", rarity = "All" }))
check("rarity", UnitFilter.matches(front, { row = "All", role = "All", rarity = "Rare" })
	and not UnitFilter.matches(front, { row = "All", role = "All", rarity = "Epic" }))
check("filters stack", not UnitFilter.matches(both, { row = "Back", role = "Support", rarity = "Rare" })
	and UnitFilter.matches(both, { row = "Back", role = "Support", rarity = "Epic" }))
check("no class fails a role filter", not UnitFilter.matches({ row = "Front", rarity = "Rare" }, { row = "All", role = "Tank", rarity = "All" }))

-- The list: owned only unless it is the index, rarest first, then by id
local heroes = {
	A = { row = "Front", class = "Tank", rarity = "Common" },
	B = { row = "Back", class = "DPS", rarity = "Legendary" },
	C = { row = "Back", class = "DPS", rarity = "Common" },
	D = { row = "Front", class = "Healer", rarity = "Epic" },
}
local owned = { A = true, B = true, C = true }
local ids = UnitFilter.list(heroes, owned, false, UnitFilter.fresh())
check("owned only", #ids == 3 and table.concat(ids, ",") == "B,A,C")
check("index shows all", table.concat(UnitFilter.list(heroes, owned, true, UnitFilter.fresh()), ",") == "B,D,A,C")
check("role list", table.concat(UnitFilter.list(heroes, owned, true, { row = "All", role = "DPS", rarity = "All" }), ",") == "B,C")
check("rarity list", table.concat(UnitFilter.list(heroes, owned, true, { row = "All", role = "All", rarity = "Common" }), ",") == "A,C")
check("empty list", #UnitFilter.list(heroes, owned, false, { row = "All", role = "Healer", rarity = "All" }) == 0)
-- Same result as the real roster with no filters: every hero once
local count = 0
for _ in HeroData do
	count += 1
end
check("real index", #UnitFilter.list(HeroData, {}, true, UnitFilter.fresh()) == count)

-- Button text
check("caption idle", UnitFilter.caption("role", "All") == "Role" and UnitFilter.caption("rarity", "All") == "Rarity")
check("caption picked", UnitFilter.caption("role", "Tank") == "Tank" and UnitFilter.caption("rarity", "Epic") == "Epic")

if fails > 0 then
	error(fails .. " unit filter checks failed")
end
print("unit filters: all checks passed")
