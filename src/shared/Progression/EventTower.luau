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
local Campaign = require(script.Parent.Campaign)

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

function EventTower.lockText(event: Event): string
	return "Clear stage " .. (Campaign[event.tower.unlockStage].name:match("^%d+%-%d+") or "")
end

function EventTower.bells(event: Event, n: number): number
	local t = event.tower
	if type(n) ~= "number" or not (n >= 1 and n < math.huge and n % 1 == 0) then
		return 0
	end
	return t.payPerFloor + (if n % t.bonusEvery == 0 then n // t.bonusEvery * t.bonusPer else 0)
end

-- The rules of floor n: the same floors as the normal Tower have rules (every 5th, two on late boss floors), but
-- an event with its own `tower.rules` list takes them from that list, in order.
local function rulesFor(event: Event, n: number, base: { Tower.Rule }): { Tower.Rule }
	local cycle = event.tower.rules
	if not cycle or #base == 0 then
		return base
	end
	local k = n // Tower.RULE_EVERY
	local rules = { Tower.ruleById(cycle[(k - 1) % #cycle + 1]) :: Tower.Rule }
	if #base >= 2 and #cycle >= 2 then
		table.insert(rules, Tower.ruleById(cycle[k % #cycle + 1]) :: Tower.Rule)
	end
	return rules
end

-- Same enemy groups as the normal Tower, its rules or the event's own, exponential strength, and bells instead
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
		rules = rulesFor(event, n, base.rules),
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

-- Floor rewards (event.tower.milestones) that a win on floor `cleared` pays, when the best floor before the win was
-- `oldBest`. Each is paid once per event: the saved best floor only goes up.
function EventTower.milestonesFor(event: Event, oldBest: number, cleared: number): { Events.Milestone }
	local paid = {}
	for _, m in (event.tower.milestones or {}) :: { Events.Milestone } do
		if oldBest < m.floor and cleared >= m.floor then
			table.insert(paid, m)
		end
	end
	local after = event.tower.everyFloorAfter
	if after then
		for n = math.max(oldBest, after.floor) + 1, cleared do
			table.insert(paid, { floor = n, gems = after.gems, gold = after.gold, cores = after.cores })
		end
	end
	return paid
end

-- The next floor reward a player with this best floor can still get, or nil.
function EventTower.nextMilestone(event: Event, best: number): Events.Milestone?
	for _, m in (event.tower.milestones or {}) :: { Events.Milestone } do
		if m.floor > best then
			return m
		end
	end
	local after = event.tower.everyFloorAfter
	if after then
		return { floor = math.max(best, after.floor) + 1, gems = after.gems, gold = after.gold, cores = after.cores }
	end
	return nil
end

-- Gems, gold and cores of some floor rewards, added up.
function EventTower.milestoneTotal(list: { Events.Milestone }): { gems: number, gold: number, cores: number }
	local total = { gems = 0, gold = 0, cores = 0 }
	for _, m in list do
		total.gems += m.gems or 0
		total.gold += m.gold or 0
		total.cores += m.cores or 0
	end
	return total
end

-- "300 Gems, 1 Rift Core": what a floor reward pays, for screens.
function EventTower.milestoneText(m: { gems: number?, gold: number?, cores: number? }): string
	local parts = {}
	if (m.gems or 0) > 0 then
		table.insert(parts, `{m.gems} Gems`)
	end
	if (m.gold or 0) > 0 then
		table.insert(parts, `{m.gold} Gold`)
	end
	if (m.cores or 0) > 0 then
		table.insert(parts, if m.cores == 1 then "1 Rift Core" else `{m.cores} Rift Cores`)
	end
	return table.concat(parts, ", ")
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

-- The hero the banner's normal pulls give more often in this rarity, or nil (banner.featured in the event file).
-- It gets the same share of its rarity as a featured hero on the Rift banner (Config.Featured.share).
function EventTower.featured(event: Event, rarity: string): string?
	for _, id in event.banner.featured or {} :: { string } do
		if (HeroData :: any)[id].rarity == rarity then
			return id
		end
	end
	return nil
end

-- "Ice Fisher and Frost Knight", or nil when the banner features nobody.
function EventTower.featuredNames(event: Event): string?
	local names = {}
	for _, id in event.banner.featured or {} :: { string } do
		table.insert(names, (HeroData :: any)[id].name)
	end
	return if #names > 0 then table.concat(names, " and ") else nil
end

-- The hero of one normal pull that rolled this rarity. A guarantee gives the rarity, not the featured hero.
function EventTower.pickNormal(event: Event, rarity: string, rng: Random): string
	return Featured.pickWith(rarity, EventTower.featured(event, rarity), rng, false)
end

-- The chance of every hero on one pull of this event's banner, in percent, together exactly 100 (for the odds list
-- players see before they spend; Roblox paid random items rules). Event heroes share the banner's Event chance
-- (SummonTable.luau) evenly; the rest is a normal summon with the Rift odds and the banner's own featured heroes, as in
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
		local rarityPool, star = Featured.pool(entry.rarity), EventTower.featured(event, entry.rarity)
		for _, id in rarityPool do
			table.insert(odds, { id = id, rarity = entry.rarity, chance = normal * entry.chance * Featured.part(rarityPool, star, id), event = false })
		end
	end
	return odds
end

-- The same odds by rarity, for the banner page's chips: Event first, then Common to Mythic. Together 100.
function EventTower.rarityOdds(event: Event): { { rarity: string, chance: number } }
	local eventShare = if #EventTower.pool(event) > 0 then Summoning.chance(event.id, "Event") else 0
	local odds = { { rarity = "Event", chance = eventShare } }
	for _, entry in Config.RarityOdds do
		table.insert(odds, { rarity = entry.rarity, chance = (100 - eventShare) / 100 * entry.chance })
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
