-- Checks for src/shared/Progression/Dailies.luau. Run with the other rule checks: lune run tests/lune/rules
local Dailies = require("../src/shared/Progression/Dailies")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

local open = { tower = false, boss = false }
local now = 1797500000
local day = Dailies.dayNumber(now)

-- Reset time
check("reset is within a day", Dailies.secondsToReset(now) > 0 and Dailies.secondsToReset(now) <= 86400)
check("day changes at reset", Dailies.dayNumber(now + Dailies.secondsToReset(now)) == day + 1)
check("day same just before reset", Dailies.dayNumber(now + Dailies.secondsToReset(now) - 1) == day)
check("reset at 05:00 UTC", (now + Dailies.secondsToReset(now)) % 86400 == 5 * 3600)

-- Rolling tasks
local s = Dailies.new()
check("rolls on first day", Dailies.refresh(s, day, 123, open))
check("3 tasks", #s.tasks == 3)
check("no reroll same day", not Dailies.refresh(s, day, 123, open))
local stats = {}
for _, t in s.tasks do
	local def = Dailies.byId[t.id]
	check("no locked modes " .. t.id, def.needs == nil)
	check("distinct stats " .. t.id, not stats[def.stat])
	stats[def.stat] = true
end
local same = Dailies.new()
Dailies.refresh(same, day, 123, open)
for i = 1, 3 do
	check("same seed same tasks", same.tasks[i].id == s.tasks[i].id)
end

-- Progress and claims
local first = s.tasks[1]
local def = Dailies.byId[first.id]
check("claim before done fails", Dailies.claimTask(s, 1) == nil)
check("record moves", Dailies.record(s, def.stat, 100))
check("progress capped", first.progress == def.goal)
check("record on full does nothing", not Dailies.record(s, def.stat, 1))
check("claim pays a task", Dailies.claimTask(s, 1) == Dailies.TASK_GEMS)
check("double claim fails", Dailies.claimTask(s, 1) == nil)

-- Swap
local unfinished = 2
local oldId = s.tasks[unfinished].id
local ok = Dailies.swap(s, unfinished, 123, open)
check("swap works", ok and s.tasks[unfinished].id ~= oldId)
check("second swap refused", not Dailies.swap(s, 3, 123, open))
check("swap keeps distinct stats", Dailies.byId[s.tasks[2].id].stat ~= Dailies.byId[s.tasks[3].id].stat and Dailies.byId[s.tasks[2].id].stat ~= Dailies.byId[s.tasks[1].id].stat)
local done = Dailies.new()
Dailies.refresh(done, day, 5, open)
Dailies.record(done, Dailies.byId[done.tasks[1].id].stat, 99)
check("can't swap a finished task", not Dailies.swap(done, 1, 5, open))

-- Not banked: new day wipes unfinished tasks
Dailies.record(s, Dailies.byId[s.tasks[3].id].stat, 99)
check("new day rerolls", Dailies.refresh(s, day + 1, 123, open))
check("new day progress fresh", s.tasks[1].progress == 0 and s.swaps == 0)

-- Tower/boss tasks appear once open
local seen = {}
for d = 1, 300 do
	local x = Dailies.new()
	Dailies.refresh(x, d, 77, { tower = true, boss = true })
	for _, t in x.tasks do
		seen[t.id] = true
	end
end
for _, d in Dailies.POOL do
	check("pool item shows up " .. d.id, seen[d.id] == true)
end

-- Calendar
local c = Dailies.new()
check("calendar ready day 1", Dailies.calendarReady(c, day))
local r = Dailies.claimCalendar(c, day)
check("day 1 pays 800", r ~= nil and r.gems == 800)
check("only once a day", Dailies.claimCalendar(c, day) == nil)
check("missed days not lost", Dailies.calendarSlot(c) == 2)
local r2 = Dailies.claimCalendar(c, day + 5)
check("after gap pays day 2", r2 ~= nil and r2.gems == 800 and c.calCount == 2)
for i = 3, 7 do
	r = Dailies.claimCalendar(c, day + 5 + i)
end
check("day 7 big", r ~= nil and r.gems == 2000)
for i = 8, 28 do
	r = Dailies.claimCalendar(c, day + 100 + i)
end
check("day 28 big", r ~= nil and r.gems == 3000)
check("wraps to day 1", Dailies.calendarSlot(c) == 1)
local month = 0
for _, reward in Dailies.CALENDAR do
	month += reward.gems
end
print("calendar gems per 28 login days: " .. month)

-- Claim all
local a = Dailies.new()
Dailies.refresh(a, day, 9, open)
for _, t in a.tasks do
	Dailies.record(a, Dailies.byId[t.id].stat, 99)
end
check("has claim", Dailies.hasClaim(a, day))
local total = Dailies.claimAll(a, day)
check("claim all = 3 tasks + day 1", total.gems == 3 * Dailies.TASK_GEMS + 800)
check("nothing left", not Dailies.hasClaim(a, day))

-- Old or broken save
local fixed = Dailies.fix({ day = 3 })
check("fix fills", fixed.day == 3 and fixed.calCount == 0 and typeof(fixed.tasks) == "table")
check("fix nil", Dailies.fix(nil).day == 0)

local v = Dailies.view(a, now)
check("view", #v.tasks == 3 and v.calSlot == 2 and v.swapsLeft == 1)

print(if fails == 0 then "all dailies checks passed" else fails .. " failed")

-- Tasks change from day to day (the first task once stayed the same all year)
for _, seed in { 1, 264729534, 99999, 123 } do
	local firsts = {}
	local kinds = 0
	for d = day, day + 29 do
		local x = Dailies.new()
		Dailies.refresh(x, d, seed, open)
		if not firsts[x.tasks[1].id] then
			firsts[x.tasks[1].id] = true
			kinds += 1
		end
	end
	check("first task varies for seed " .. seed, kinds >= 3)
end

-- A swap gives a different kind of task
for seed = 1, 40 do
	local x = Dailies.new()
	Dailies.refresh(x, day, seed, open)
	local before = Dailies.byId[x.tasks[2].id].stat
	Dailies.swap(x, 2, seed, open)
	check("swap changes kind " .. seed, Dailies.byId[x.tasks[2].id].stat ~= before)
end
assert(fails == 0, fails .. " failed")
print("new checks passed")
