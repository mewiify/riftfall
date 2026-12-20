--!strict
-- Guild weekly goals: pure rules shared by the server and the client (server side in
-- ServerScriptService/Server/GuildGoals.luau). Every number here is an example until it gets an OK.
--
-- Each guild gets GOALS_PER_WEEK goals a week, picked from POOL by the week number and the guild id,
-- so every server picks the same ones. Members fill them together with normal play (the server
-- reports wins, combos, Tower floors and Boss fights). A member who added to a finished goal can
-- collect its reward once that week. Everything is kept in the guild's own record (guild.goals),
-- never in the player's save.
-- The week starts Monday at Dailies.RESET_HOUR_UTC, the same hour daily tasks reset.

local Dailies = require(script.Parent.Parent:WaitForChild("Progression"):WaitForChild("Dailies"))

local GuildGoals = {}

GuildGoals.GOALS_PER_WEEK = 3
GuildGoals.REWARD_COINS = 50 -- guild coins per goal for each member who helped (example)
GuildGoals.FLUSH_SECONDS = 60 -- how often a server writes its members' progress to the guild record
GuildGoals.CLAIMS_PER_MINUTE = 10 -- claim calls a player may make a minute
GuildGoals.MAX_ID_LENGTH = 32

export type GoalDef = { id: string, text: string, stat: string, goal: number }

-- Stats the server reports (see battleStats): "win" (any won battle), "combo" (player combo hits),
-- "tower" (a Tower floor cleared), "boss" (a Boss Challenge fight, won or lost).
GuildGoals.POOL = {
	{ id = "win200", text = "Win 200 battles", stat = "win", goal = 200 },
	{ id = "win400", text = "Win 400 battles", stat = "win", goal = 400 },
	{ id = "combo800", text = "Land 800 combos", stat = "combo", goal = 800 },
	{ id = "combo1500", text = "Land 1,500 combos", stat = "combo", goal = 1500 },
	{ id = "tower40", text = "Clear 40 Tower floors", stat = "tower", goal = 40 },
	{ id = "boss25", text = "Fight the Boss Challenge 25 times", stat = "boss", goal = 25 },
} :: { GoalDef }

local byId: { [string]: GoalDef } = {}
local stats: { [string]: boolean } = {}
for _, def in GuildGoals.POOL do
	byId[def.id] = def
	stats[def.stat] = true
end
GuildGoals.byId = byId
GuildGoals.STATS = stats

-- What the guild record keeps under guild.goals. Keys are goal ids and user ids as strings.
export type State = {
	week: number,
	ids: { string }, -- this week's goals
	progress: { [string]: number }, -- goal id -> guild total
	contrib: { [string]: { [string]: number } }, -- user id -> goal id -> amount that member added
	claimed: { [string]: { [string]: boolean } }, -- user id -> goal id -> true once collected
}

-- Weeks since 1970, starting Monday at the daily reset hour (1970-01-01 was a Thursday).
function GuildGoals.weekNumber(now: number): number
	return (now - Dailies.RESET_HOUR_UTC * 3600 + 3 * 86400) // (7 * 86400)
end

function GuildGoals.secondsToReset(now: number): number
	return (GuildGoals.weekNumber(now) + 1) * 7 * 86400 - 3 * 86400 + Dailies.RESET_HOUR_UTC * 3600 - now
end

-- A number from a guild id, the same on every server.
local function hash(text: string): number
	local h = 5381
	for i = 1, #text do
		h = (h * 33 + string.byte(text, i)) % 2147483647
	end
	return h
end

-- The same small seeded generator Dailies uses.
local function generator(seed: number): () -> number
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	for _ = 1, 6 do
		state = (state * 48271) % 2147483647
	end
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- This week's goal ids for a guild: never two goals that count the same stat.
function GuildGoals.pick(week: number, guildId: string): { string }
	local rand = generator((hash(guildId) + week * 7919) % 2147483647)
	local used: { [string]: boolean } = {}
	local ids = {}
	for _ = 1, GuildGoals.GOALS_PER_WEEK do
		local choices = {}
		for _, def in GuildGoals.POOL do
			if not used[def.stat] then
				table.insert(choices, def)
			end
		end
		if #choices == 0 then
			break
		end
		local def = choices[math.floor(rand() * #choices) + 1]
		used[def.stat] = true
		table.insert(ids, def.id)
	end
	return ids
end

function GuildGoals.fresh(week: number, guildId: string): State
	return { week = week, ids = GuildGoals.pick(week, guildId), progress = {}, contrib = {}, claimed = {} }
end

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = copy(v)
	end
	return out
end
GuildGoals.copy = copy

-- The goals for `week`: the saved state if it is this week's (with missing parts filled in), else
-- a fresh week. Old or broken data is replaced.
function GuildGoals.roll(saved: any, week: number, guildId: string): State
	if type(saved) ~= "table" or saved.week ~= week or type(saved.ids) ~= "table" then
		return GuildGoals.fresh(week, guildId)
	end
	if type(saved.progress) ~= "table" then
		saved.progress = {}
	end
	if type(saved.contrib) ~= "table" then
		saved.contrib = {}
	end
	if type(saved.claimed) ~= "table" then
		saved.claimed = {}
	end
	return saved :: State
end

-- What one finished battle adds. Modes are the ones DailyRewards.battleEnded gets.
function GuildGoals.battleStats(mode: string, result: string, summary: { any }?): { [string]: number }
	local out: { [string]: number } = {}
	if mode == "tutorial" or result == "quit" then
		return out
	end
	if result == "win" then
		out.win = 1
		if mode == "tower" then
			out.tower = 1
		end
	end
	if mode == "boss" then
		out.boss = 1
	end
	local combos = 0
	for _, row in (summary or {}) :: { any } do
		if type(row) == "table" and row.side == "P" and type(row.combos) == "number" then
			combos += row.combos
		end
	end
	if combos > 0 then
		out.combo = combos
	end
	return out
end

-- Adds one member's amount of a stat. Only what fits under a goal counts (and counts as theirs).
-- Returns whether anything moved and whether a goal was finished by it.
function GuildGoals.add(state: State, userKey: string, stat: string, amount: number): (boolean, boolean)
	local moved, finished = false, false
	if amount <= 0 then
		return false, false
	end
	for _, id in state.ids do
		local def = byId[id]
		local have = state.progress[id] or 0
		if def and def.stat == stat and have < def.goal then
			local added = math.min(def.goal - have, amount)
			state.progress[id] = have + added
			local mine = state.contrib[userKey] or {}
			state.contrib[userKey] = mine
			mine[id] = (mine[id] or 0) + added
			moved = true
			if have + added >= def.goal then
				finished = true
			end
		end
	end
	return moved, finished
end

-- Adds a server's batch: user id -> stat -> amount. Only current members count. Members go in
-- user id order so the result never depends on table order. Does not change `batch`.
function GuildGoals.applyBatch(state: State, batch: { [string]: { [string]: number } }, members: { [string]: any }): (boolean, boolean)
	local keys = {}
	for userKey in batch do
		if members[userKey] ~= nil then
			table.insert(keys, userKey)
		end
	end
	table.sort(keys)
	local moved, finished = false, false
	for _, userKey in keys do
		local statNames = {}
		for stat in batch[userKey] do
			table.insert(statNames, stat)
		end
		table.sort(statNames)
		for _, stat in statNames do
			local m, f = GuildGoals.add(state, userKey, stat, batch[userKey][stat])
			moved = moved or m
			finished = finished or f
		end
	end
	return moved, finished
end

local function isThisWeek(state: State, goalId: string): boolean
	for _, id in state.ids do
		if id == goalId then
			return true
		end
	end
	return false
end

function GuildGoals.isDone(state: State, goalId: string): boolean
	local def = byId[goalId]
	return def ~= nil and (state.progress[goalId] or 0) >= def.goal
end

-- Collects one goal for one member. Returns the guild coins, or nil and a reason.
function GuildGoals.claim(state: State, userKey: string, goalId: string, isMember: boolean): (number?, string?)
	if not isMember then
		return nil, "You're not in this guild"
	elseif not byId[goalId] or not isThisWeek(state, goalId) then
		return nil, "No such goal this week"
	elseif not GuildGoals.isDone(state, goalId) then
		return nil, "Not finished yet"
	elseif ((state.contrib[userKey] or {})[goalId] or 0) <= 0 then
		return nil, "Help with this goal to collect it"
	elseif (state.claimed[userKey] or {})[goalId] then
		return nil, "Already collected"
	end
	local mine = state.claimed[userKey] or {}
	state.claimed[userKey] = mine
	mine[goalId] = true
	return GuildGoals.REWARD_COINS, nil
end

-- Checks a claim argument from the client: a goal id string, or nil.
function GuildGoals.goalArg(arg: any): string?
	if type(arg) ~= "string" or #arg == 0 or #arg > GuildGoals.MAX_ID_LENGTH or not byId[arg] then
		return nil
	end
	return arg
end

-- What the client draws, for one member.
function GuildGoals.view(state: State, userKey: string, now: number): { [string]: any }
	local goals = {}
	local hasClaim = false
	for _, id in state.ids do
		local def = byId[id]
		if def then
			local progress = math.min(def.goal, state.progress[id] or 0)
			local mine = (state.contrib[userKey] or {})[id] or 0
			local claimed = (state.claimed[userKey] or {})[id] == true
			local canClaim = progress >= def.goal and mine > 0 and not claimed
			hasClaim = hasClaim or canClaim
			table.insert(goals, {
				id = id,
				text = def.text,
				goal = def.goal,
				progress = progress,
				done = progress >= def.goal,
				mine = mine,
				claimed = claimed,
				canClaim = canClaim,
				coins = GuildGoals.REWARD_COINS,
			})
		end
	end
	return { week = state.week, goals = goals, hasClaim = hasClaim, resetIn = GuildGoals.secondsToReset(now) }
end

return GuildGoals
