--!strict
-- Weekly rule challenge: one fight a week with two Tower rules. Score = fewest rounds to win.
-- Earl approved the feature 2026-12-17 ("create all of them"); the shape below is Claude's recommended
-- pick, used as a placeholder until Earl confirms it (option A: one fight, 2 rules, fewest rounds,
-- top-50 board plus friends, gems for clearing with more for the top 50% and 10%, a frame for the top 50).
-- Every number is a placeholder.

local Tower = require(script.Parent.Tower)

local WeeklyChallenge = {}

WeeklyChallenge.EPOCH = 1797206400 -- Monday 2026-12-14 00:00 UTC; weeks start Monday 00:00 UTC
WeeklyChallenge.WEEK_SECONDS = 7 * 86400
WeeklyChallenge.UNLOCK_STAGE = Tower.UNLOCK_STAGE -- placeholder: opens with the Tower
WeeklyChallenge.SCALE = 2.2 -- enemy strength; about a Tower floor 20, hard but fair for a mid team
WeeklyChallenge.BOARD_SIZE = 50
WeeklyChallenge.MAX_ROUNDS = 999

-- Rewards, paid once when the week is over (placeholders).
WeeklyChallenge.CLEAR_GEMS = 250 -- everyone who wins once
WeeklyChallenge.TOP_HALF_GEMS = 250 -- extra for the better half of the players who won
WeeklyChallenge.TOP_TENTH_GEMS = 500 -- extra for the best 10%
WeeklyChallenge.FRAME = "WeeklyTop50" -- profile frame for ranks 1 to 50

export type Week = {
	week: number,
	name: string,
	enemies: Tower.Layout,
	scale: number,
	hpScale: number,
	rules: { Tower.Rule },
	boss: boolean,
}

-- Rules that never share a fight (same list as the Tower's). "Proof" and "Sealed" are left out of the
-- weekly pool: Proof needs its rotating variant, Sealed is a late-Tower rule.
local CONFLICTS = {
	{ "Humble", "Sealed" },
	{ "HalfHealing", "Regrowth" },
	{ "Shielded", "GuardedBack" },
	{ "Enrage", "LastStand" },
	{ "Flipped", "Exposed" },
}
local SKIP = { Proof = true, Sealed = true }

local function conflict(a: string, b: string): boolean
	for _, pair in CONFLICTS do
		if (pair[1] == a and pair[2] == b) or (pair[1] == b and pair[2] == a) then
			return true
		end
	end
	return false
end

local POOL: { Tower.Rule } = {}
for _, rule in Tower.RULES do
	if not SKIP[rule.id] then
		table.insert(POOL, rule)
	end
end

-- Every allowed pair, in a fixed shuffled order so weeks feel varied but are the same for everyone.
local PAIRS: { { Tower.Rule } } = {}
for i = 1, #POOL do
	for j = i + 1, #POOL do
		if not conflict(POOL[i].id, POOL[j].id) then
			table.insert(PAIRS, { POOL[i], POOL[j] })
		end
	end
end
do
	local rng = Random.new(1214)
	for i = #PAIRS, 2, -1 do
		local j = rng:NextInteger(1, i)
		PAIRS[i], PAIRS[j] = PAIRS[j], PAIRS[i]
	end
end

-- Week number for a time (os.time()). Week 1 started at EPOCH.
function WeeklyChallenge.weekOf(now: number): number
	return math.max(1, (now - WeeklyChallenge.EPOCH) // WeeklyChallenge.WEEK_SECONDS + 1)
end

function WeeklyChallenge.secondsLeft(now: number): number
	local week = WeeklyChallenge.weekOf(now)
	return WeeklyChallenge.EPOCH + week * WeeklyChallenge.WEEK_SECONDS - now
end

function WeeklyChallenge.unlocked(stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > WeeklyChallenge.UNLOCK_STAGE
end

-- The fight for a week. Enemies come from the Tower's late groups; every 4th week is a boss fight.
function WeeklyChallenge.week(week: number): Week
	local pair = PAIRS[(week - 1) % #PAIRS + 1]
	local boss = week % 4 == 0
	-- Tower floors 11-19 use the late groups; boss weeks borrow a Tower boss floor's group.
	local towerFloor = if boss then (week // 4 - 1) % 5 * 10 + 10 else 11 + (week - 1) % 9
	local scale = WeeklyChallenge.SCALE
	if boss then
		scale *= 0.55 -- the boss enemy is already much tougher, same as the Tower
	end
	return {
		week = week,
		name = "Weekly Challenge " .. week,
		enemies = Tower.floor(towerFloor).enemies,
		scale = scale,
		hpScale = scale,
		rules = { pair[1], pair[2] },
		boss = boss,
	}
end

function WeeklyChallenge.teamProblem(week: Week, team: Tower.Layout): string?
	return Tower.teamProblem(week :: any, team)
end

-- Leaderboard score: higher is better. Only wins are recorded.
function WeeklyChallenge.score(rounds: number): number
	return WeeklyChallenge.MAX_ROUNDS - math.clamp(rounds, 0, WeeklyChallenge.MAX_ROUNDS)
end

function WeeklyChallenge.unscore(score: number): number
	return WeeklyChallenge.MAX_ROUNDS - score
end

-- Gems (and frame) for a finished week. rank = place among the `total` players who won (1 = best).
function WeeklyChallenge.reward(rank: number, total: number): (number, string?)
	if rank < 1 or total < 1 then
		return 0, nil
	end
	local gems = WeeklyChallenge.CLEAR_GEMS
	if rank <= math.ceil(total * 0.5) then
		gems += WeeklyChallenge.TOP_HALF_GEMS
	end
	if rank <= math.ceil(total * 0.1) then
		gems += WeeklyChallenge.TOP_TENTH_GEMS
	end
	local frame = if rank <= WeeklyChallenge.BOARD_SIZE then WeeklyChallenge.FRAME else nil
	return gems, frame
end

return WeeklyChallenge
