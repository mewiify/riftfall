-- Checks the Winter Tower numbers and rules (EventTower with Events/Winter). An error means a rule broke.
-- Run it in Studio after a Rojo sync: paste this whole file into the command bar (View > Command Bar).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local W = require(Shared.Progression.EventTower)
local Winter = require(Shared.Events).get("Winter")

-- Gabr 2026-12-20: 100 bells a floor, plus (floor / 5) x 500 on every 5th floor.
for floor, want in { [1] = 100, [2] = 100, [4] = 100, [5] = 600, [6] = 100, [10] = 1100, [15] = 1600, [50] = 5100 } do
	assert(W.bells(Winter, floor) == want, `floor {floor} pays {W.bells(Winter, floor)} bells, not {want}`)
end
for _, bad in { 0, -5, 2.5, 0 / 0, math.huge } do
	assert(W.bells(Winter, bad) == 0, `floor {bad} pays nothing`)
end
local firstFive = 0
for floor = 1, 5 do
	firstFive += W.bells(Winter, floor)
end
assert(firstFive >= Winter.banner.tenPullCost, "a first climb to floor 5 pays a ten-pull")
assert(W.startFloor(0, true) == 1 and W.startFloor(1, true) == 1, "a run never starts below floor 1")
assert(W.startFloor(21, true) == 10 and W.startFloor(40, false) == 1, "skip ahead = half the best floor")
local run = W.newRun(Winter, 20, true)
assert(run.floor == 10)
assert(W.win(run) == W.bells(Winter, 10) and run.floor == 11 and run.bells == W.bells(Winter, 10), "a win pays and moves up")
assert(W.pullCost(Winter, 1) == 100 and W.pullCost(Winter, 10) == 1000 and W.pullCost(Winter, 3) == nil)
assert(W.open(Winter, 0, true), "Studio can always play")
-- Gabr 2026-12-20: the Winter Tower opens at 4-1 (3-10 cleared), with the lock text shown before then.
local Campaign = require(Shared.Progression.Campaign)
local u = Winter.tower.unlockStage
assert(Campaign[u].name:match("^3%-10") and Campaign[u + 1].name:match("^4%-1$"), "the Winter Tower opens at 4-1")
assert(not W.unlocked(Winter, 1, false) and not W.unlocked(Winter, u, false), "locked before 4-1 is open")
assert(W.unlocked(Winter, u + 1, false) and W.unlocked(Winter, #Campaign, false), "open from 4-1 on")
assert(W.unlocked(Winter, 0, true), "a finished campaign always opens it")
assert(W.lockText(Winter) == "Clear stage 3-10", W.lockText(Winter))
local prev = 0
for n = 1, 60 do
	local f = W.floor(Winter, n)
	if not f.boss then
		assert(f.scale > prev, "every floor is harder than the last")
		prev = f.scale
	end
end
-- Winter floor rules: the event's own list (tower.rules) in turn on every 5th floor, two on boss floors from 60.
local Tower = require(Shared.Progression.Tower)
assert(W.floor(Winter, 5).rules[1].id == Winter.tower.rules[1] and W.floor(Winter, 10).rules[1].id == Winter.tower.rules[2])
assert(#W.floor(Winter, 4).rules == 0, "floors between rule floors have no rule")
for n = 5, 200, 5 do
	local f, base = W.floor(Winter, n), Tower.floor(n)
	assert(#f.rules == #base.rules, `floor {n} has as many rules as the normal Tower`)
	if #f.rules == 2 then
		assert(f.rules[1].id ~= f.rules[2].id and not Tower.conflict(f.rules[1].id, f.rules[2].id), `floor {n}: two different rules that fit together`)
	end
	for _, rule in f.rules do
		assert(table.find(Winter.tower.rules, rule.id), `floor {n} uses {rule.id}, which is not in Winter.tower.rules`)
	end
end

-- Floor rewards (tower.milestones) pay once: only when the best floor passes them.
local m = Winter.tower.milestones
assert(#W.milestonesFor(Winter, 0, m[1].floor - 1) == 0, "no reward below the first reward floor")
assert(#W.milestonesFor(Winter, 0, m[1].floor) == 1, "the first reward floor pays")
assert(#W.milestonesFor(Winter, m[1].floor, m[1].floor) == 0, "a second clear of that floor pays nothing")
assert(#W.milestonesFor(Winter, m[1].floor, m[2].floor) == 1, "the next reward floor pays")
local after = Winter.tower.everyFloorAfter
assert(after and after.floor == m[#m].floor, "every floor past the last reward floor pays")
assert(#W.milestonesFor(Winter, 0, m[#m].floor + 10) == #m + 10, "a run past every reward floor pays each one once, then each floor")
local past = W.milestonesFor(Winter, after.floor + 3, after.floor + 5)
assert(#past == 2 and past[1].floor == after.floor + 4 and past[1].gems == after.gems and past[1].gold == after.gold, "only floors above the old best pay")
assert(#W.milestonesFor(Winter, after.floor + 5, after.floor + 5) == 0, "a second clear pays nothing")
local all = W.milestoneTotal(m)
local gems, cores = 0, 0
for _, one in m do
	gems += one.gems or 0
	cores += one.cores or 0
end
assert(all.gems == gems and all.cores == cores and all.gold == 0)
assert(W.nextMilestone(Winter, 0) == m[1] and W.nextMilestone(Winter, m[1].floor) == m[2])
assert(W.nextMilestone(Winter, m[#m].floor).floor == after.floor + 1 and W.nextMilestone(Winter, after.floor + 7).floor == after.floor + 8)
assert(W.milestoneText({ gems = 300, cores = 1 }) == "300 Gems, 1 Rift Core" and W.milestoneText({ gold = 50, cores = 2 }) == "50 Gold, 2 Rift Cores")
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
-- Ice Fisher and Frost Knight come up more on the normal pulls (Earl 2026-12-22), exactly as often as listed.
do
	local Config = require(Shared.Progression.Config)
	local Featured = require(Shared.Progression.Featured)
	assert(W.featured(Winter, "Rare") == "IceFisher" and W.featured(Winter, "Legendary") == "FrostKnight" and W.featured(Winter, "Epic") == nil)
	local rng, PICKS = Random.new(11), 100000
	for _, rarity in { "Rare", "Epic", "Legendary" } do
		local got: { [string]: number }, within = {}, 0
		for _ = 1, PICKS do
			local id = W.pickNormal(Winter, rarity, rng)
			got[id] = (got[id] or 0) + 1
		end
		for _, hero in W.heroOdds(Winter) do
			within += if hero.rarity == rarity and not hero.event then hero.chance else 0
		end
		for _, hero in W.heroOdds(Winter) do
			if hero.rarity == rarity and not hero.event then
				assert(math.abs((got[hero.id] or 0) / PICKS - hero.chance / within) < 0.01, `{hero.id} is pulled as often as listed`)
			end
		end
		local star = W.featured(Winter, rarity)
		if star then
			assert(math.abs(got[star] / PICKS - Config.Featured.share) < 0.01 and #Featured.pool(rarity) > 2, `{star} gets the featured share`)
		end
	end
end
local empty = table.clone(Winter)
empty.banner = table.clone(Winter.banner)
empty.banner.heroes = {}
assert(#oddsCheck(empty) > 0, "with no event hero built yet, every pull is a normal summon")
-- The banner page's odds chips: the winter hero, then each rarity of the normal part, together 100% (Gabr 2026-12-20).
local function chipsCheck(event: any)
	local chips, total, normal = W.rarityOdds(event), 0, 0
	for _, chip in chips do
		assert(chip.chance >= 0, chip.rarity)
		total += chip.chance
		normal += if chip.rarity ~= "Event" then chip.chance else 0
	end
	assert(math.abs(total - 100) < 1e-9, `the banner chips add up to {total}%, not 100%`)
	return chips, normal
end
local Config = require(Shared.Progression.Config)
local chips, normal = chipsCheck(Winter)
assert(chips[1].rarity == "Event" and chips[1].chance == 0.5 and math.abs(normal - 99.5) < 1e-9, "0.5% winter hero, 99.5% normal pulls")
assert(#chips == #Config.RarityOdds + 1 and chips[2].rarity == Config.RarityOdds[1].rarity, "every rarity, Common first")
assert(math.abs(chips[#chips].chance - Config.RarityOdds[#Config.RarityOdds].chance * 0.995) < 1e-9, "Mythic keeps its normal share")
local emptyChips, emptyNormal = chipsCheck(empty)
assert(emptyChips[1].chance == 0 and math.abs(emptyNormal - 100) < 1e-9, "no winter hero built: every pull is normal")
print("Winter banner checks passed")

-- Gabr 2026-12-20: 5% of Clock Boss wins drop a Timekeeper shard; 5 shards still unlock it or give a copy.
local BossChallenge = require(Shared.Progression.BossChallenge)
assert(BossChallenge.SHARD_CHANCE == 5 and BossChallenge.SHARDS_NEEDED == 5)
for _, seed in { 1, 2, 3 } do
	local rng, drops, wins = Random.new(seed), 0, 100000
	for _ = 1, wins do
		drops += if BossChallenge.shardDrop(rng) then 1 else 0
	end
	assert(math.abs(drops / wins - 0.05) < 0.003, `seed {seed}: {drops} shards in {wins} wins, not about 5%`)
end
print("Boss shard checks passed")

-- Gabr 2026-12-20: Rift Cores become the main source of extra copies, so the modes a steady player repeats
-- every day pay them (example numbers; late campaign stages and the one-time Tower floors stay as they were).
local Dailies = require(Shared.Progression.Dailies)
local Expeditions = require(Shared.Progression.Expeditions)
assert(BossChallenge.REWARDS.cores == 4 and BossChallenge.FIRST_WIN.cores == 10, "every Clock Boss win pays 4 cores; the first still 10")
assert(Dailies.ALL_DONE.cores == 6, "finishing a day's tasks pays 6 cores")
local function boardCores(highest: number): number
	local total = 0
	for _, m in Expeditions.board(1, 100, highest, { Kael = true }) do
		total += m.cores
	end
	return total
end
assert(boardCores(Expeditions.CORES_FROM_STAGE) == 5, "a full day of expeditions pays 5 cores from 1-8")
assert(boardCores(Expeditions.CORES_FROM_STAGE - 1) == 0, "no expedition cores before 1-8")
for _, length in Expeditions.LENGTHS do
	assert(length.cores >= 1, "every expedition length pays cores")
end
print("Rift Core pay checks passed")
