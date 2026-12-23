--!strict
-- The Daily Challenge on the Units page: today's pool as heroes the page can draw, and whether the team can fight.
-- The server checks the real pick again (server/DailyChallenge.validPick).

local Rules = require(script.Parent.Rules)

local ChallengeTeam = {}

ChallengeTeam.POWER = 3 -- must match server/DailyChallenge.POWER (tests/challenge.luau checks)
ChallengeTeam.SIZE = Rules.MAX_FRONT + Rules.MAX_BACK

-- Every pool hero at the challenge's power, whether the player owns it or not. Never the player's own hero data.
function ChallengeTeam.heroes(pool: { string }): { [string]: any }
	local heroes = {}
	for _, id in pool do
		local hero: any = Rules.newHero()
		hero.id, hero.mult = id, ChallengeTeam.POWER
		hero.power = Rules.power(id, hero) * ChallengeTeam.POWER
		heroes[id] = hero
	end
	return heroes
end

function ChallengeTeam.ready(team: Rules.Layout): boolean
	return #team.Front == Rules.MAX_FRONT and #team.Back == Rules.MAX_BACK
end

return ChallengeTeam
