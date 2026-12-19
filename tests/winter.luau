-- Checks the Winter Tower numbers and rules (EventTower with Events/Winter). An error means a rule broke.
-- Run it in Studio after a Rojo sync: paste this whole file into the command bar (View > Command Bar).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local W = require(Shared.Progression.EventTower)
local Winter = require(Shared.Events).get("Winter")

assert(W.bells(Winter, 1) == 5 and W.bells(Winter, 2) == 6 and W.bells(Winter, 10) == 28, "bells rise per floor, boss floors pay double")
assert(W.startFloor(0, true) == 1 and W.startFloor(1, true) == 1, "a run never starts below floor 1")
assert(W.startFloor(21, true) == 10 and W.startFloor(40, false) == 1, "skip ahead = half the best floor")
local run = W.newRun(Winter, 20, true)
assert(run.floor == 10)
assert(W.win(run) == W.bells(Winter, 10) and run.floor == 11 and run.bells == W.bells(Winter, 10), "a win pays and moves up")
assert(W.pullCost(Winter, 1) == 100 and W.pullCost(Winter, 10) == 1000 and W.pullCost(Winter, 3) == nil)
assert(W.open(Winter, 0, true), "Studio can always play")
local prev = 0
for n = 1, 60 do
	local f = W.floor(Winter, n)
	if not f.boss then
		assert(f.scale > prev, "every floor is harder than the last")
		prev = f.scale
	end
end
print("Winter Tower checks passed")

-- Weekly rule challenge
local C = require(Shared.Progression.WeeklyChallenge)
assert(C.weekOf(C.EPOCH) == 1 and C.weekOf(C.EPOCH + 7 * 86400) == 2)
for w = 1, 52 do
	local week = C.week(w)
	assert(#week.rules == 2 and week.rules[1].id ~= week.rules[2].id, "two different rules every week")
end
assert(C.score(10) > C.score(11) and C.unscore(C.score(23)) == 23, "fewer rounds rank higher")
local gems, frame = C.reward(1, 100)
assert(gems == 1000 and frame ~= nil)
gems, frame = C.reward(80, 100)
assert(gems == 250 and frame == nil, "every winner gets the clear gems")
print("Weekly challenge checks passed")

-- The winter Mythic is on the banner and never in normal summons (it has event = true).
local HeroData = require(Shared.Combat.HeroData)
assert(table.find(W.pool(Winter), "SnowglobeKeeper") and (HeroData.SnowglobeKeeper :: any).event == true)
-- The odds list players see before they spend adds up to exactly 100%, and matches what a pull does.
local Summoning = require(Shared.Progression.Summoning)
local function oddsCheck(event: any)
	local odds = W.heroOdds(event)
	local total, eventTotal, seen = 0, 0, {}
	for _, hero in odds do
		assert(hero.chance > 0 and not seen[hero.id], `{hero.id}: listed once, with a chance above 0`)
		seen[hero.id] = true
		total += hero.chance
		if hero.event then
			eventTotal += hero.chance
			assert(table.find(W.pool(event), hero.id), `{hero.id} is listed as an event hero but is not on the banner`)
		else
			assert(not (HeroData :: any)[hero.id].event, `{hero.id} has event = true, so normal pulls never give it`)
		end
	end
	assert(math.abs(total - 100) < 1e-9, `the Christmas Banner odds add up to {total}%, not 100%`)
	local want = if #W.pool(event) > 0 then Summoning.chance(event.id, "Event") else 0
	assert(math.abs(eventTotal - want) < 1e-9, "event heroes share the banner's Event chance")
	return odds
end
oddsCheck(Winter)
local empty = table.clone(Winter)
empty.banner = table.clone(Winter.banner)
empty.banner.heroes = {}
assert(#oddsCheck(empty) > 0, "with no event hero built yet, every pull is a normal summon")
print("Winter banner checks passed")
