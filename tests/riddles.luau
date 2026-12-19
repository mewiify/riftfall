-- Checks for the Daily Riddle (src/shared/Progression/Riddles.luau). Run with the other rule checks:
-- lune run tests/lune/rules. Every riddle must be lost by Smart Auto and won by its solution.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local EnemyData = require(Shared.Combat.EnemyData)
local SmartAuto = require(Shared.Combat.SmartAuto)
local Dailies = require(Shared.Progression.Dailies)
local Riddles = require(Shared.Progression.Riddles)

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Plays a riddle. pick(battle, step) gives the choice at each decision, or nil for Smart Auto.
local function play(riddle, pick)
	local battle = BattleEngine.new(riddle.team, riddle.enemies, Riddles.battleOptions(riddle))
	local step = 0
	while true do
		local _, canAct = battle:startTurn()
		if canAct then
			local choice = nil
			if battle:needsChoice(false) then
				step += 1
				choice = pick(battle, step)
			end
			battle:resolveAction(choice)
		end
		local result = battle:endTurn()
		if result then
			return result, step
		end
	end
end

check("there are 30 riddles", #Riddles.LIST == 30)
local teams = {}
for i, riddle in Riddles.LIST do
	local name = "riddle " .. i
	local size = #riddle.team.Front + #riddle.team.Back
	check(name .. " team fits (2 front, 3 back)", #riddle.team.Front >= 1 and #riddle.team.Front <= 2 and #riddle.team.Back <= 3 and size >= 2)
	for _, row in { riddle.team.Front, riddle.team.Back } do
		for _, id in row do
			check(name .. " hero " .. id .. " exists and is not an event hero", HeroData[id] ~= nil and not (HeroData[id] :: any).event)
		end
	end
	for _, row in { riddle.enemies.Front, riddle.enemies.Back } do
		for _, id in row do
			check(name .. " enemy " .. id .. " exists", EnemyData[id] ~= nil)
		end
	end
	local key = table.concat(riddle.team.Front, ",") .. "|" .. table.concat(riddle.team.Back, ",")
	check(name .. " team is not used twice", not teams[key])
	teams[key] = true
	check(name .. " has a hint", #riddle.hint > 0)

	-- The solution wins, using every listed choice and no more.
	local result, steps = play(riddle, function(_, step)
		return riddle.solution[step]
	end)
	check(name .. " solution wins (got " .. result .. ")", result == "win")
	check(name .. " solution has one choice per decision", steps == #riddle.solution)
	-- Each listed choice was a real option when it was made (not a fallback).
	play(riddle, function(battle, step)
		local c = riddle.solution[step]
		check(name .. " choice " .. step .. " is allowed", c == 0 or table.find(battle:readyAbilities(battle.current), c) ~= nil)
		return c
	end)
	-- Smart Auto loses, so it is a riddle and not a free win.
	check(name .. " Smart Auto loses", (play(riddle, function() return nil end)) ~= "win")
	check(name .. " auto turned on loses", (function()
		local battle = BattleEngine.new(riddle.team, riddle.enemies, Riddles.battleOptions(riddle))
		while true do
			local _, canAct = battle:startTurn()
			if canAct then
				battle:resolveAction(if battle:needsChoice(true) then SmartAuto.choose(battle) else nil)
			end
			local r = battle:endTurn()
			if r then
				return r ~= "win"
			end
		end
	end)())
	-- Speed ties are fixed, so the same choices always give the same fight.
	check(name .. " speed ties go to the player", BattleEngine.new(riddle.team, riddle.enemies, Riddles.battleOptions(riddle)).tieFirst == "P")
end

-- One riddle a day, in turn.
local monday = 20444 -- day number of Monday 2025-12-22
local a = Riddles.forDay(monday)
local b = Riddles.forDay(monday + 1)
local c = Riddles.forDay(monday + 30)
check("next day is the next riddle", b == a % 30 + 1)
check("riddles repeat after 30 days", c == a)
check("day 0 is riddle 1", (Riddles.forDay(0)) == 1)

-- Paid once a day, kept in the daily save.
local save = Dailies.new()
check("new save has never won a riddle", save.riddleDay == -1)
check("first win pays", Riddles.claim(save, monday))
check("second win the same day does not pay", not Riddles.claim(save, monday))
check("an older day does not pay", not Riddles.claim(save, monday - 1))
check("next day pays again", Riddles.claim(save, monday + 1))
check("claim is saved", save.riddleDay == monday + 1)
check("locked after the day's claim", not Riddles.canPlay(save, monday + 1) and not Riddles.canPlay(save, monday))
check("open again the next day", Riddles.canPlay(save, monday + 2))

-- Old saves get the new field.
local old = { day = 5, tasks = {}, swaps = 0, calCount = 2, calDay = 4, week = 1, weekly = {} }
local fixed = Dailies.fix(old)
check("old save gets riddleDay -1", fixed.riddleDay == -1 and fixed.calCount == 2)
local bad = Dailies.fix({ riddleDay = "x" } :: any)
check("bad riddleDay is replaced", bad.riddleDay == -1)

-- The Rewards page view.
local now = monday * 86400 + 5 * 3600 + 60
local view = Riddles.view(Dailies.new(), now)
check("view shows today's riddle", view.number == (Riddles.forDay(monday)) and not view.solved)
check("view hint", view.hint == Riddles.LIST[view.number].hint)
local won = Dailies.new()
Riddles.claim(won, monday)
check("view shows solved", Riddles.view(won, now).solved)
check("view resets tomorrow", not Riddles.view(won, now + 86400).solved and Riddles.view(won, now).resetIn == 86400 - 60)

if fails > 0 then
	error(fails .. " riddle checks failed")
end
print("riddle checks passed")
