-- Checks for src/shared/Progression/SavedTeams.luau (three saved teams per mode, Earl 2026-12-22).
-- Run: lune run tests/lune/rules
local SavedTeams = require("../src/shared/Progression/SavedTeams")

local function T(front: string, back: string?): any
	return { Front = { front }, Back = if back then { back } else {} }
end
local function fits(): boolean
	return true
end

for _, n in { 1, 2, 3 } do
	assert(SavedTeams.valid(n), n)
end
for _, n in { 0, 4, 1.5, -1, 0 / 0, math.huge, "2", {} } :: { any } do
	assert(not SavedTeams.valid(n), `{n} is not a team number`)
end

local save: any = {}
local data: any = { team = T("Guard", "Stoker"), towerTeam = T("Brawler") }
local function use(key: string, n: number, ok: ((any) -> boolean)?)
	local team = SavedTeams.peek(save, key, n, data[key], ok or fits)
	SavedTeams.switch(save, key, n, data[key])
	data[key] = team
end

assert(SavedTeams.active(save, "team") == 1, "everyone starts on team 1")
use("team", 2)
assert(SavedTeams.active(save, "team") == 2 and data.team.Front[1] == "Guard", "a new team starts as a copy")
data.team = T("Mason")
assert(save.team.away["1"].Front[1] == "Guard", "editing team 2 leaves team 1 alone")
use("team", 1)
assert(data.team.Front[1] == "Guard" and data.team.Back[1] == "Stoker", "team 1 comes back whole")
use("team", 3)
use("team", 2)
assert(data.team.Front[1] == "Mason", "team 2 comes back after a visit to team 3")
assert(SavedTeams.active(save, "towerTeam") == 1 and data.towerTeam.Front[1] == "Brawler", "modes do not share teams")

-- The team in use is never also kept in `away`, where it would go stale.
for key, shelf in save do
	assert(shelf.away[tostring(shelf.on)] == nil, key)
end

-- A team emptied on purpose stays empty; one that no longer fits gives way to the team in use.
data.team = { Front = {}, Back = {} }
use("team", 1)
use("team", 2)
assert(#data.team.Front == 0, "an emptied team stays empty")
use("team", 1, function()
	return false
end)
assert(#data.team.Front == 0, "a team that no longer fits is replaced by a copy of the current one")

-- Upkeep reaches the teams that are put away.
save = { team = { on = 1, away = { ["2"] = T("Gone", "Stoker") } } }
for _, row in SavedTeams.rows(save) do
	for i = #row, 1, -1 do
		if row[i] == "Gone" then
			table.remove(row, i)
		end
	end
end
assert(#save.team.away["2"].Front == 0 and #save.team.away["2"].Back == 1, "rows are the saved tables themselves")
print("Saved teams checks passed")
