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
check("5 tasks", #s.tasks == Dailies.TASKS_PER_DAY and Dailies.TASKS_PER_DAY == 5)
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
	Dailies.refresh(x, d, 77, { tower = true, boss = true, challenge = true, newStage = true })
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
check("claim all = 5 tasks + day 1 + all-done bonus", total.gems == 5 * Dailies.TASK_GEMS + 800
	and total.gold == Dailies.ALL_DONE.gold and total.cores == Dailies.ALL_DONE.cores)
check("bonus paid once", a.bonusDay == day and not Dailies.bonusReady(a) and Dailies.claimBonus(a) == nil)
check("nothing left", not Dailies.hasClaim(a, day))

-- Old or broken save
local fixed = Dailies.fix({ day = 3 })
check("fix fills", fixed.day == 3 and fixed.calCount == 0 and typeof(fixed.tasks) == "table")
check("fix nil", Dailies.fix(nil).day == 0)

local v = Dailies.view(a, now)
check("view", #v.tasks == 5 and v.calSlot == 2 and v.swapsLeft == 1 and v.bonus.claimed and not v.bonus.ready)

-- The all-done bonus: only when every task is finished, once a day, back the next day.
do
	local b = Dailies.new()
	Dailies.refresh(b, day, 21, open)
	check("bonus not ready with nothing done", not Dailies.bonusReady(b) and Dailies.claimBonus(b) == nil)
	for i, t in b.tasks do
		if i < #b.tasks then
			Dailies.record(b, Dailies.byId[t.id].stat, 99)
		end
	end
	check("bonus not ready with one task left", not Dailies.bonusReady(b))
	local last = b.tasks[#b.tasks]
	Dailies.record(b, Dailies.byId[last.id].stat, 99)
	check("bonus ready when all are done, claimed or not", Dailies.bonusReady(b) and Dailies.hasClaim(b, day))
	local reward = Dailies.claimBonus(b)
	check("bonus pays 2,000 gold and 6 Rift Cores", reward ~= nil and reward.gold == 2000 and reward.cores == 6 and reward.gems == 0)
	check("bonus reward is a copy", reward ~= Dailies.ALL_DONE)
	check("bonus only once a day", Dailies.claimBonus(b) == nil)
	Dailies.refresh(b, day + 1, 21, open)
	check("bonus comes back the next day", not Dailies.bonusReady(b) and b.bonusDay == day)
	check("old save gets bonusDay 0", Dailies.fix({ day = 3 }).bonusDay == 0)
	check("no bonus with no tasks", not Dailies.bonusReady(Dailies.new()))
	-- 5 different kinds a day even when no mode is open (never two tasks that count the same thing)
	local kinds = {}
	for _, t in b.tasks do
		kinds[Dailies.byId[t.id].stat] = true
	end
	local n = 0
	for _ in kinds do
		n += 1
	end
	check("5 tasks of 5 kinds with nothing open", #b.tasks == 5 and n == 5)
	check("Daily Challenge task needs the challenge", Dailies.byId.challenge.needs == "challenge")
	check("new stage task needs the campaign", Dailies.byId.newStage.needs == "newStage")
end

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

-- Weekly goals (kept inside the daily save)
do
	local monday = 20444 * 86400 + 5 * 3600 -- 2025-12-22 05:00 UTC, a Monday (20,444 days after 1970-01-01)
	check("week starts on Monday at the reset", Dailies.weekNumber(monday) == Dailies.weekNumber(monday - 1) + 1)
	check("same week from Monday to Sunday", Dailies.weekNumber(monday + 7 * 86400 - 1) == Dailies.weekNumber(monday))
	check("week reset is within a week", Dailies.secondsToWeekReset(monday) == 7 * 86400 and Dailies.secondsToWeekReset(monday - 1) == 1)
	check("week reset lands on a reset hour", (monday + 3 * 86400 + Dailies.secondsToWeekReset(monday + 3 * 86400)) % 86400 == 5 * 3600)
	check("five weekly goals", #Dailies.WEEKLY == 5)
	local ids = {}
	for _, def in Dailies.WEEKLY do
		check("weekly goal has a goal " .. def.id, def.goal > 0 and not ids[def.id])
		ids[def.id] = true
	end

	local week = Dailies.weekNumber(monday)
	local w = Dailies.new()
	check("new save has no week", w.week == 0 and #w.weekly == 0)
	check("rolls the first week", Dailies.refreshWeek(w, week))
	check("five goals saved", #w.weekly == 5 and w.week == week)
	check("no reroll same week", not Dailies.refreshWeek(w, week))

	-- Progress counts the same stats as daily tasks
	Dailies.record(w, "win", 39)
	check("win progress", w.weekly[1].progress == 39 and not Dailies.isWeeklyDone(w.weekly[1]))
	check("can't claim early", Dailies.claimWeekly(w, 1) == nil)
	Dailies.record(w, "win", 5)
	check("progress stops at the goal", w.weekly[1].progress == 40)
	check("claim pays", Dailies.claimWeekly(w, 1) == Dailies.WEEKLY_GEMS)
	local again, why = Dailies.claimWeekly(w, 1)
	check("claim once", again == nil and why == "Already collected")
	Dailies.record(w, "win", 3)
	check("claimed goal stops counting", w.weekly[1].progress == 40)
	check("bad index", Dailies.claimWeekly(w, 0) == nil and Dailies.claimWeekly(w, 6) == nil and Dailies.claimWeekly(w, 0 / 0) == nil)
	check("unknown stat moves nothing", not Dailies.record(w, "nothing", 1))

	-- Collecting daily tasks counts toward "Collect 15 daily tasks"
	Dailies.refresh(w, day, 77, open)
	for _, t in w.tasks do
		t.progress = Dailies.byId[t.id].goal
	end
	for i in w.tasks do
		Dailies.claimTask(w, i)
	end
	check("collected tasks count", w.weekly[4].progress == 5)

	-- Same week keeps progress; a new week starts over
	Dailies.refreshWeek(w, week)
	check("same week keeps progress", w.weekly[4].progress == 5 and w.weekly[1].claimed)
	check("new week rolls", Dailies.refreshWeek(w, week + 1))
	check("new week starts over", w.weekly[1].progress == 0 and not w.weekly[1].claimed and w.weekly[4].progress == 0)

	-- A changed or broken list is mended without losing progress
	Dailies.record(w, "combo", 10)
	table.remove(w.weekly, 1)
	table.insert(w.weekly, 3 :: any)
	check("broken list is mended", Dailies.refreshWeek(w, week + 1))
	check("mended list keeps progress", #w.weekly == 5 and w.weekly[2].id == "weekCombo" and w.weekly[2].progress == 10)
	w.weekly[2].progress = 9999
	w.weekly[2] = { id = "weekCombo", progress = 9999, claimed = false }
	table.insert(w.weekly, { id = "gone", progress = 1, claimed = false })
	Dailies.refreshWeek(w, week + 1)
	check("mended list clamps progress and drops old goals", #w.weekly == 5 and w.weekly[2].progress == Dailies.weeklyById.weekCombo.goal)

	-- Claim all, red dot and the view
	local c = Dailies.new()
	Dailies.refreshWeek(c, week)
	Dailies.refresh(c, day, 5, open)
	c.calDay = day -- calendar already collected today
	Dailies.record(c, "collect", 7)
	check("red dot for a finished weekly goal", Dailies.hasClaim(c, day))
	local before = c.weekly[5].progress
	local total = Dailies.claimAll(c, day)
	check("claim all collects weekly goals", total.gems >= Dailies.WEEKLY_GEMS and c.weekly[5].claimed and before == 7)
	check("no red dot after claim all", not Dailies.hasClaim(c, day))
	local v = Dailies.view(c, monday)
	check("view lists weekly goals", #v.weekly == 5 and v.weekly[5].claimed and v.weekly[1].gems == Dailies.WEEKLY_GEMS and v.weekResetIn == 7 * 86400)

	-- Old saves without weekly goals
	local old = Dailies.fix({ day = 3, tasks = {}, swaps = 0, calCount = 1, calDay = 2 })
	check("fix adds weekly fields", old.week == 0 and typeof(old.weekly) == "table" and old.calCount == 1)
	check("old save rolls a week", Dailies.refreshWeek(old, week) and #old.weekly == 5)
	local nowWeekly = Dailies.fix({ week = "x", weekly = "y" })
	check("fix mends wrong types", nowWeekly.week == 0 and typeof(nowWeekly.weekly) == "table")
	-- Simulators that never roll a week still work
	local sim = Dailies.new()
	Dailies.refresh(sim, day, 9, open)
	check("record works with no week rolled", Dailies.record(sim, "win", 1) ~= nil)

	-- A task id removed in an update: view() hides it, so claims by row number must still hit the right task
	local gone = Dailies.fix({ day = day, tasks = { { id = "removedTask", progress = 0, claimed = false },
		{ id = "win3", progress = 3, claimed = false } }, swaps = 0, calCount = 0, calDay = 0, week = 0, weekly = {} })
	local goneView = Dailies.view(gone, now)
	check("fix drops unknown task ids", #gone.tasks == 1 and goneView.tasks[1].id == gone.tasks[1].id)
	check("claim by view row after a removed task", Dailies.claimTask(gone, 1) == Dailies.TASK_GEMS)
end
assert(fails == 0, fails .. " failed")
print("weekly goal checks passed")
