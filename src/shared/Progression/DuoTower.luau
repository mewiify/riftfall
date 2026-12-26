--!strict
-- Duo Tower: two players climb together, 5 heroes each against bigger enemy groups (D-050, D-051).
-- Approved 2026-12-17: own floors with 6-8 enemies in three rows, real hero levels (no equalized stats),
-- the same hero may be on both teams, both players get the full first-clear reward.
-- It reuses the solo Tower's floor rules and boss rhythm. All numbers are placeholders to tune in playtests.
-- Earl, 2026-12-17 13:25Z: a pair climbs as high as it can each competitive season; floors can't be
-- replayed (you carry on from your best floor until the season ends); floor n pays 50 + 5 * (n - 1)
-- gems; harder floors bring proven enemy hero line-ups; season rewards are paid at the season's end.

local Tower = require(script.Parent.Tower)

local DuoTower = {}

DuoTower.UNLOCK_STAGE = Tower.UNLOCK_STAGE -- placeholder: opens with the solo Tower
DuoTower.TURN_SECONDS = 10 -- time to pick an ability before auto picks (approved)
DuoTower.REWARD_MULT = 1.25 -- gold: "a bit more than the solo Tower" (placeholder number)
DuoTower.FIRST_GEMS = 50 -- floor 1 pays this many gems (Earl, 2026-12-17)
DuoTower.GEMS_PER_FLOOR = 5 -- and each floor after pays this many more (Earl, 2026-12-17)
DuoTower.SCALE_MULT = 1.5 -- enemies are tougher than in the solo Tower (placeholder; sim: pairs then climb about as far as solo players)
DuoTower.SEASON_DAYS = 28 -- the leaderboard resets every 4 weeks (approved)
-- Season 1 starts at launch. Until then (nil) everything is "preseason" (season 0): the board works,
-- but it never ends and earns no capsules, so testers can't take the exclusive unit.
DuoTower.SEASON_START = nil :: number? -- set to the launch time (os.time) when the game goes live: a step in docs/release/public-steps.md
DuoTower.CAPSULE_RANKS = 50 -- ranks 1-50 of a season each earn a mystery capsule (Earl, 2026-12-17)
DuoTower.CAPSULE_LOOKBACK = 2 -- finished seasons checked for a capsule when a player joins
-- Matchmaking across servers (Earl, 2026-12-18): see server/DuoQueue.luau.
DuoTower.QUEUE_POLL = 3 -- seconds between looks at the shared queue
DuoTower.QUEUE_ENTRY_TTL = 30 -- a queue entry not refreshed for this long is dropped
DuoTower.MATCH_WAIT = 40 -- seconds the staying partner waits for the other to arrive
DuoTower.LOCK_AWAY_DAYS = 7 -- a locked partner away this long frees the other player (Earl, 2026-12-17)

export type Layout = { Front: { string }, Mid: { string }, Back: { string } }
export type Floor = {
	name: string,
	enemies: Layout,
	scale: number,
	hpScale: number,
	heroMult: number, -- strength of the enemy heroes on this floor
	heroStars: number, -- star level of the enemy heroes' passives on this floor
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
-- Each group's own toughness differs, so it is evened out with these factors (measured with
-- tests/lune/duo.luau: the strength at which pairs win half the time). Then every floor is a bit
-- harder than the one before, apart from the boss floors.
local LATE_GROUPS: { Layout } = {
	{ Front = { "Shieldbearer", "Brute" }, Mid = { "Grunt", "Lurker" }, Back = { "Slinger", "Mender" } },
	{ Front = { "Brute", "Brute" }, Mid = { "Lurker", "Grunt" }, Back = { "Spitter", "Slinger", "Slinger" } },
	{ Front = { "Shieldbearer", "Grunt" }, Mid = { "Brute", "Brute" }, Back = { "Spitter", "Mender" } },
	{ Front = { "Lurker", "Lurker" }, Mid = { "Grunt", "Brute" }, Back = { "Slinger", "Slinger", "Mender" } },
	{ Front = { "Shieldbearer", "Shieldbearer" }, Mid = { "Brute", "Lurker" }, Back = { "Spitter", "Spitter", "Slinger", "Mender" } },
	{ Front = { "Brute", "Grunt", "Brute" }, Mid = { "Lurker", "Lurker" }, Back = { "Slinger", "Spitter", "Mender" } },
}
local LATE_ADJ = { 1.12, 0.97, 1.07, 1.03, 0.92, 0.88 }

-- From HEROES_FROM, rival Summoners' heroes join the enemy side, and from FULL_HEROES_FROM the enemy is
-- a whole hero line-up. These line-ups were found with the Lune search (tests/lune/duo_comps.luau):
-- each beat random Duo pairs that were made much stronger than them. Weaker ones come first.
DuoTower.HEROES_FROM = 21
DuoTower.FULL_HEROES_FROM = 31
-- Five heroes behind a creature front line (floors 21-29).
local MIXED: { Layout } = {
	{ Front = { "Brute", "Brute", "Acrobat" }, Mid = {}, Back = { "Bellringer", "Beekeeper", "Tracker", "Timekeeper" } },
	{ Front = { "Brute", "Lurker", "Warden" }, Mid = {}, Back = { "Bellringer", "Timekeeper", "Tracker", "Beekeeper" } },
	{ Front = { "Shieldbearer", "Riftwalker", "Pyre" }, Mid = {}, Back = { "Timekeeper", "Bellringer", "Beekeeper" } },
	{ Front = { "Brute", "Duelist", "Pyre" }, Mid = {}, Back = { "Bellringer", "Tracker", "Timekeeper" } },
	{ Front = { "Shieldbearer", "Shieldbearer", "Pyre" }, Mid = {}, Back = { "Timekeeper", "Alchemist", "StormCaller", "Bellringer" } },
	{ Front = { "Shieldbearer", "Brute", "Pyre" }, Mid = {}, Back = { "Alchemist", "Bellringer", "Timekeeper", "Beekeeper" } },
}
local MIXED_ADJ = { 1.074, 1.181, 1.371, 1.55, 1.34, 1.47 }
-- Ten heroes (floors 31 and up), from good to best.
local LINEUPS: { Layout } = {
	{ Front = { "Brawler", "Pyre", "Riftwalker" }, Mid = {}, Back = { "Timekeeper", "Conductor", "StormCaller", "Puppeteer", "Tracker", "Bellringer", "Baker" } },
	{ Front = { "Duelist", "Acrobat", "Riftwalker", "Pyre" }, Mid = {}, Back = { "Puppeteer", "Lamplighter", "Bellringer", "Timekeeper", "Tracker", "Beekeeper" } },
	{ Front = { "Duelist", "FrostKnight", "Pyre", "Riftwalker" }, Mid = {}, Back = { "Timekeeper", "Puppeteer", "StormCaller", "Stoker", "Baker", "Beekeeper" } },
	{ Front = { "Acrobat", "Riftwalker", "FrostKnight" }, Mid = {}, Back = { "Baker", "Timekeeper", "Beekeeper", "Conductor", "Puppeteer", "StormCaller", "Bellringer" } },
	{ Front = { "Duelist", "Warden", "Riftwalker", "Pyre" }, Mid = {}, Back = { "Tracker", "Puppeteer", "Beekeeper", "Timekeeper", "Conductor", "Bellringer" } },
	{ Front = { "Brawler", "Pyre", "Riftwalker" }, Mid = {}, Back = { "Timekeeper", "Beekeeper", "Bellringer", "StormCaller", "Tracker", "Baker", "Puppeteer" } },
	{ Front = { "Riftwalker", "FrostKnight", "Pyre" }, Mid = {}, Back = { "Baker", "Timekeeper", "Beekeeper", "Conductor", "Puppeteer", "StormCaller", "Bellringer" } },
	{ Front = { "Duelist", "Pyre", "Riftwalker" }, Mid = {}, Back = { "Alchemist", "Beekeeper", "Puppeteer", "Tracker", "Timekeeper", "Baker", "Bellringer" } },
}
local LINEUP_ADJ = { 0.905, 1.088, 1.079, 1.015, 1.058, 0.913, 0.986, 1.047 }

-- Creature boss floors (10 and 20). From HEROES_FROM a boss floor is instead the strongest line-up of
-- its stage, a bit stronger than usual (BOSS_HERO_MULT): the sims showed a creature boss with heroes was
-- a wall nobody passed.
local BOSS_GROUPS: { Layout } = {
	{ Front = { "Boss", "Grunt" }, Mid = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Boss", "Shieldbearer" }, Mid = { "Lurker", "Brute" }, Back = { "Slinger", "Mender" } },
}
DuoTower.BOSS_HERO_MULT = 1.03

-- The enemy group of floor n and how much its numbers are scaled to even out its toughness.
local function groupFor(n: number): (Layout, number)
	local boss = n % Tower.BOSS_EVERY == 0
	if n >= DuoTower.FULL_HEROES_FROM then
		-- Every 10 floors the next pair of line-ups comes in; the last ones stay.
		local band = math.min((n - DuoTower.FULL_HEROES_FROM) // 10, #LINEUPS // 2 - 1)
		local i = band * 2 + (if boss then 2 else n % 2 + 1)
		return LINEUPS[i], LINEUP_ADJ[i]
	elseif n >= DuoTower.HEROES_FROM then
		local i = if boss then #MIXED else (n - DuoTower.HEROES_FROM) % (#MIXED - 1) + 1
		return MIXED[i], MIXED_ADJ[i]
	elseif boss then
		return BOSS_GROUPS[(n // Tower.BOSS_EVERY - 1) % #BOSS_GROUPS + 1], 1
	elseif n >= LATE_FROM then
		local i = (n - LATE_FROM) % #LATE_GROUPS + 1
		return LATE_GROUPS[i], LATE_ADJ[i]
	end
	return GROUPS[(n - 1) % #GROUPS + 1], 1
end
DuoTower.groupFor = groupFor

-- Enemy heroes' strength, as a multiple of a level 1 hero (a player's hero is 1 to 5.31).
-- Placeholder curve, tuned with tests/lune/duo.luau.
DuoTower.HERO_BASE = 1.0
DuoTower.HERO_PER_FLOOR = 0.05
function DuoTower.heroMult(n: number): number
	local mult = DuoTower.HERO_BASE + DuoTower.HERO_PER_FLOOR * math.max(0, n - DuoTower.HEROES_FROM)
	return if n % Tower.BOSS_EVERY == 0 then mult * DuoTower.BOSS_HERO_MULT else mult
end

-- Enemy heroes use star passives too (Earl, 2026-12-22). The star level goes by floor, so every pair meets
-- the same enemies on a floor: 2 stars from HEROES_FROM, then one more every 10 floors, up to 5.
DuoTower.HERO_STARS_START = 2
DuoTower.HERO_STARS_EVERY = 10
DuoTower.HERO_STARS_MAX = 5
function DuoTower.heroStars(n: number): number
	if n < DuoTower.HEROES_FROM then
		return 1
	end
	local stars = DuoTower.HERO_STARS_START + (n - DuoTower.HEROES_FROM) // DuoTower.HERO_STARS_EVERY
	return math.min(stars, DuoTower.HERO_STARS_MAX)
end

function DuoTower.gems(n: number): number
	return DuoTower.FIRST_GEMS + DuoTower.GEMS_PER_FLOOR * (n - 1)
end

function DuoTower.floor(n: number): Floor
	local solo = Tower.floor(n)
	local r = solo.rewards
	local enemies, adj = groupFor(n)
	return {
		name = "Duo Floor " .. n,
		enemies = enemies,
		scale = solo.scale * DuoTower.SCALE_MULT * adj,
		hpScale = solo.hpScale * DuoTower.SCALE_MULT * adj,
		heroMult = DuoTower.heroMult(n) * adj,
		heroStars = DuoTower.heroStars(n),
		rules = solo.rules,
		boss = solo.boss,
		rewards = {
			gold = math.floor(r.gold * DuoTower.REWARD_MULT),
			gems = DuoTower.gems(n),
			xp = r.xp,
			cores = math.ceil(r.cores * DuoTower.REWARD_MULT),
		},
	}
end

-- Humble and Sealed limit each player's own team, as in the solo Tower.
function DuoTower.teamProblem(floor: Floor, team: Tower.Layout): string?
	return Tower.teamProblem(floor :: any, team)
end

-- Floors can't be replayed (Earl, 2026-12-17): the pair carries on from the higher of their two
-- season-best floors, so neither of them fights a floor they already cleared this season.
function DuoTower.nextFloor(bestA: number, bestB: number): number
	return math.max(bestA, bestB) + 1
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
