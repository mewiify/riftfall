--!strict
-- Guild weekly goals on the server (rules in Shared/Social/GuildGoals.luau).
-- Progress lives in the guild's own record (guild.goals in the RiftfallGuilds store), not in the
-- player's save. SocialServer.luau hands this module its guild helpers with GuildGoals.attach, and
-- DailyRewards.battleEnded reports each battle with GuildGoals.battleEnded.
--
-- Remote: the existing SocialRequest RemoteFunction (same rate limit and one-at-a-time lock as the
-- other social actions). Replies have the usual shape { ok, message, result, state }.
--   SocialRequest:InvokeServer("guildGoals")
--     result = { week, resetIn, hasClaim, goals = { { id, text, goal, progress, done, mine,
--                claimed, canClaim, coins } } }  (mine = what this player added)
--   SocialRequest:InvokeServer("claimGuildGoal", goalId: string)
--     ok = true, message = "+50 guild coins" when paid; ok = false and a reason otherwise.
-- The social state the Guild tab draws has the same "guildGoals" result in state.goals.
--
-- Writes: play is added up in memory per guild and written every FLUSH_SECONDS with one UpdateAsync
-- per guild (through SocialServer's updateGuild). A failed write keeps the batch and tries again
-- later, waiting longer after each failure. A claim writes the guild record first, then pays.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimit = require(script.Parent.RateLimit)
local Goals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Social"):WaitForChild("GuildGoals"))

local GuildGoals = {}

export type Deps = {
	guild: (Player) -> any, -- the player's guild record as this server last saw it, or nil
	updateGuild: (string, (any) -> any) -> any, -- UpdateAsync on a guild record (nil = no change)
	updateRecord: (number, (any) -> any) -> any, -- UpdateAsync on a player's social record
	pingGuild: (string) -> (), -- tells every server the guild changed
	now: (() -> number)?, -- tests only
	allow: ((Player) -> boolean)?, -- tests only: replaces the claim rate limit
	manual: boolean?, -- tests only: no flush loop
}

type Batch = { week: number, by: { [string]: { [string]: number } } }

local deps: Deps? = nil
local limit: ((Player) -> boolean)? = nil
local started = false
local pending: { [string]: Batch } = {} -- guild id -> play not yet written
local backoff: { [string]: { fails: number, at: number } } = {} -- guild id -> when to try again

local function now(): number
	local d = deps
	return if d and d.now then d.now() else os.time()
end

-- Adds a batch into pending (used to put a failed write back).
local function merge(id: string, batch: Batch)
	local into = pending[id]
	if not into or into.week ~= batch.week then
		if into and into.week > batch.week then
			return -- newer play is already waiting; last week's no longer counts
		end
		pending[id] = batch
		return
	end
	for userKey, statsOf in batch.by do
		local mine = into.by[userKey] or {}
		into.by[userKey] = mine
		for stat, amount in statsOf do
			mine[stat] = (mine[stat] or 0) + amount
		end
	end
end

-- Reports play, e.g. record(player, "win", 1). Never yields; written on the next flush.
function GuildGoals.record(player: Player, stat: string, amount: number)
	local d = deps
	if not d or not Goals.STATS[stat] or type(amount) ~= "number" or amount <= 0 then
		return
	end
	local guild = d.guild(player)
	if not guild then
		return
	end
	local week = Goals.weekNumber(now())
	local batch = pending[guild.id]
	if not batch or batch.week ~= week then
		batch = { week = week, by = {} }
		pending[guild.id] = batch :: Batch
	end
	local key = tostring(player.UserId)
	local mine = batch.by[key] or {}
	batch.by[key] = mine
	mine[stat] = (mine[stat] or 0) + amount
end

-- Call once when a battle ends (DailyRewards.battleEnded does). Never errors.
function GuildGoals.battleEnded(player: Player, mode: string, result: string, summary: { any }?)
	local ok, err = pcall(function()
		for stat, amount in Goals.battleStats(mode, result, summary) do
			GuildGoals.record(player, stat, amount)
		end
	end)
	if not ok then
		warn("Guild goals: could not count a battle", err)
	end
end

-- Writes one guild's waiting play. Returns false if the write failed (the play is kept).
function GuildGoals.flush(id: string): boolean
	local d = deps
	local batch = pending[id]
	if not d or not batch then
		return true
	end
	pending[id] = nil
	local week = Goals.weekNumber(now())
	if batch.week ~= week then
		return true -- play from last week no longer counts
	end
	local finished = false
	local ok, err = pcall(d.updateGuild, id, function(g): any
		-- May run more than once: it only reads `batch` and changes `g`.
		finished = false
		if type(g.members) ~= "table" then
			return nil
		end
		local state = Goals.roll(g.goals, week, id)
		local moved, done = Goals.applyBatch(state, batch.by, g.members)
		if not moved then
			return nil
		end
		finished = done
		g.goals = state
		return g
	end)
	if not ok then
		merge(id, batch)
		local fails = (if backoff[id] then backoff[id].fails else 0) + 1
		backoff[id] = { fails = fails, at = now() + math.min(300, 5 * 2 ^ fails) }
		warn("Guild goals: write failed, will retry", id, err)
		return false
	end
	backoff[id] = nil
	if finished then
		pcall(d.pingGuild, id) -- members everywhere see the Collect button
	end
	return true
end

-- Writes every guild's waiting play. `force` ignores the wait after a failure (server closing).
function GuildGoals.flushAll(force: boolean?)
	local ids = {}
	for id in pending do
		local wait = backoff[id]
		if force or not wait or wait.at <= now() then
			table.insert(ids, id)
		end
	end
	for _, id in ids do
		GuildGoals.flush(id)
	end
end

-- Remote actions ------------------------------------------------------------------------------

-- This week's goals as `player` sees them, or nil without a guild. Never yields or writes.
function GuildGoals.viewFor(player: Player): any
	local d = deps
	local guild = if d then d.guild(player) else nil
	if not guild then
		return nil
	end
	local week = Goals.weekNumber(now())
	local state = Goals.roll(Goals.copy(guild.goals), week, guild.id)
	local batch = pending[guild.id]
	if batch and batch.week == week then
		Goals.applyBatch(state, batch.by, guild.members) -- show this server's unwritten play too
	end
	return Goals.view(state, tostring(player.UserId), now())
end

local function view(player: Player, _arg: any): (boolean, any)
	local goals = GuildGoals.viewFor(player)
	if not goals then
		return false, "Join a guild first"
	end
	return true, goals
end

local function claim(player: Player, arg: any): (boolean, any)
	local d = deps :: Deps
	local goalId = Goals.goalArg(arg)
	if not goalId then
		return false, "Pick a goal"
	end
	local allow: ((Player) -> boolean)? = d.allow or limit
	if allow and not allow(player) then
		return false, "Slow down a little"
	end
	local guild = d.guild(player)
	if not guild then
		return false, "Join a guild first"
	end
	local id: string = guild.id
	GuildGoals.flush(id) -- so the player's latest play counts before the check
	local key = tostring(player.UserId)
	local week = Goals.weekNumber(now())
	local coins: number?, problem: string? = nil, nil
	d.updateGuild(id, function(g)
		coins, problem = nil, nil
		if type(g.members) ~= "table" then
			problem = "You're not in this guild"
			return nil
		end
		local state = Goals.roll(g.goals, week, id)
		coins, problem = Goals.claim(state, key, goalId, g.members[key] ~= nil)
		if not coins then
			return nil
		end
		g.goals = state
		return g
	end)
	if not coins then
		return false, problem or "Try again"
	end
	local amount = coins :: number
	local paid = pcall(d.updateRecord, player.UserId, function(r)
		r.coins = (r.coins or 0) + amount
		return r
	end)
	if not paid then
		-- Give the claim back so the player can try again.
		pcall(d.updateGuild, id, function(g): any
			local state = g.goals
			if type(state) ~= "table" or state.week ~= week or type(state.claimed) ~= "table" or not state.claimed[key] then
				return nil
			end
			state.claimed[key][goalId] = nil
			return g
		end)
		return false, "Something went wrong, try again"
	end
	return true, `+{amount} guild coins`
end

-- Called once by SocialServer: adds the "guildGoals" and "claimGuildGoal" actions and starts the
-- flush loop.
function GuildGoals.attach(actions: { [string]: (Player, any) -> (boolean, any) }, d: Deps)
	deps = d
	actions.guildGoals = view
	actions.claimGuildGoal = claim
	if d.manual or started then
		return
	end
	started = true
	limit = RateLimit.new(Goals.CLAIMS_PER_MINUTE, 60)
	task.spawn(function()
		while true do
			task.wait(Goals.FLUSH_SECONDS)
			local ok, err = pcall(function()
				GuildGoals.flushAll(false)
			end)
			if not ok then
				warn("Guild goals: flush failed", err)
			end
		end
	end)
	game:BindToClose(function()
		pcall(GuildGoals.flushAll, true)
	end)
end

-- Tests only: forget everything this server holds.
function GuildGoals.reset()
	pending = {}
	backoff = {}
end

return GuildGoals
