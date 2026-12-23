--!strict
-- Daily tasks (D-016, Earl's pick A1) and the 28-day login calendar (Earl's pick, 2026-12-17).
-- Pure rules: the server keeps the save and pays. Every number here is a placeholder until playtests.
--
-- Daily tasks: 5 a day, any mode, 800 gems each, one free swap a day (Gabr 2026-12-19: 5 at 800, about the
-- same gems a day as 3 at 1,335). Finishing all of a day's tasks pays a bonus (gold and Rift Cores) once.
-- Not banked: unfinished tasks are gone at the reset (banked dailies were rejected).
-- Login calendar: one claim per day you log in, 28 days, then it starts over. Missed days are
-- not lost: the calendar only moves when you claim. Every 7th day pays more.
-- Reset: one time for everyone (pick C1), RESET_HOUR_UTC.
-- Weekly goals: the same 5 goals every week, gems each, reset on Monday at RESET_HOUR_UTC.
-- Kept in the daily save (Gabr 2026-12-19: "Inside the daily save"), so no new save key.

local Dailies = {}

Dailies.RESET_HOUR_UTC = 5 -- 05:00 UTC = midnight US Eastern (1 AM in summer)
Dailies.TASKS_PER_DAY = 5
Dailies.TASK_GEMS = 800 -- Gabr 2026-12-19: 5 x 800 = 4,000 a day, close to Earl's 3 x 1,335 (about 40 summons a day)
Dailies.ALL_DONE = { gems = 0, cores = 6, gold = 2000 } -- the bonus for finishing every task of a day (Gabr's pick; cores 2 -> 6, Gabr 2026-12-20, example)
Dailies.SWAPS_PER_DAY = 1
Dailies.WEEKLY_GEMS = 2000 -- example number: 5 goals a week, about 25 summons each week in all

export type TaskDef = {
	id: string,
	text: string,
	stat: string, -- what the server reports with Dailies.record
	goal: number,
	needs: string?, -- "tower", "boss", "challenge" or "newStage": only offered while the player can do it
}

-- Stats the server reports: "win" (any won battle), "combo" (player hits with a combo bonus),
-- "tower" / "boss" (a finished fight there, won or lost), "levelUp", "collect" (offline rewards),
-- "challenge" (a finished Daily Challenge fight), "summon" (heroes summoned), "newStage" (a campaign stage
-- cleared for the first time), "flawless" (a won battle where no hero of the player's fell).
Dailies.POOL = {
	{ id = "win3", text = "Win 3 battles", stat = "win", goal = 3 },
	{ id = "win6", text = "Win 6 battles", stat = "win", goal = 6 },
	{ id = "combo5", text = "Land 5 combos", stat = "combo", goal = 5 },
	{ id = "combo15", text = "Land 15 combos", stat = "combo", goal = 15 },
	{ id = "levelUp3", text = "Level up heroes 3 times", stat = "levelUp", goal = 3 },
	{ id = "collect", text = "Collect offline rewards", stat = "collect", goal = 1 },
	{ id = "tower", text = "Fight a Tower floor", stat = "tower", goal = 1, needs = "tower" },
	{ id = "boss", text = "Fight the Boss Challenge", stat = "boss", goal = 1, needs = "boss" },
	{ id = "challenge", text = "Play the Daily Challenge", stat = "challenge", goal = 1, needs = "challenge" },
	{ id = "summon", text = "Summon a hero", stat = "summon", goal = 1 },
	{ id = "newStage", text = "Clear a new campaign stage", stat = "newStage", goal = 1, needs = "newStage" },
	{ id = "flawless", text = "Win without losing a hero", stat = "flawless", goal = 1 },
} :: { TaskDef }

-- The same 5 goals every week. "dailyTask" counts each daily task the player collects.
Dailies.WEEKLY = {
	{ id = "weekWin", text = "Win 40 battles", stat = "win", goal = 40 },
	{ id = "weekCombo", text = "Land 300 combos", stat = "combo", goal = 300 }, -- was 100, done in one session (Earl, 2026-12-23)
	{ id = "weekLevel", text = "Level up heroes 20 times", stat = "levelUp", goal = 20 },
	{ id = "weekTasks", text = "Collect 15 daily tasks", stat = "dailyTask", goal = 15 },
	{ id = "weekCollect", text = "Collect offline rewards 7 times", stat = "collect", goal = 7 },
} :: { TaskDef }

local weeklyById: { [string]: TaskDef } = {}
for _, def in Dailies.WEEKLY do
	weeklyById[def.id] = def
end
Dailies.weeklyById = weeklyById

local byId: { [string]: TaskDef } = {}
for _, def in Dailies.POOL do
	byId[def.id] = def
end
Dailies.byId = byId

export type Reward = { gems: number, cores: number, gold: number? }

-- 28 login days. Every 7th day is the big one.
Dailies.CALENDAR_DAYS = 28
local BIG_DAYS: { [number]: Reward } = {
	[7] = { gems = 2000, cores = 0 },
	[14] = { gems = 1800, cores = 5 },
	[21] = { gems = 2000, cores = 0 },
	[28] = { gems = 3000, cores = 0 },
}
local CALENDAR: { Reward } = {}
for day = 1, Dailies.CALENDAR_DAYS do
	CALENDAR[day] = BIG_DAYS[day] or { gems = 800, cores = 0 } -- Earl 2026-12-18: about 10 summons a login day on average
end
Dailies.CALENDAR = CALENDAR

export type Task = { id: string, progress: number, claimed: boolean }
export type Save = {
	day: number, -- the day number the tasks belong to (0 = never rolled)
	tasks: { Task },
	swaps: number, -- swaps used today
	calCount: number, -- calendar days claimed, all time
	calDay: number, -- the day number of the last calendar claim
	week: number, -- the week number the weekly goals belong to (0 = never rolled)
	weekly: { Task }, -- this week's goals, in the order of Dailies.WEEKLY
	bonusDay: number, -- the day number the all-done bonus was last paid (0 = never; Gabr's OK 2026-12-19)
	challengeDay: number, -- the day number of the last Daily Challenge win that paid (-1 = never; server/DailyChallenge)
}

function Dailies.new(): Save
	return { day = 0, tasks = {}, swaps = 0, calCount = 0, calDay = 0, week = 0, weekly = {}, bonusDay = 0, challengeDay = -1 }
end

-- Fills in anything an older or missing save lacks.
function Dailies.fix(save: any): Save
	if typeof(save) ~= "table" then
		return Dailies.new()
	end
	local fresh = Dailies.new() :: any
	for k, v in fresh do
		if typeof(save[k]) ~= typeof(v) then
			save[k] = v
		end
	end
	-- Drop tasks whose id left the pool in an update. view() leaves them out, so the rows the client
	-- numbers its claims and swaps by would no longer match save.tasks.
	local tasks = {}
	for _, task in save.tasks do
		if typeof(task) == "table" and byId[task.id] then
			table.insert(tasks, task)
		end
	end
	if #tasks ~= #save.tasks then
		save.tasks = tasks
	end
	return save
end

-- Days since 1970, counted from the shared reset time.
function Dailies.dayNumber(now: number): number
	return (now - Dailies.RESET_HOUR_UTC * 3600) // 86400
end

function Dailies.secondsToReset(now: number): number
	return (Dailies.dayNumber(now) + 1) * 86400 + Dailies.RESET_HOUR_UTC * 3600 - now
end

-- Weeks since 1970, each starting on Monday at the reset time. Day 0 (Jan 1, 1970) was a Thursday.
function Dailies.weekNumber(now: number): number
	return (Dailies.dayNumber(now) + 3) // 7
end

function Dailies.secondsToWeekReset(now: number): number
	return ((Dailies.weekNumber(now) + 1) * 7 - 3) * 86400 + Dailies.RESET_HOUR_UTC * 3600 - now
end

-- Starts this week's goals when the week has changed. Returns true if it did.
-- Within a week it keeps progress, even if the goal list was changed in an update.
function Dailies.refreshWeek(save: Save, week: number): boolean
	local old: { [string]: Task } = {}
	if save.week == week then
		for _, goal in save.weekly do
			if typeof(goal) == "table" and typeof(goal.id) == "string" then
				old[goal.id] = goal
			end
		end
	end
	local same = save.week == week and #save.weekly == #Dailies.WEEKLY
	local list: { Task } = {}
	for i, def in Dailies.WEEKLY do
		local was = old[def.id]
		if not (was and save.weekly[i] == was) then
			same = false
		end
		local progress = if was and typeof(was.progress) == "number" then math.clamp(was.progress, 0, def.goal) else 0
		table.insert(list, { id = def.id, progress = progress, claimed = was ~= nil and was.claimed == true })
	end
	if same then
		return false
	end
	save.week = week
	save.weekly = list
	return true
end

-- A small seeded generator so a player's tasks for a day are the same on every server.
local function generator(seed: number): () -> number
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	-- Nearby seeds (the next day, the next player) start almost equal, so their first numbers
	-- would be almost equal too. A few skipped steps spread them out.
	for _ = 1, 6 do
		state = (state * 48271) % 2147483647
	end
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- `open` says which modes the player can play, e.g. { tower = true }.
local function offered(open: { [string]: boolean }, skip: { [string]: boolean }): { TaskDef }
	local list = {}
	for _, def in Dailies.POOL do
		if (def.needs == nil or open[def.needs]) and not skip[def.id] then
			table.insert(list, def)
		end
	end
	return list
end

-- Never two tasks that count the same thing on one day.
local function pick(list: { TaskDef }, rand: () -> number, usedStats: { [string]: boolean }): TaskDef?
	local choices = {}
	for _, def in list do
		if not usedStats[def.stat] then
			table.insert(choices, def)
		end
	end
	if #choices == 0 then
		return nil
	end
	return choices[math.floor(rand() * #choices) + 1]
end

-- Rolls new tasks when the day has changed. Returns true if it did.
function Dailies.refresh(save: Save, day: number, seed: number, open: { [string]: boolean }): boolean
	if save.day == day then
		return false
	end
	save.day = day
	save.swaps = 0
	save.tasks = {}
	local rand = generator(seed * 7919 + day)
	local usedStats = {}
	local list = offered(open, {})
	for _ = 1, Dailies.TASKS_PER_DAY do
		local def = pick(list, rand, usedStats)
		if not def then
			break
		end
		usedStats[def.stat] = true
		table.insert(save.tasks, { id = def.id, progress = 0, claimed = false })
	end
	return true
end

-- Adds progress to daily tasks and weekly goals. Returns true if any of them moved.
function Dailies.record(save: Save, stat: string, amount: number?): boolean
	local moved = false
	for _, task in save.tasks do
		local def = byId[task.id]
		if def and def.stat == stat and not task.claimed and task.progress < def.goal then
			task.progress = math.min(def.goal, task.progress + (amount or 1))
			moved = true
		end
	end
	for _, goal in save.weekly or ({} :: { Task }) do
		local def = weeklyById[goal.id]
		if def and def.stat == stat and not goal.claimed and goal.progress < def.goal then
			goal.progress = math.min(def.goal, goal.progress + (amount or 1))
			moved = true
		end
	end
	return moved
end

function Dailies.isDone(task: Task): boolean
	local def = byId[task.id]
	return def ~= nil and task.progress >= def.goal
end

-- Pays one finished task. Returns the gems, or nil and a reason.
function Dailies.claimTask(save: Save, index: number): (number?, string?)
	local task = save.tasks[index]
	if not task then
		return nil, "No such task"
	elseif task.claimed then
		return nil, "Already collected"
	elseif not Dailies.isDone(task) then
		return nil, "Not finished yet"
	end
	task.claimed = true
	Dailies.record(save, "dailyTask", 1)
	return Dailies.TASK_GEMS, nil
end

function Dailies.isWeeklyDone(goal: Task): boolean
	local def = weeklyById[goal.id]
	return def ~= nil and goal.progress >= def.goal
end

-- Pays one finished weekly goal. Returns the gems, or nil and a reason.
function Dailies.claimWeekly(save: Save, index: number): (number?, string?)
	local goal = (save.weekly or {})[index]
	if not goal then
		return nil, "No such goal"
	elseif goal.claimed then
		return nil, "Already collected"
	elseif not Dailies.isWeeklyDone(goal) then
		return nil, "Not finished yet"
	end
	goal.claimed = true
	return Dailies.WEEKLY_GEMS, nil
end

-- Swaps one unfinished task for a different one.
function Dailies.swap(save: Save, index: number, seed: number, open: { [string]: boolean }): (boolean, string?)
	local task = save.tasks[index]
	if not task then
		return false, "No such task"
	elseif save.swaps >= Dailies.SWAPS_PER_DAY then
		return false, "No swaps left today"
	elseif Dailies.isDone(task) or task.claimed then
		return false, "That task is already done"
	end
	local skip, usedStats = {}, {}
	for i, other in save.tasks do
		skip[other.id] = true
		local def = byId[other.id]
		if def and i ~= index then
			usedStats[def.stat] = true
		end
	end
	local rand = generator(seed * 7919 + save.day * 31 + save.swaps + 1)
	-- A swap gives a different kind of task when it can (not "Land 5 combos" for "Land 15 combos").
	local ownDef = byId[task.id]
	local differentKind = table.clone(usedStats)
	if ownDef then
		differentKind[ownDef.stat] = true
	end
	local list = offered(open, skip)
	local def = pick(list, rand, differentKind) or pick(list, rand, usedStats)
	if not def then
		return false, "Nothing to swap to"
	end
	save.swaps += 1
	save.tasks[index] = { id = def.id, progress = 0, claimed = false }
	return true, nil
end

-- True when every one of today's tasks is finished and today's all-done bonus is not paid yet.
function Dailies.bonusReady(save: Save): boolean
	if #save.tasks == 0 or save.bonusDay >= save.day then
		return false
	end
	for _, task in save.tasks do
		if not Dailies.isDone(task) then
			return false
		end
	end
	return true
end

-- Pays today's all-done bonus once. Returns the reward, or nil and a reason.
function Dailies.claimBonus(save: Save): (Reward?, string?)
	if #save.tasks > 0 and save.bonusDay >= save.day then
		return nil, "Already collected"
	elseif not Dailies.bonusReady(save) then
		return nil, "Finish every task first"
	end
	save.bonusDay = save.day
	return table.clone(Dailies.ALL_DONE), nil
end

-- The calendar day (1-28) the next claim pays.
function Dailies.calendarSlot(save: Save): number
	return save.calCount % Dailies.CALENDAR_DAYS + 1
end

function Dailies.calendarReady(save: Save, day: number): boolean
	return save.calDay < day
end

function Dailies.claimCalendar(save: Save, day: number): (Reward?, string?)
	if not Dailies.calendarReady(save, day) then
		return nil, "Come back tomorrow"
	end
	local reward = CALENDAR[Dailies.calendarSlot(save)]
	save.calCount += 1
	save.calDay = day
	return table.clone(reward), nil
end

-- Collects every finished task, the all-done bonus, every finished weekly goal and today's calendar day.
function Dailies.claimAll(save: Save, day: number): Reward
	local total = { gems = 0, cores = 0, gold = 0 }
	for i in save.tasks do
		local gems = Dailies.claimTask(save, i)
		if gems then
			total.gems += gems
		end
	end
	local bonus = Dailies.claimBonus(save)
	if bonus then
		total.gems += bonus.gems
		total.cores += bonus.cores
		total.gold += bonus.gold or 0
	end
	-- After the daily tasks, so a task collected now can finish "Collect 15 daily tasks".
	for i in save.weekly or ({} :: { Task }) do
		local gems = Dailies.claimWeekly(save, i)
		if gems then
			total.gems += gems
		end
	end
	local reward = Dailies.claimCalendar(save, day)
	if reward then
		total.gems += reward.gems
		total.cores += reward.cores
	end
	return total
end

-- True when something can be collected now (for the red dot).
function Dailies.hasClaim(save: Save, day: number): boolean
	if Dailies.calendarReady(save, day) or Dailies.bonusReady(save) then
		return true
	end
	for _, task in save.tasks do
		if not task.claimed and Dailies.isDone(task) then
			return true
		end
	end
	for _, goal in save.weekly or ({} :: { Task }) do
		if not goal.claimed and Dailies.isWeeklyDone(goal) then
			return true
		end
	end
	return false
end

-- What the client draws.
function Dailies.view(save: Save, now: number): { [string]: any }
	local day = Dailies.dayNumber(now)
	local tasks = {}
	for _, task in save.tasks do
		local def = byId[task.id]
		if def then
			table.insert(tasks, {
				id = task.id,
				text = def.text,
				goal = def.goal,
				progress = task.progress,
				claimed = task.claimed,
				done = task.progress >= def.goal,
				gems = Dailies.TASK_GEMS,
			})
		end
	end
	local weekly = {}
	for _, goal in save.weekly or ({} :: { Task }) do
		local def = weeklyById[goal.id]
		if def then
			table.insert(weekly, {
				id = goal.id,
				text = def.text,
				goal = def.goal,
				progress = goal.progress,
				claimed = goal.claimed,
				done = goal.progress >= def.goal,
				gems = Dailies.WEEKLY_GEMS,
			})
		end
	end
	return {
		tasks = tasks,
		weekly = weekly,
		weekResetIn = Dailies.secondsToWeekReset(now),
		swapsLeft = math.max(0, Dailies.SWAPS_PER_DAY - save.swaps),
		bonus = { reward = Dailies.ALL_DONE, ready = Dailies.bonusReady(save), claimed = #save.tasks > 0 and save.bonusDay >= save.day },
		calendar = CALENDAR,
		calSlot = Dailies.calendarSlot(save),
		calReady = Dailies.calendarReady(save, day),
		calCount = save.calCount,
		resetIn = Dailies.secondsToReset(now),
		hasClaim = Dailies.hasClaim(save, day),
	}
end

return Dailies
