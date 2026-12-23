-- Checks for the Daily Challenge (src/server/DailyChallenge.luau and its list). Run with the other rule checks:
-- lune run tests/lune/rules. Every challenge must be won on auto by its answer and lost by the fill buttons' teams.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local EnemyData = require(Shared.Combat.EnemyData)
local Traits = require(Shared.Combat.Traits)
local Dailies = require(Shared.Progression.Dailies)
local Rules = require(Shared.Progression.Rules)
local DailyChallenge = require(Server:WaitForChild("DailyChallenge"))

local LIST = DailyChallenge.LIST
local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Plays a challenge on auto (Smart Auto every turn, as the server does) and returns the result.
local function play(entry, team): string
	team = DailyChallenge.normalize(team) -- as the server does
	local battle = BattleEngine.new(team, entry.enemies, DailyChallenge.battleOptions(entry, team))
	while true do
		local _, canAct = battle:startTurn()
		if canAct then
			battle:resolveAction(nil)
		end
		local result = battle:endTurn()
		if result then
			return result
		end
	end
end

check("there are 100 Daily Challenges", #LIST == 100) -- Gabr: "just do 100 for now"
check("the list is not empty", #LIST > 0)

local names = {}
for i, entry in LIST do
	local name = "challenge " .. i .. " (" .. tostring(entry.name) .. ")"
	check(name .. " has a name", typeof(entry.name) == "string" and #entry.name > 0)
	check(name .. " name is not used twice", not names[entry.name])
	names[entry.name] = true
	check(name .. " trait is known", entry.trait == nil or Traits.LIST[entry.trait] ~= nil)

	-- The pool: 10 different heroes, none from an event.
	local seen = {}
	for _, id in entry.pool do
		check(name .. " pool hero " .. id .. " exists and is not an event hero", HeroData[id] ~= nil and not (HeroData[id] :: any).event)
		check(name .. " pool hero " .. id .. " is there once", not seen[id])
		seen[id] = true
	end
	check(name .. " pool has 10 heroes", #entry.pool == 10)
	for _, row in { entry.enemies.Front, entry.enemies.Back } do
		for _, id in row do
			check(name .. " enemy " .. id .. " exists", EnemyData[id] ~= nil)
		end
	end

	-- The answer: 2 front, 3 back, from the pool, and it wins on auto.
	check(name .. " answer has 2 front and 3 back", #entry.answer.Front == 2 and #entry.answer.Back == 3)
	check(name .. " answer is a valid pick", DailyChallenge.validPick(entry, entry.answer))
	check(name .. " answer wins on auto", play(entry, entry.answer) == "win")

	-- The fill buttons' teams (every pool hero owned at level 1, as the pick screen sees it) lose.
	local owned = {}
	for _, id in entry.pool do
		owned[id] = Rules.newHero()
	end
	local power = Rules.powerFill(owned, 5)
	local auto = Rules.autoFill(owned, 5)
	check(name .. " Power Fill team loses", play(entry, power) ~= "win")
	local same = table.concat(auto.Front, ",") .. "|" .. table.concat(auto.Back, ",") == table.concat(power.Front, ",") .. "|" .. table.concat(power.Back, ",")
	check(name .. " Auto Fill team loses", same or play(entry, auto) ~= "win")
end

-- Each cycle plays every challenge once, in an order that changes from cycle to cycle.
local count = #LIST
local function key(t: { number }): string
	return table.concat(t, ",")
end
local orders = {}
for cycle = 0, 4 do
	local order = DailyChallenge.order(cycle)
	local hit = {}
	local ok = #order == count
	for _, i in order do
		ok = ok and typeof(i) == "number" and i >= 1 and i <= count and not hit[i]
		hit[i] = true
	end
	check("order of cycle " .. cycle .. " is a shuffle of the list", ok)
	check("order of cycle " .. cycle .. " is the same when asked again", key(DailyChallenge.order(cycle)) == key(order))
	for _, other in orders do
		check("order of cycle " .. cycle .. " differs from the cycles before", count < 3 or key(other) ~= key(order))
	end
	table.insert(orders, order)
end
local cycleStart = 81 * count -- a cycle well after 1970
local hits = {}
local covered = true
for day = cycleStart, cycleStart + count - 1 do
	local index, entry = DailyChallenge.forDay(day)
	covered = covered and not hits[index] and entry == LIST[index]
	hits[index] = true
end
for i = 1, count do
	covered = covered and hits[i] == true
end
check("a cycle covers every challenge exactly once", covered)
check("the next cycle starts again", (DailyChallenge.forDay(cycleStart + count)) == DailyChallenge.order(82)[1])

-- Paid once a day, kept in the daily save.
local monday = 20444 -- day number of Monday 2025-12-22
local save = Dailies.new()
check("new save has never won", save.challengeDay == -1 and DailyChallenge.canPlay(save, monday))
check("first win pays", DailyChallenge.claim(save, monday))
check("second win the same day does not pay", not DailyChallenge.claim(save, monday))
check("an older day does not pay", not DailyChallenge.claim(save, monday - 1))
check("locked after the day's claim", not DailyChallenge.canPlay(save, monday))
check("next day pays again", DailyChallenge.claim(save, monday + 1))
check("claim is saved", save.challengeDay == monday + 1)
check("locked after the next day's claim", not DailyChallenge.canPlay(save, monday + 1) and not DailyChallenge.canPlay(save, monday))
check("open again the day after", DailyChallenge.canPlay(save, monday + 2))

-- Old saves get the field.
local fixed = Dailies.fix({ day = 5, tasks = {}, swaps = 0, calCount = 2, calDay = 4, week = 1, weekly = {} })
check("old save gets challengeDay -1", fixed.challengeDay == -1 and fixed.calCount == 2)
check("bad challengeDay is replaced", Dailies.fix({ challengeDay = "x" } :: any).challengeDay == -1)

-- What the client may send as a pick.
local entry = LIST[1]
local a = entry.answer
local outside
for id, def in HeroData do
	if not table.find(entry.pool, id) and not (def :: any).event then
		outside = id
		break
	end
end
local spare
for _, id in entry.pool do
	if not table.find(a.Front, id) and not table.find(a.Back, id) then
		spare = id
		break
	end
end
local valid = DailyChallenge.validPick
check("pick: the answer", valid(entry, { Front = table.clone(a.Front), Back = table.clone(a.Back) }))
check("pick: 1 front, 4 back is refused", not valid(entry, { Front = { a.Front[1] }, Back = { a.Front[2], a.Back[1], a.Back[2], a.Back[3] } }))
check("pick: 3 front is refused", not valid(entry, { Front = { a.Front[1], a.Front[2], a.Back[1] }, Back = { a.Back[2], a.Back[3] } }))
check("pick: 6 heroes is refused", not valid(entry, { Front = table.clone(a.Front), Back = { a.Back[1], a.Back[2], a.Back[3], spare } }))
check("pick: 4 heroes is refused", not valid(entry, { Front = table.clone(a.Front), Back = { a.Back[1], a.Back[2] } }))
check("pick: a hero twice is refused", not valid(entry, { Front = table.clone(a.Front), Back = { a.Back[1], a.Back[2], a.Back[1] } }))
check("pick: a hero outside the pool is refused", not valid(entry, { Front = table.clone(a.Front), Back = { a.Back[1], a.Back[2], outside } }))
check("pick: an event hero is refused", not valid(entry, { Front = table.clone(a.Front), Back = { a.Back[1], a.Back[2], "SnowglobeKeeper" } }))
check("pick: not a table is refused", not valid(entry, "team") and not valid(entry, nil) and not valid(entry, 5))
check("pick: missing rows are refused", not valid(entry, { Front = table.clone(a.Front) }) and not valid(entry, {}))
check("pick: a row that is not a list is refused", not valid(entry, { Front = { x = a.Front[1], y = a.Front[2] }, Back = table.clone(a.Back) }))
check("pick: a list with a gap is refused", not valid(entry, { Front = { [1] = a.Front[1], [3] = a.Front[2] }, Back = table.clone(a.Back) }))
check("pick: a number instead of a hero is refused", not valid(entry, { Front = { a.Front[1], 5 }, Back = table.clone(a.Back) }))
check("pick: extra keys don't matter", valid(entry, { Front = table.clone(a.Front), Back = table.clone(a.Back), note = "hi" }))

-- The Rewards page view: today's challenge, and never the answer.
local now = monday * 86400 + Dailies.RESET_HOUR_UTC * 3600 + 60
local view = DailyChallenge.view(Dailies.new(), now)
local _, today = DailyChallenge.forDay(Dailies.dayNumber(now))
check("view shows today's challenge", view.name == today.name and view.pool == today.pool and view.enemies == today.enemies)
check("view day is the day of the cycle", view.day == Dailies.dayNumber(now) % count + 1)
check("view enemy power and reward", view.enemyPower == today.scale and view.reward.gems == 500 and view.reward.gold == 1000)

-- The gold: 1000 at least, or twice the best cleared stage's gold (Gabr's pick).
local Campaign = require(Shared.Progression.Campaign)
check("reward with no stage cleared", DailyChallenge.reward(0).gold == 1000 and DailyChallenge.reward(0).gems == 500)
local last = Campaign[#Campaign]
check("reward late in the campaign is twice the stage gold",
	DailyChallenge.reward(#Campaign).gold == math.max(1000, 2 * last.rewards.gold) and DailyChallenge.reward(#Campaign).gems == 500)
check("reward is 1000 or twice the stage gold at every stage", (function()
	for i = 1, #Campaign do
		if DailyChallenge.reward(i).gold ~= math.max(1000, 2 * Campaign[i].rewards.gold) then
			return false
		end
	end
	return true
end)())
check("view shows the scaled reward", DailyChallenge.view(Dailies.new(), os.time(), #Campaign).reward.gold == DailyChallenge.reward(#Campaign).gold)
check("view trait", if today.trait then view.trait.name == Traits.LIST[today.trait].name and view.trait.text == Traits.LIST[today.trait].text else view.trait == nil)
check("view has no answer, kind or start", view.answer == nil and view.kind == nil and view.start == nil)
for _, v in view do
	check("view sends nothing that is the answer", v ~= today.answer)
end
check("view not solved yet", not view.solved)
local won = Dailies.new()
DailyChallenge.claim(won, Dailies.dayNumber(now))
check("view shows solved", DailyChallenge.view(won, now).solved)
check("view resets tomorrow", not DailyChallenge.view(won, now + 86400).solved and DailyChallenge.view(won, now).resetIn == 86400 - 60)

-- The Units page's copy of the pool (Progression/ChallengeTeam).
local ChallengeTeam = require(Shared.Progression.ChallengeTeam)
check("the page shows the power the server fights with", ChallengeTeam.POWER == DailyChallenge.POWER)
for i, e in LIST do
	local heroes, n = ChallengeTeam.heroes(e.pool), 0
	for id, h in heroes do
		n += 1
		check("challenge " .. i .. " pool hero " .. id, table.find(e.pool, id) ~= nil and h.id == id and h.mult == DailyChallenge.POWER)
	end
	check("challenge " .. i .. " shows 10 heroes", n == 10)
	check("challenge " .. i .. ": a team the page lets fight is one the server takes", ChallengeTeam.ready(e.answer) and Rules.validTeam(e.answer, heroes, ChallengeTeam.SIZE))
end
check("4 heroes can't fight", not ChallengeTeam.ready({ Front = { "Guard" }, Back = { "Pyre", "Mason", "Sniper" } }))

if fails > 0 then
	error(fails .. " Daily Challenge checks failed")
end
print("Daily Challenge checks passed")
