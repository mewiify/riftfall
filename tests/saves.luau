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

-- Teams: a server that doesn't know a hero takes it out of the team, and the next server that does puts it back.
do
	local function teamsOf(save: any): any
		return { team = save.team, towerTeam = save.towerTeam }
	end
	local save: any = { team = { Front = { "Guard" }, Back = { "Newbie", "Stoker" } }, towerTeam = { Front = { "Newbie" }, Back = {} } }
	local older = { Guard = true, Stoker = true }
	local newer = { Guard = true, Stoker = true, Newbie = true }
	SaveMigrations.keepTeams(save, teamsOf(save), older)
	assert(table.concat(save.team.Back, " ") == "Stoker" and #save.towerTeam.Front == 0, "an unknown hero leaves the teams")
	SaveMigrations.keepTeams(save, teamsOf(save), older) -- a second older server changes nothing
	assert(save.heldTeams.team ~= nil and save.heldTeams.towerTeam ~= nil)
	save.towerTeam.Front = { "Stoker" } -- the player picks a new Tower team there
	SaveMigrations.keepTeams(save, teamsOf(save), newer)
	assert(table.concat(save.team.Back, " ") == "Newbie Stoker", "the hero is back in its own place")
	assert(table.concat(save.towerTeam.Front, " ") == "Stoker", "a team changed since is the player's own")
	assert(next(save.heldTeams) == nil, "nothing stays held")

	-- A campaign team emptied and filled again by the game still comes back.
	save.team = { Front = { "Newbie" }, Back = {} }
	SaveMigrations.keepTeams(save, teamsOf(save), older)
	save.team = { Front = { "Guard" }, Back = {} }
	SaveMigrations.replacedTeam(save, "team", save.team)
	SaveMigrations.keepTeams(save, teamsOf(save), newer)
	assert(table.concat(save.team.Front, " ") == "Newbie", "the player's own team replaces the filled one")
end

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

-- Every old version migrates to a valid current save, with every hero kept. Saves from before version numbers
-- (no `version` at all) and every version from 0 up to CURRENT go through the same load steps as PlayerData
-- (version steps, then keepHeroes with the real HeroData). A new step in STEPS is checked here automatically.
local HeroData = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("HeroData"))
local realIds = {}
for id in HeroData do
	table.insert(realIds, id)
end
table.sort(realIds)
assert(#realIds >= 2, "HeroData should list heroes")

-- An old save as early servers wrote it: only the first entries, some real heroes with progress and one hero
-- that is no longer in the game. version = nil means a save from before version numbers.
local function oldSave(version: number?): any
	local save: any = {
		gold = 1234,
		gems = 56,
		cores = 7,
		xp = 890,
		stage = 12,
		campaignDone = false,
		team = { Front = { realIds[1] }, Back = { realIds[2] } },
		heroes = {
			[realIds[1]] = hero(20, 4),
			[realIds[2]] = hero(8, 2),
			GoneHero = hero(15, 3),
		},
	}
	save.version = version
	return save
end

local function loadSteps(save: any): string
	local result = SaveMigrations.run(save)
	SaveMigrations.keepHeroes(save, HeroData)
	return result
end

local versions: { any } = { "none" }
for version = 0, SaveMigrations.CURRENT do
	table.insert(versions, version)
end
for _, from in versions do
	local version = if from == "none" then nil else from
	local save = oldSave(version)
	local result = loadSteps(save)
	local label = "a save from version " .. tostring(from)
	assert(result == (if version == SaveMigrations.CURRENT then "current" else "updated"), label .. " gave " .. result)
	assert(save.version == SaveMigrations.CURRENT, label .. " should reach the current version")
	assert(type(save.heroes) == "table" and type(save.retiredHeroes) == "table", label .. " lost its hero lists")
	for _, id in { realIds[1], realIds[2] } do
		assert(save.heroes[id] ~= nil, label .. " lost " .. id)
	end
	assert(save.heroes[realIds[1]].level == 20 and save.heroes[realIds[1]].stars == 4, label .. " changed hero progress")
	assert(save.heroes[realIds[2]].level == 8 and save.heroes[realIds[2]].dupes == 2, label .. " changed hero progress")
	assert(save.heroes.GoneHero == nil and save.retiredHeroes.GoneHero.level == 15, label .. " should keep a hero that left the game")
	local count = 0
	for _ in save.heroes do
		count += 1
	end
	for _ in save.retiredHeroes do
		count += 1
	end
	assert(count == 3, label .. " should still have all 3 heroes, has " .. count)
	assert(save.gold == 1234 and save.gems == 56 and save.xp == 890 and save.stage == 12, label .. " changed progress")
	-- Loading it again changes nothing.
	assert(loadSteps(save) == "current" and save.version == SaveMigrations.CURRENT and save.heroes[realIds[1]].level == 20)
end

print("Save checks passed")
