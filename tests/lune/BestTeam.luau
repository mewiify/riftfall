-- Plays one team at a fixed level and star count on a campaign stage or a Tower floor, on Auto.
-- Used by best.luau to check the endgame: can the best team win, and win with nobody falling?
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Tower = require(Shared.Progression.Tower)

local BestTeam = {}

-- where > 0: campaign stage number; where < 0: Tower floor -where.
function BestTeam.place(where: number)
	if where > 0 then
		return Campaign[where], {}
	end
	local floor = Tower.floor(-where)
	local ids = {}
	for _, rule in floor.rules do
		table.insert(ids, rule.id)
	end
	return floor, ids
end

-- Returns: won, heroes that fell.
function BestTeam.fight(team, where: number, level: number, stars: number, seed: number): (boolean, number)
	local stage, rules = BestTeam.place(where)
	if where < 0 and Tower.teamProblem(stage, team) then
		return false, 5
	end
	local mult, m = {}, Config.statMultiplier(level, stars)
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			mult[id] = m
		end
	end
	math.randomseed(seed)
	local b = BattleEngine.new(team, stage.enemies, {
		heroMult = mult,
		enemyScale = stage.scale,
		enemyHpScale = stage.hpScale,
		rules = rules,
		tieFirst = if seed % 2 == 0 then "P" else "E",
	})
	while true do
		local _, can = b:startTurn()
		if can then
			b:resolveAction(nil)
		end
		local result = b:endTurn()
		if result then
			local fell = 0
			for _, u in b.units do
				fell += if u.side == "P" and not u.alive then 1 else 0
			end
			return result == "win", fell
		end
	end
end

return BestTeam
