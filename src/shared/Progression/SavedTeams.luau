--!strict
-- Three saved teams per mode for Rift Pass owners (Earl, 2026-12-22); everyone else keeps one.
-- The team a mode fights with stays where it always was (data.team, data.towerTeam, ...), so battles never look in
-- here. This only holds the teams that are put away, and which of the three is out. No Roblox services in here.

local Rules = require(script.Parent.Rules)

local SavedTeams = {}

SavedTeams.COUNT = 3

-- Per mode's save key: on = which team is out (1 to COUNT); away = the others, by number as text ("2").
export type Shelf = { on: number, away: { [string]: Rules.Layout } }
export type Save = { [string]: Shelf }

local function copy(team: Rules.Layout): Rules.Layout
	return { Front = table.clone(team.Front), Back = table.clone(team.Back) }
end

-- Which of the mode's teams is out now.
function SavedTeams.active(save: Save, key: string): number
	local shelf = save[key]
	return if shelf then shelf.on else 1
end

-- A team number the client may ask for.
function SavedTeams.valid(n: any): boolean
	return type(n) == "number" and n % 1 == 0 and n >= 1 and n <= SavedTeams.COUNT
end

-- The team that comes out for number n. current = the team the mode fights with now. A number that was never used,
-- or whose heroes are no longer all there, starts as a copy of it, so switching never leaves the mode without a team.
function SavedTeams.peek(save: Save, key: string, n: number, current: Rules.Layout, fits: (any) -> boolean): Rules.Layout
	local shelf = save[key]
	local team = if shelf then shelf.away[tostring(n)] else nil
	return copy(if team and fits(team) then team else current)
end

-- Puts `out` (the mode's own save entry) away and marks n as the team that is out. The caller stores the new team.
function SavedTeams.switch(save: Save, key: string, n: number, out: Rules.Layout)
	local shelf = save[key]
	if not shelf then
		shelf = { on = 1, away = {} }
		save[key] = shelf
	end
	shelf.away[tostring(shelf.on)] = copy(out)
	shelf.away[tostring(n)] = nil
	shelf.on = n
end

-- Every row of every team that is put away, for upkeep when a hero leaves the game.
function SavedTeams.rows(save: Save): { { string } }
	local rows = {}
	for _, shelf in save do
		for _, team in shelf.away do
			table.insert(rows, team.Front)
			table.insert(rows, team.Back)
		end
	end
	return rows
end

return SavedTeams
