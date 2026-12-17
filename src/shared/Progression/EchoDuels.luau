--!strict
-- Echo Duels: live PvP, planned for update 1 (D-047, D-052, D-068 to D-072).
-- Two players fight with their own heroes. Each picks moves for their own heroes on a 10 second timer,
-- then auto picks. Stats are equalized. Ranked matches are found across servers.
--
-- OFF until Earl, Gabr or Spencer turns it on for update 1. While off, the hub hides it and the
-- server refuses every Echo Duels action.
--
-- Still open (asked Earl 2026-12-17, not decided): how stats are equalized, which heroes are allowed,
-- how teams are picked, ranking and rewards. The values below follow Claude's suggestions and are
-- placeholders until he picks. The end rules below belong to Mechanics.

local EchoDuels = {}

EchoDuels.ENABLED = false -- the switch for update 1
EchoDuels.STUDIO_ENABLED = true -- lets the team test it in Studio while the switch is off

EchoDuels.TURN_SECONDS = 10 -- D-052: time to pick before auto picks
EchoDuels.MAX_TIMEOUTS = 3 -- turns in a row left to the timer before the player counts as away

-- Equalized stats (placeholder: every hero fights as level 1, 1 star, so only the team and
-- the choices matter). Both sides get the same multiplier, so the exact number only changes
-- how long fights take.
EchoDuels.EQUAL_MULT = 1

-- End rules (Earl approved 2026-12-17 via Mechanics: "Sudden death, then HP%"; numbers are placeholders).
-- From round 15 all damage rises by another 25% each round (added up: +25%, +50%, +75%...).
-- At round 30 the side with the higher share of health left wins; an exact tie is a draw.
-- Both teams down on the same turn is also a draw. PvE keeps its own 60-round rule.
EchoDuels.SUDDEN_DEATH_ROUND = 15
EchoDuels.SUDDEN_DEATH_STEP = 0.25
EchoDuels.ROUND_LIMIT = 30
EchoDuels.LIMIT_RULE = "health"

-- Matchmaking across servers (D-068 to D-072). Placeholder numbers.
EchoDuels.QUEUE_POLL = 2 -- seconds between looks at the shared queue
EchoDuels.QUEUE_ENTRY_TTL = 30 -- a queue entry not refreshed for this long is dropped
EchoDuels.MATCH_WAIT = 25 -- seconds the duel server waits for both players before calling it off

-- Unlock: the same point that opens Tower, so new players learn the game first (placeholder;
-- the server checks Tower.unlocked).

-- Team: the campaign team for now (placeholder). A saved Echo Duels team needs a new save entry,
-- which needs an OK from Earl, Gabr or Spencer.

-- Is the mode on in this server? Studio counts as on while STUDIO_ENABLED is true.
function EchoDuels.isOn(isStudio: boolean): boolean
	return EchoDuels.ENABLED or (isStudio and EchoDuels.STUDIO_ENABLED)
end

-- All heroes on both sides get the same multiplier.
function EchoDuels.mults(team: { Front: { string }, Back: { string } }): { [string]: number }
	local out = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			out[id] = EchoDuels.EQUAL_MULT
		end
	end
	return out
end

-- Why a team can't enter, or nil when it can. Needs at least one hero.
function EchoDuels.teamProblem(team: { Front: { string }, Back: { string } }?): string?
	if not team or #team.Front + #team.Back == 0 then
		return "Set up a team first."
	end
	return nil
end

return EchoDuels
