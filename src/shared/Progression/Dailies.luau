--!strict
-- Daily tasks (D-016, Earl's pick A1) and the 28-day login calendar (Earl's pick, 2026-12-17).
-- Pure rules: the server keeps the save and pays. Every number here is a placeholder until playtests.
--
-- Daily tasks: 3 a day, any mode, 1,335 gems each, one free swap a day. Not banked: unfinished
-- tasks are gone at the reset (banked dailies were rejected).
-- Login calendar: one claim per day you log in, 28 days, then it starts over. Missed days are
-- not lost: the calendar only moves when you claim. Every 7th day pays more.
-- Reset: one time for everyone (pick C1), RESET_HOUR_UTC.

local Dailies = {}

Dailies.RESET_HOUR_UTC = 5 -- 05:00 UTC = midnight US Eastern (1 AM in summer)
Dailies.TASKS_PER_DAY = 3
Dailies.TASK_GEMS = 1335 -- Earl 2026-12-18: daily tasks worth about 40 summons a day (3 x 1,335)
Dailies.SWAPS_PER_DAY = 1

export type TaskDef = {
	id: string,
	text: string,
	stat: string, -- what the server reports with Dailies.record
	goal: number,
	needs: string?, -- "tower" or "boss": only offered once that mode is open
}

-- Stats the server reports: "win" (any won battle), "combo" (player hits with a combo bonus),
-- "tower" / "boss" (a finished fight there, won or lost), "levelUp", "collect" (offline rewards).
Dailies.POOL = {
	{ id = "win3", text = "Win 3 battles", stat = "win", goal = 3 },
	{ id = "win6", text = "Win 6 battles", stat = "win", goal = 6 },
	{ id = "combo5", text = "Land 5 combos", stat = "combo", goal = 5 },
	{ id = "combo15", text = "Land 15 combos", stat = "combo", goal = 15 },
	{ id = "levelUp3", text = "Level up heroes 3 times", stat = "levelUp", goal = 3 },
	{ id = "collect", text = "Collect offline rewards", stat = "collect", goal = 1 },
	{ id = "tower", text = "Fight a Tower floor", stat = "tower", goal = 1, needs = "tower" },
	{ id = "boss", text = "Fight the Boss Challenge", stat = "boss", goal = 1, needs = "boss" },
} :: { TaskDef }

local byId: { [string]: TaskDef } = {}
for _, def in Dailies.POOL do
	byId[def.id] = def
end
Dailies.byId = byId

export type Reward = { gems: number, cores: number }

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
}

function Dailies.new(): Save
	return { day = 0, tasks = {}, swaps = 0, calCount = 0, calDay = 0 }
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
	return save
end

-- Days since 1970, counted from the shared reset time.
function Dailies.dayNumber(now: number): number
	return (now - Dailies.RESET_HOUR_UTC * 3600) // 86400
end

function Dailies.secondsToReset(now: number): number
	return (Dailies.dayNumber(now) + 1) * 86400 + Dailies.RESET_HOUR_UTC * 3600 - now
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

-- Adds progress. Returns true if any task moved.
function Dailies.record(save: Save, stat: string, amount: number?): boolean
	local moved = false
	for _, task in save.tasks do
		local def = byId[task.id]
		if def and def.stat == stat and not task.claimed and task.progress < def.goal then
			task.progress = math.min(def.goal, task.progress + (amount or 1))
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
	return Dailies.TASK_GEMS, nil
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

-- Collects every finished task and today's calendar day.
function Dailies.claimAll(save: Save, day: number): Reward
	local total = { gems = 0, cores = 0 }
	for i in save.tasks do
		local gems = Dailies.claimTask(save, i)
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
	if Dailies.calendarReady(save, day) then
		return true
	end
	for _, task in save.tasks do
		if not task.claimed and Dailies.isDone(task) then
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
	return {
		tasks = tasks,
		swapsLeft = math.max(0, Dailies.SWAPS_PER_DAY - save.swaps),
		calendar = CALENDAR,
		calSlot = Dailies.calendarSlot(save),
		calReady = Dailies.calendarReady(save, day),
		calCount = save.calCount,
		resetIn = Dailies.secondsToReset(now),
		hasClaim = Dailies.hasClaim(save, day),
	}
end

return Dailies
