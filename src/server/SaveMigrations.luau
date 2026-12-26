--!strict
-- Save upkeep that runs each time a player's data loads (PlayerData). Pure functions with no Roblox calls,
-- so tests/saves.luau can check them without Studio.
--
-- Two jobs:
-- 1. Hero ids that are not in the game right now (renamed, removed, or a server running older code) move to
--    `retiredHeroes` instead of being deleted, with every level, star and dupe kept. When the id is back in the
--    game, the hero moves back to `heroes` on the next load. Gabr OK'd this change and the new save entries
--    `retiredHeroes` and `version` (2026-12-18). No existing save key changes.
-- 2. `version` says which upkeep steps a save has had. To change saved data later, add a step to STEPS and
--    raise CURRENT. Each step runs once per save, in order. A step must work on any save it can meet, old or new.

local SaveMigrations = {}

-- Steps by the version they bring a save to. Step 1 changes nothing: saves made before version numbers count
-- as version 0, and brand new saves start at 0 too, so both go through every step.
local STEPS: { [number]: (data: any) -> () } = {
	[1] = function(_data: any) end,
}

SaveMigrations.CURRENT = #STEPS

-- Brings a save up to CURRENT. Returns "updated", "current" or "newer". "newer" means the save was written by a
-- server with newer code (for example during an update); it is left exactly as it is so nothing is lost.
function SaveMigrations.run(data: any, steps: { [number]: (data: any) -> () }?): string
	local list = steps or STEPS
	local current = #list
	local version = if type(data.version) == "number" then data.version else 0
	if version > current then
		return "newer"
	end
	if version == current then
		data.version = current
		return "current"
	end
	for step = version + 1, current do
		list[step](data)
		data.version = step
	end
	return "updated"
end

-- Moves heroes whose id is not in `known` (HeroData) into data.retiredHeroes, and moves retired heroes whose id is
-- known again back into data.heroes. Nothing is ever deleted. Returns how many heroes moved each way.
function SaveMigrations.keepHeroes(data: any, known: { [string]: any }): (number, number)
	if type(data.retiredHeroes) ~= "table" then
		data.retiredHeroes = {}
	end
	local retired, restored = 0, 0
	for id, hero in table.clone(data.heroes) do
		if not known[id] then
			-- Other code looks every owned id up in HeroData, so an unknown id must leave `heroes`. If a copy is
			-- already retired under this id (should not happen), keep this one too under "id#2", "id#3", ...
			local key, n = id, 1
			while data.retiredHeroes[key] ~= nil do
				n += 1
				key = id .. "#" .. n
			end
			data.retiredHeroes[key] = hero
			data.heroes[id] = nil
			retired += 1
		end
	end
	for id, hero in table.clone(data.retiredHeroes) do
		if known[id] and data.heroes[id] == nil then
			data.heroes[id] = hero
			data.retiredHeroes[id] = nil
			restored += 1
		end
	end
	return retired, restored
end

type Layout = { Front: { string }, Back: { string } }
local function copyTeam(team: Layout): Layout
	return { Front = table.clone(team.Front), Back = table.clone(team.Back) }
end
local function sameRow(a: any, b: any): boolean
	return type(a) == "table" and type(b) == "table" and table.concat(a, ",") == table.concat(b, ",")
end

-- Takes heroes that are not in `known` out of every team, and remembers the full team in data.heldTeams. A later load
-- where they are all known again puts them back, unless the player changed that team in between. During an update a
-- player can land on a server with older code, which would otherwise drop a brand-new hero from their teams for good.
-- teams: every team in the save, by a name that stays the same. Changes the teams in place. Run after keepHeroes.
function SaveMigrations.keepTeams(data: any, teams: { [string]: Layout }, known: { [string]: any })
	local before = if type(data.heldTeams) == "table" then data.heldTeams else {}
	local held = {}
	for name, team in teams do
		local full = copyTeam(team)
		local old = before[name]
		if type(old) == "table" and sameRow(old.leftFront, team.Front) and sameRow(old.leftBack, team.Back) then
			full = { Front = table.clone(old.Front), Back = table.clone(old.Back) }
		end
		local missing = false
		local left: Layout = { Front = {}, Back = {} }
		for _, row in { "Front", "Back" } do
			for _, id in (full :: any)[row] do
				if known[id] then
					table.insert((left :: any)[row], id)
				else
					missing = true
				end
			end
		end
		team.Front, team.Back = left.Front, left.Back
		if missing then
			held[name] = { Front = full.Front, Back = full.Back, leftFront = table.clone(left.Front), leftBack = table.clone(left.Back) }
		end
	end
	data.heldTeams = held
end

-- The game itself replaced a team that keepTeams emptied: the held team still comes back later.
function SaveMigrations.replacedTeam(data: any, name: string, team: Layout)
	local entry = data.heldTeams[name]
	if entry then
		entry.leftFront, entry.leftBack = table.clone(team.Front), table.clone(team.Back)
	end
end

return SaveMigrations
