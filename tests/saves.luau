-- Checks save upkeep (src/server/SaveMigrations.luau): no hero is ever lost when it leaves the game, and the
-- version steps run once each, in order. An error means a rule broke.
-- Runs with the other rule tests: `lune run tests/lune/rules`.

local SaveMigrations = require(game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("SaveMigrations"))

local function hero(level: number, stars: number): any
	return { level = level, stars = stars, dupes = 2, goldSpent = 100, coresSpent = 5 }
end

-- A hero that leaves the game is kept whole in retiredHeroes, and the rest stay where they are.
local known = { Guard = true, Herbalist = true, Stoker = true }
local data: any = { heroes = { Guard = hero(5, 2), Frostbite = hero(30, 6) } }
local retired, restored = SaveMigrations.keepHeroes(data, known)
assert(retired == 1 and restored == 0)
assert(data.heroes.Frostbite == nil, "an unknown id must leave the owned list")
assert(data.retiredHeroes.Frostbite.level == 30 and data.retiredHeroes.Frostbite.stars == 6, "the retired hero keeps its progress")
assert(data.retiredHeroes.Frostbite.dupes == 2 and data.retiredHeroes.Frostbite.goldSpent == 100)
assert(data.heroes.Guard.level == 5, "known heroes are untouched")

-- Loading again with the same heroes in the game changes nothing.
retired, restored = SaveMigrations.keepHeroes(data, known)
assert(retired == 0 and restored == 0 and data.retiredHeroes.Frostbite ~= nil)

-- When the hero is back in the game, it comes back with its progress.
known.Frostbite = true
retired, restored = SaveMigrations.keepHeroes(data, known)
assert(retired == 0 and restored == 1)
assert(data.heroes.Frostbite.level == 30 and data.retiredHeroes.Frostbite == nil)

-- A save from before retiredHeroes existed still works.
local old: any = { heroes = { Gone = hero(1, 1) } }
SaveMigrations.keepHeroes(old, known)
assert(old.retiredHeroes.Gone ~= nil and old.heroes.Gone == nil)

-- If a copy is somehow already retired under the same id, neither copy is dropped.
local clash: any = { heroes = { Gone = hero(2, 1) }, retiredHeroes = { Gone = hero(9, 3) } }
SaveMigrations.keepHeroes(clash, known)
assert(clash.heroes.Gone == nil and clash.retiredHeroes.Gone.level == 9 and clash.retiredHeroes["Gone#2"].level == 2)

-- Version steps: a save with no version counts as 0, every step runs once, in order.
local ran = {}
local steps = {
	function(save: any) table.insert(ran, 1); save.a = true end,
	function(save: any) table.insert(ran, 2); save.b = save.a end,
}
local save: any = {}
assert(SaveMigrations.run(save, steps) == "updated")
assert(save.version == 2 and ran[1] == 1 and ran[2] == 2 and #ran == 2 and save.b == true)
assert(SaveMigrations.run(save, steps) == "current" and #ran == 2, "steps run once per save")

-- A save written by newer code is left exactly as it is.
local newer: any = { version = 9, keep = "me" }
assert(SaveMigrations.run(newer, steps) == "newer" and newer.version == 9 and newer.keep == "me" and #ran == 2)

-- Only the steps a save has not had yet run.
local halfway: any = { version = 1, a = true }
assert(SaveMigrations.run(halfway, steps) == "updated" and halfway.version == 2 and #ran == 3 and ran[3] == 2)

-- The real step list: brand new saves (version 0) reach the current version.
local fresh: any = { version = 0, heroes = {} }
SaveMigrations.run(fresh)
assert(fresh.version == SaveMigrations.CURRENT and SaveMigrations.CURRENT >= 1)

print("Save checks passed")
