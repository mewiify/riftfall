--!strict
-- Duo Tower: two players climb together, 5 heroes each against bigger enemy groups (D-050, D-051).
-- Approved 2026-12-17: own floors with 6-8 enemies in three rows, real hero levels (no equalized stats),
-- the same hero may be on both teams, both players get the full first-clear reward.
-- It reuses the solo Tower's floor rules and boss rhythm. All numbers are placeholders to tune in playtests.

local Tower = require(script.Parent.Tower)

local DuoTower = {}

DuoTower.UNLOCK_STAGE = Tower.UNLOCK_STAGE -- placeholder: opens with the solo Tower
DuoTower.TURN_SECONDS = 10 -- time to pick an ability before auto picks (approved)
DuoTower.REWARD_MULT = 1.25 -- "a bit more than the solo Tower" (placeholder number)
DuoTower.SCALE_MULT = 1.5 -- enemies are tougher than in the solo Tower (placeholder; sim: pairs then climb about as far as solo players)
DuoTower.SEASON_DAYS = 28 -- the leaderboard resets every 4 weeks (approved)
-- Season 1 starts at launch. Until then (nil) everything is "preseason" (season 0): the board works,
-- but it never ends and earns no capsules, so testers can't take the exclusive unit.
DuoTower.SEASON_START = nil :: number? -- set to the launch time (os.time) when the game goes live
DuoTower.CAPSULE_RANKS = 50 -- ranks 1-50 of a season each earn a mystery capsule (Earl, 2026-12-17)
DuoTower.CAPSULE_LOOKBACK = 2 -- finished seasons checked for a capsule when a player joins

export type Layout = { Front: { string }, Mid: { string }, Back: { string } }
export type Floor = {
	name: string,
	enemies: Layout,
	scale: number,
	hpScale: number,
	rules: { Tower.Rule },
	boss: boolean,
	rewards: Tower.Rewards,
}

-- 6 to 8 enemies in three rows. Early floors use the chapter 1 enemies only.
local GROUPS: { Layout } = {
	{ Front = { "Grunt", "Grunt" }, Mid = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Brute", "Grunt" }, Mid = { "Grunt", "Grunt" }, Back = { "Slinger", "Slinger", "Slinger" } },
	{ Front = { "Brute", "Brute" }, Mid = { "Grunt", "Grunt" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Grunt", "Grunt", "Grunt" }, Mid = { "Brute", "Brute" }, Back = { "Slinger", "Slinger", "Slinger" } },
}
local LATE_FROM = 11
local LATE_GROUPS: { Layout } = {
	{ Front = { "Shieldbearer", "Brute" }, Mid = { "Grunt", "Lurker" }, Back = { "Slinger", "Mender" } },
	{ Front = { "Brute", "Brute" }, Mid = { "Lurker", "Grunt" }, Back = { "Spitter", "Slinger", "Slinger" } },
	{ Front = { "Shieldbearer", "Grunt" }, Mid = { "Brute", "Brute" }, Back = { "Spitter", "Mender" } },
	{ Front = { "Lurker", "Lurker" }, Mid = { "Grunt", "Brute" }, Back = { "Slinger", "Slinger", "Mender" } },
	{ Front = { "Shieldbearer", "Shieldbearer" }, Mid = { "Brute", "Lurker" }, Back = { "Spitter", "Spitter", "Slinger", "Mender" } },
	{ Front = { "Brute", "Grunt", "Brute" }, Mid = { "Lurker", "Lurker" }, Back = { "Slinger", "Spitter", "Mender" } },
}
-- Boss floors: the boss plus 5 guards.
local BOSS_GROUPS: { Layout } = {
	{ Front = { "Boss", "Grunt" }, Mid = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Boss", "Shieldbearer" }, Mid = { "Lurker", "Brute" }, Back = { "Slinger", "Mender" } },
	{ Front = { "Boss", "Brute" }, Mid = { "Shieldbearer", "Lurker" }, Back = { "Spitter", "Mender" } },
}

local function groupFor(n: number): Layout
	if n % Tower.BOSS_EVERY == 0 then
		return BOSS_GROUPS[(n // Tower.BOSS_EVERY - 1) % #BOSS_GROUPS + 1]
	elseif n >= LATE_FROM then
		return LATE_GROUPS[(n - LATE_FROM) % #LATE_GROUPS + 1]
	end
	return GROUPS[(n - 1) % #GROUPS + 1]
end

function DuoTower.floor(n: number): Floor
	local solo = Tower.floor(n)
	local r = solo.rewards
	return {
		name = "Duo Floor " .. n,
		enemies = groupFor(n),
		scale = solo.scale * DuoTower.SCALE_MULT,
		hpScale = solo.hpScale * DuoTower.SCALE_MULT,
		rules = solo.rules,
		boss = solo.boss,
		rewards = {
			gold = math.floor(r.gold * DuoTower.REWARD_MULT),
			gems = math.floor(r.gems * DuoTower.REWARD_MULT),
			xp = r.xp,
			cores = math.ceil(r.cores * DuoTower.REWARD_MULT),
		},
	}
end

-- Humble and Sealed limit each player's own team, as in the solo Tower.
function DuoTower.teamProblem(floor: Floor, team: Tower.Layout): string?
	return Tower.teamProblem(floor :: any, team)
end

-- The pair always fights the next floor the one further behind has not cleared, so both climb.
function DuoTower.nextFloor(bestA: number, bestB: number): number
	return math.min(bestA, bestB) + 1
end

function DuoTower.unlocked(stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > DuoTower.UNLOCK_STAGE
end

-- Season number for a time (os.time()). Season 1 starts at SEASON_START.
function DuoTower.season(now: number): number
	local start = DuoTower.SEASON_START
	if not start or now < start then
		return 0
	end
	return (now - start) // (DuoTower.SEASON_DAYS * 86400) + 1
end

-- Seconds until the current season ends, or nil in preseason (it does not end).
function DuoTower.secondsLeft(now: number): number?
	local start = DuoTower.SEASON_START
	local season = DuoTower.season(now)
	if not start or season == 0 then
		return nil
	end
	return start + season * DuoTower.SEASON_DAYS * 86400 - now
end

-- Leaderboard score: higher floor first, then fewer rounds on it (approved tie-break).
-- Rounds are capped at 999, far beyond the 60-round limit.
function DuoTower.score(floor: number, rounds: number): number
	return floor * 1000 + (999 - math.clamp(rounds, 0, 999))
end

function DuoTower.unscore(score: number): (number, number)
	return score // 1000, 999 - score % 1000
end

return DuoTower
