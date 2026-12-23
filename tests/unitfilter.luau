-- Checks for src/shared/Progression/UnitFilter.luau, the Units page filter and sort popup (Update 1).
-- Run: lune run tests/lune/rules
local UnitFilter = require("../src/shared/Progression/UnitFilter")
local HeroData = require("../src/shared/Combat/HeroData")
local Config = require("../src/shared/Progression/Config")
local Rules = require("../src/shared/Progression/Rules")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

local function F(t: { [string]: any }?): any
	local f = UnitFilter.fresh()
	for k, v in t or {} do
		f[k] = v
	end
	return f
end
local function join(ids: { string }): string
	return table.concat(ids, ",")
end

-- Every hero's class and rarity is one the popup offers, and every rarity has a rank
local classes, rarities = {}, {}
for _, c in UnitFilter.CLASSES do
	classes[c] = true
end
for _, r in UnitFilter.RARITIES do
	rarities[r] = true
	check("rarity has a rank " .. r, Config.RarityRank[r] ~= nil)
end
for rarity in Config.RarityRank do
	check("filter offers " .. rarity, rarities[rarity] == true)
end
for id, def in HeroData do
	if def.class then
		check("class filter covers " .. id, classes[def.class] == true)
		check("rarity filter covers " .. id, rarities[def.rarity] == true)
	end
end
check("row tabs start at All", UnitFilter.ROWS[1] == "All")
check("sorts offered", join(UnitFilter.SORTS) == "Rarity,Power,Class,Level")

-- Fresh state, and the sort carrying over
check("fresh sorts by rarity", UnitFilter.fresh().sort == "Rarity")
check("sort carries over", UnitFilter.fresh("Power").sort == "Power")
check("unknown sort falls back", UnitFilter.fresh("Wizard").sort == "Rarity")

-- Toggling, counting, the button text and clearing
local f = UnitFilter.fresh()
check("caption idle", UnitFilter.caption(f) == "Filter" and UnitFilter.count(f) == 0)
UnitFilter.toggle(f.classes, "Tank")
UnitFilter.toggle(f.rarities, "Epic")
check("caption with two", UnitFilter.caption(f) == "Filter (2)")
UnitFilter.toggle(f.classes, "Tank")
check("toggle off", f.classes.Tank == nil and UnitFilter.count(f) == 1)
f.row = "Back"
f.sort = "Level"
UnitFilter.clear(f)
check("clear empties classes and rarities", UnitFilter.count(f) == 0)
check("clear keeps row and sort", f.row == "Back" and f.sort == "Level")

-- Matching
local front = { row = "Front", class = "Tank", rarity = "Rare", rowBuff = { Front = {} } }
local both = { row = "Back", class = "Support", rarity = "Epic", rowBuff = { Front = {}, Back = {} } }
check("fresh shows all", UnitFilter.matches(front, F()) and UnitFilter.matches(both, F()))
check("row", UnitFilter.matches(front, F({ row = "Front" })) and not UnitFilter.matches(front, F({ row = "Back" })))
check("both rows count for each", UnitFilter.matches(both, F({ row = "Front" })) and UnitFilter.matches(both, F({ row = "Back" })))
check("class", UnitFilter.matches(front, F({ classes = { Tank = true } })) and not UnitFilter.matches(front, F({ classes = { Healer = true } })))
check("several classes", UnitFilter.matches(front, F({ classes = { Healer = true, Tank = true } })))
check("rarity", UnitFilter.matches(front, F({ rarities = { Rare = true } })) and not UnitFilter.matches(front, F({ rarities = { Epic = true } })))
check("several rarities", UnitFilter.matches(both, F({ rarities = { Rare = true, Epic = true } })))
check("filters stack", not UnitFilter.matches(both, F({ row = "Back", classes = { Support = true }, rarities = { Rare = true } }))
	and UnitFilter.matches(both, F({ row = "Back", classes = { Support = true }, rarities = { Epic = true } })))
check("no class fails a class filter", not UnitFilter.matches({ row = "Front", rarity = "Rare" }, F({ classes = { Tank = true } })))

-- The list
local heroes = {
	A = { row = "Front", class = "Tank", rarity = "Common" },
	B = { row = "Back", class = "DPS", rarity = "Legendary" },
	C = { row = "Back", class = "DPS", rarity = "Common" },
	D = { row = "Front", class = "Healer", rarity = "Epic" },
	E = { row = "Back", class = "Support", rarity = "Rare" },
}
local owned = {
	A = { level = 30, stars = 2, power = 900 },
	B = { level = 5, stars = 1, power = 1200 },
	C = { level = 12, stars = 3, power = 400 },
	E = { level = 12, stars = 1, power = 700 },
}
check("owned only, rarest first", join(UnitFilter.list(heroes, owned, false, F())) == "B,E,A,C")
check("index shows all", join(UnitFilter.list(heroes, owned, true, F())) == "B,D,E,A,C")
check("class list", join(UnitFilter.list(heroes, owned, true, F({ classes = { DPS = true } }))) == "B,C")
check("rarity list", join(UnitFilter.list(heroes, owned, true, F({ rarities = { Common = true } }))) == "A,C")
check("empty list", #UnitFilter.list(heroes, owned, false, F({ classes = { Healer = true } })) == 0)

-- Sorting
check("sort by power", join(UnitFilter.list(heroes, owned, false, F({ sort = "Power" }))) == "B,A,E,C")
check("sort by level, ties rarest first", join(UnitFilter.list(heroes, owned, false, F({ sort = "Level" }))) == "A,E,C,B")
check("sort by class", join(UnitFilter.list(heroes, owned, true, F({ sort = "Class" }))) == "A,B,C,E,D")
check("unowned last by power", join(UnitFilter.list(heroes, owned, true, F({ sort = "Power" }))) == "B,A,E,C,D")
-- Power falls back to Rules.power when the record has no number
local plain = { A = Rules.newHero(), B = Rules.newHero() }
plain.B.level = 40
check("power from Rules", Rules.power("B", plain.B) > Rules.power("A", plain.A)
	and join(UnitFilter.list(heroes, plain, false, F({ sort = "Power" }))) == "B,A")

-- Equipped heroes come first, in the chosen order, then the rest
local party = UnitFilter.equipped({ Front = { "C" }, Back = { "A" } })
check("equipped set", party.A == true and party.C == true and party.B == nil)
check("equipped first", join(UnitFilter.list(heroes, owned, false, F(), party)) == "A,C,B,E")
check("equipped first by power", join(UnitFilter.list(heroes, owned, false, F({ sort = "Power" }), party)) == "A,C,B,E")
check("equipped first by level", join(UnitFilter.list(heroes, owned, false, F({ sort = "Level" }), party)) == "A,C,E,B")
check("equipped hidden by a filter stays hidden", join(UnitFilter.list(heroes, owned, false, F({ classes = { DPS = true } }), party)) == "C,B")
-- Favorites sit under the party and above the rest, each part still sorted
check("favorites first", join(UnitFilter.list(heroes, owned, false, F(), nil, { E = true })):sub(1, 1) == "E")
check("party, then favorites", join(UnitFilter.list(heroes, owned, false, F(), party, { E = true })) == "A,C,E,B")
check("a favorite in the party stays in party order", join(UnitFilter.list(heroes, owned, false, F(), party, { C = true })) == "A,C,B,E")
check("no party", next(UnitFilter.equipped(nil)) == nil and next(UnitFilter.equipped({ Front = {}, Back = {} })) == nil)

-- Same result as the real roster with no filters: every hero once
local count = 0
for _ in HeroData do
	count += 1
end
for _, sort in UnitFilter.SORTS do
	check("real index " .. sort, #UnitFilter.list(HeroData, {}, true, F({ sort = sort })) == count)
end

if fails > 0 then
	error(fails .. " unit filter checks failed")
end
print("unit filters: all checks passed")
