--!strict
-- The event tower and its banner: the rules every seasonal event shares (events area, D-053/D-054).
-- Names, dates, numbers and heroes come from the event's data file in src/shared/Events.
-- Approved by Earl 2026-12-17:
--   * endless; the higher the floor, the more event currency it pays
--   * heroes fully heal between floors
--   * losing ends the run; the next run starts at floor 1, or at half your best floor,
--     and floors you skip pay nothing; currency you already earned is always kept
--   * floors get exponentially harder
--   * the currency is spent on a banner with exclusive event heroes; no pity for now
-- "bells" is the code and save name of the currency, whatever the event calls it.

local Tower = require(script.Parent.Tower)
local HeroData = require(script.Parent.Parent.Combat.HeroData)
local Events = require(script.Parent.Parent.Events)
local SummonTable = require(script.Parent.SummonTable)
local Summoning = require(script.Parent.Summoning)
local Featured = require(script.Parent.Featured)
local Config = require(script.Parent.Config)

local EventTower = {}

type Event = Events.Event

export type Floor = {
	name: string,
	enemies: Tower.Layout,
	scale: number,
	hpScale: number,
	rules: { Tower.Rule },
	boss: boolean,
	bells: number,
}

-- A run remembers its event, so a fight that ends after a date change still pays the right one.
export type Run = { event: Event, floor: number, bells: number }

-- Is the event open at this time? Studio can always play it.
function EventTower.open(event: Event, now: number, isStudio: boolean): boolean
	return isStudio or Events.active(now) == event
end

function EventTower.unlocked(event: Event, stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > event.tower.unlockStage
end

function EventTower.bells(event: Event, n: number): number
	local bells = event.tower.payFirst + event.tower.payPerFloor * (n - 1)
	if n % Tower.BOSS_EVERY == 0 then
		bells *= event.tower.bossPayMult
	end
	return bells
end

-- Same enemy groups and floor rules as the normal Tower, but exponential strength and bells instead
-- of gold, gems and cores.
function EventTower.floor(event: Event, n: number): Floor
	local base = Tower.floor(n)
	local scale = event.tower.firstScale * event.tower.growth ^ (n - 1)
	if base.boss then
		scale *= event.tower.bossScale
	end
	return {
		name = event.tower.floorName .. " " .. n,
		enemies = base.enemies,
		scale = scale,
		hpScale = scale,
		rules = base.rules,
		boss = base.boss,
		bells = EventTower.bells(event, n),
	}
end

function EventTower.teamProblem(floor: Floor, team: Tower.Layout): string?
	return Tower.teamProblem(floor :: any, team)
end

-- First floor of a new run. `best` = highest floor ever cleared in this event.
-- skipAhead starts at half the best floor; the skipped floors pay nothing.
function EventTower.startFloor(best: number, skipAhead: boolean): number
	if not skipAhead then
		return 1
	end
	return math.max(1, best // 2)
end

function EventTower.newRun(event: Event, best: number, skipAhead: boolean): Run
	return { event = event, floor = EventTower.startFloor(best, skipAhead), bells = 0 }
end

-- A floor was won: returns the bells it pays (add them to the save right away, so a later loss
-- keeps them) and moves the run to the next floor. Full heal is automatic: every floor is a new battle.
function EventTower.win(run: Run): number
	local bells = EventTower.bells(run.event, run.floor)
	run.bells += bells
	run.floor += 1
	return bells
end

-- New best floor after winning `cleared`.
function EventTower.newBest(best: number, cleared: number): number
	return math.max(best, cleared)
end

-- Event heroes the banner can give right now (listed and present in HeroData).
function EventTower.pool(event: Event): { string }
	local pool = {}
	for _, id in event.banner.heroes do
		if (HeroData :: any)[id] then
			table.insert(pool, id)
		end
	end
	return pool
end

-- One banner pull: the id of an event hero, or nil for "do a normal summon instead".
function EventTower.roll(event: Event, rng: Random): string?
	local pool = EventTower.pool(event)
	if #pool == 0 then
		return nil
	end
	if Summoning.roll((SummonTable.banners :: any)[event.id].odds, rng) == "Event" then
		return pool[rng:NextInteger(1, #pool)]
	end
	return nil
end

-- The chance of every hero on one pull of this event's banner, in percent, together exactly 100 (for the odds list
-- players see before they spend; Roblox paid random items rules). Event heroes share the banner's Event chance
-- (SummonTable.luau) evenly; the rest is a normal summon with the Rift odds and no featured heroes, as in
-- HubService's winterSummon. Guarantees (pity) on the normal part come on top, as on the Rift banner.
function EventTower.heroOdds(event: Event): { { id: string, rarity: string, chance: number, event: boolean } }
	local odds = {}
	local pool = EventTower.pool(event)
	local eventShare = if #pool > 0 then Summoning.chance(event.id, "Event") else 0
	for _, id in pool do
		table.insert(odds, { id = id, rarity = (HeroData :: any)[id].rarity, chance = eventShare / #pool, event = true })
	end
	local normal = (100 - eventShare) / 100
	for i = #Config.RarityOdds, 1, -1 do
		local entry = Config.RarityOdds[i]
		local rarityPool = Featured.pool(entry.rarity)
		for _, id in rarityPool do
			table.insert(odds, { id = id, rarity = entry.rarity, chance = normal * entry.chance / #rarityPool, event = false })
		end
	end
	return odds
end

-- Bells needed for `count` pulls (1 or 10), or nil for any other count.
function EventTower.pullCost(event: Event, count: number): number?
	if count == 1 then
		return event.banner.pullCost
	elseif count == 10 then
		return event.banner.tenPullCost
	end
	return nil
end

return EventTower
