--!strict
-- Winter Tower: a limited-time event tower (events area, D-053/D-054).
-- Approved by Earl 2026-12-17:
--   * endless; the higher the floor, the more Christmas bells it pays
--   * heroes fully heal between floors
--   * losing ends the run; the next run starts at floor 1, or at half your best floor,
--     and floors you skip pay no bells; bells you already earned are always kept
--   * floors get exponentially harder
--   * bells are spent on a Christmas banner with exclusive event heroes; no pity for now
-- Every number below is a placeholder to tune in playtests.

local Tower = require(script.Parent.Tower)
local HeroData = require(script.Parent.Parent.Combat.HeroData)

local WinterTower = {}

-- When the event runs (os.time). nil = not scheduled: only Studio can play it.
WinterTower.START = nil :: number?
WinterTower.FINISH = nil :: number?
WinterTower.UNLOCK_STAGE = Tower.UNLOCK_STAGE -- placeholder: opens with the normal Tower

-- Tuned 2026-12-17 (Earl: almost-maxed heroes should be a soft requirement) with tools/sim/winter_sweep.luau,
-- 6,000 random teams: level 10 teams clear 0-1 floors, level 20 3-star about 6, level 28 4-star about 17,
-- maxed about 19-24.
WinterTower.FIRST_SCALE = 4.0 -- enemy strength on floor 1 (the normal Tower starts at 1.1)
WinterTower.GROWTH = 1.025 -- each floor is 2.5% stronger than the one before (exponential)
WinterTower.BOSS_SCALE = 0.55 -- the boss enemy is already much tougher, same as the Tower

WinterTower.BELLS_FIRST = 5 -- bells for floor 1
WinterTower.BELLS_PER_FLOOR = 1 -- extra bells for each floor above 1
WinterTower.BOSS_BELLS_MULT = 2 -- boss floors pay double

-- Christmas banner. Bells only; no pity (Earl, 2026-12-17).
WinterTower.PULL_COST = 100
WinterTower.TEN_PULL_COST = 1000
WinterTower.EVENT_CHANCE = 0.5 -- percent per pull to get an event hero; otherwise a normal summon
-- Exclusive event heroes (separate event collection). Filled in by the Characters thread once a
-- winter hero is designed and added to HeroData; until then the banner only gives normal summons.
-- Earl picked Snowglobe Keeper (Mythic, 2026-12-17); its kit is still a draft in Characters.
-- Ids not in HeroData yet are skipped, so listing a hero before it is built is safe.
WinterTower.EVENT_HEROES = { "SnowglobeKeeper" } :: { string }

export type Floor = {
	name: string,
	enemies: Tower.Layout,
	scale: number,
	hpScale: number,
	rules: { Tower.Rule },
	boss: boolean,
	bells: number,
}

export type Run = { floor: number, bells: number }

-- Is the event open at this time? Studio can always play it.
function WinterTower.open(now: number, isStudio: boolean): boolean
	if isStudio then
		return true
	end
	local start, finish = WinterTower.START, WinterTower.FINISH
	return start ~= nil and finish ~= nil and now >= start and now < finish
end

function WinterTower.unlocked(stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > WinterTower.UNLOCK_STAGE
end

function WinterTower.bells(n: number): number
	local bells = WinterTower.BELLS_FIRST + WinterTower.BELLS_PER_FLOOR * (n - 1)
	if n % Tower.BOSS_EVERY == 0 then
		bells *= WinterTower.BOSS_BELLS_MULT
	end
	return bells
end

-- Same enemy groups and floor rules as the normal Tower, but exponential strength and bells instead
-- of gold, gems and cores.
function WinterTower.floor(n: number): Floor
	local base = Tower.floor(n)
	local scale = WinterTower.FIRST_SCALE * WinterTower.GROWTH ^ (n - 1)
	if base.boss then
		scale *= WinterTower.BOSS_SCALE
	end
	return {
		name = "Winter Floor " .. n,
		enemies = base.enemies,
		scale = scale,
		hpScale = scale,
		rules = base.rules,
		boss = base.boss,
		bells = WinterTower.bells(n),
	}
end

function WinterTower.teamProblem(floor: Floor, team: Tower.Layout): string?
	return Tower.teamProblem(floor :: any, team)
end

-- First floor of a new run. `best` = highest floor ever cleared in this event.
-- skipAhead starts at half the best floor; the skipped floors pay nothing.
function WinterTower.startFloor(best: number, skipAhead: boolean): number
	if not skipAhead then
		return 1
	end
	return math.max(1, best // 2)
end

function WinterTower.newRun(best: number, skipAhead: boolean): Run
	return { floor = WinterTower.startFloor(best, skipAhead), bells = 0 }
end

-- A floor was won: returns the bells it pays (add them to the save right away, so a later loss
-- keeps them) and moves the run to the next floor. Full heal is automatic: every floor is a new battle.
function WinterTower.win(run: Run): number
	local bells = WinterTower.bells(run.floor)
	run.bells += bells
	run.floor += 1
	return bells
end

-- New best floor after winning `cleared`.
function WinterTower.newBest(best: number, cleared: number): number
	return math.max(best, cleared)
end

-- One banner pull: the id of an event hero, or nil for "do a normal summon instead".
-- Event heroes the banner can give right now (listed and present in HeroData).
function WinterTower.pool(): { string }
	local pool = {}
	for _, id in WinterTower.EVENT_HEROES do
		if (HeroData :: any)[id] then
			table.insert(pool, id)
		end
	end
	return pool
end

function WinterTower.roll(rng: Random): string?
	local pool = WinterTower.pool()
	if #pool == 0 then
		return nil
	end
	if rng:NextNumber() * 100 < WinterTower.EVENT_CHANCE then
		return pool[rng:NextInteger(1, #pool)]
	end
	return nil
end

-- Bells needed for `count` pulls (1 or 10), or nil for any other count.
function WinterTower.pullCost(count: number): number?
	if count == 1 then
		return WinterTower.PULL_COST
	elseif count == 10 then
		return WinterTower.TEN_PULL_COST
	end
	return nil
end

return WinterTower
