-- Checks for guild weekly goals: the rules (src/shared/Social/GuildGoals.luau) and the server side
-- (src/server/GuildGoals.luau) with a fake guild store. Run with the other rule checks: lune run tests/lune/rules
local Goals = require("../src/shared/Social/GuildGoals")
local Server = require(game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("GuildGoals"))
local Dailies = require("../src/shared/Progression/Dailies")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

local now = 1797500000
local week = Goals.weekNumber(now)

-- Week reset -------------------------------------------------------------------------------------
local toReset = Goals.secondsToReset(now)
check("reset is within a week", toReset > 0 and toReset <= 7 * 86400)
check("week changes at reset", Goals.weekNumber(now + toReset) == week + 1)
check("week same just before reset", Goals.weekNumber(now + toReset - 1) == week)
check("reset at the daily reset hour", (now + toReset) % 86400 == Dailies.RESET_HOUR_UTC * 3600)
check("reset on a Monday", ((now + toReset) // 86400 + 3) % 7 == 0) -- day 0 (1970-01-01) was a Thursday

-- Goal pick ----------------------------------------------------------------------------------------
local ids = Goals.pick(week, "guildA")
check("3 goals", #ids == Goals.GOALS_PER_WEEK)
local again = Goals.pick(week, "guildA")
for i = 1, #ids do
	check("same week and guild, same goals", again[i] == ids[i])
end
local seenStats = {}
for _, id in ids do
	check("distinct stats " .. id, not seenStats[Goals.byId[id].stat])
	seenStats[Goals.byId[id].stat] = true
end
local differs = false
for w = week + 1, week + 12 do
	local other = Goals.pick(w, "guildA")
	for i = 1, #ids do
		differs = differs or other[i] ~= ids[i]
	end
end
check("goals change over the weeks", differs)
local seen = {}
for w = week, week + 200 do
	for _, id in Goals.pick(w, "g" .. w % 7) do
		seen[id] = true
	end
end
for _, def in Goals.POOL do
	check("pool goal shows up " .. def.id, seen[def.id] == true)
end
check("fresh week starts empty", next(Goals.fresh(week, "guildA").progress) == nil)

-- Battle stats ------------------------------------------------------------------------------------
local s = Goals.battleStats("tower", "win", { { side = "P", combos = 4 }, { side = "E", combos = 9 } })
check("tower win counts win, floor and player combos", s.win == 1 and s.tower == 1 and s.combo == 4 and s.boss == nil)
s = Goals.battleStats("boss", "loss", nil)
check("boss fight counts when lost", s.boss == 1 and s.win == nil)
check("tutorial counts nothing", next(Goals.battleStats("tutorial", "win", nil)) == nil)
check("quit counts nothing", next(Goals.battleStats("campaign", "quit", nil)) == nil)

-- Server with a fake store ------------------------------------------------------------------------------
local function copy(value: any): any
	return Goals.copy(value)
end
local guilds: { [string]: any } = {}
local coins: { [number]: number } = {}
local pings = 0
local storeDown = false
local payDown = false
local writes = 0
local clock = now
local function player(userId: number): any
	return { UserId = userId }
end
local p1, p2, p3, p4 = player(1), player(2), player(3), player(4) -- p3 never plays, p4 has no guild
local blocked: { [any]: boolean } = {}

local function newGuild()
	guilds.g1 = { id = "g1", xp = 0, members = { ["1"] = { role = "Leader" }, ["2"] = { role = "Member" }, ["3"] = { role = "Member" } } }
end
newGuild()

local deps = {
	guild = function(p: any): any
		for _, g in guilds do
			if g.members[tostring(p.UserId)] then
				return g
			end
		end
		return nil
	end,
	-- Like UpdateAsync: the change runs on a fresh copy, and here always twice (as on a write
	-- conflict) to prove it has no side effects.
	updateGuild = function(id: string, change: (any) -> any): any
		if storeDown then
			error("store down")
		end
		local old = guilds[id]
		if type(old) ~= "table" then
			return nil
		end
		change(copy(old))
		local result = change(copy(old))
		if result ~= nil then
			writes += 1
			guilds[id] = result
		end
		return result
	end,
	updateRecord = function(userId: number, change: (any) -> any): any
		if payDown then
			error("store down")
		end
		local r = change({ coins = coins[userId] or 0 })
		if r then
			coins[userId] = r.coins
		end
		return r
	end,
	pingGuild = function(_id: string)
		pings += 1
	end,
	now = function(): number
		return clock
	end,
	allow = function(p: any): boolean
		return not blocked[p]
	end,
	manual = true,
}
local actions: { [string]: any } = {}
Server.reset()
Server.attach(actions, deps)
check("actions added", actions.guildGoals ~= nil and actions.claimGuildGoal ~= nil)

-- Pick a guild id whose week has a win goal, so the checks below always have one.
local winGoal: string? = nil
for _, id in Goals.pick(week, "g1") do
	if Goals.byId[id].stat == "win" then
		winGoal = id
	end
end
local gid = "g1"
local n = 0
while not winGoal do
	n += 1
	gid = "g" .. n
	for _, id in Goals.pick(week, gid) do
		if Goals.byId[id].stat == "win" then
			winGoal = id
		end
	end
end
if gid ~= "g1" then
	guilds[gid] = guilds.g1
	guilds[gid].id = gid
	guilds.g1 = nil
end
local goalId = winGoal :: string
local goalSize = Goals.byId[goalId].goal

-- Progress sums across members, written in one batch.
Server.record(p1, "win", 5)
Server.record(p2, "win", 7)
Server.record(p4, "win", 100) -- no guild: ignored
Server.record(p1, "notAStat", 5) -- unknown stat: ignored
Server.record(p1, "win", -3) -- bad amount: ignored
local ok, v = actions.guildGoals(p1, nil)
check("view shows unwritten play", ok and v.goals ~= nil)
local function goalOf(view: any): any
	for _, g in view.goals do
		if g.id == goalId then
			return g
		end
	end
	return nil
end
check("view sums pending play", goalOf(v).progress == 12 and goalOf(v).mine == 5)
check("flush writes", Server.flush(gid) and writes == 1)
local saved = guilds[gid].goals
check("saved this week", saved.week == week)
check("progress sums across members", saved.progress[goalId] == 12)
check("each member's share kept", saved.contrib["1"][goalId] == 5 and saved.contrib["2"][goalId] == 7)
check("no share for a non-member", saved.contrib["4"] == nil)
check("flush with nothing waiting writes nothing", Server.flush(gid) and writes == 1)

-- A failed write keeps the play and retries.
Server.record(p1, "win", 1)
storeDown = true
check("failed write reports false", not Server.flush(gid))
storeDown = false
Server.flushAll(false)
check("waits before retrying", guilds[gid].goals.progress[goalId] == 12)
Server.flushAll(true)
check("retry writes kept play", guilds[gid].goals.progress[goalId] == 13 and guilds[gid].goals.contrib["1"][goalId] == 6)

-- Claims.
ok, v = actions.claimGuildGoal(p1, goalId)
check("claim before done fails", not ok and v == "Not finished yet")
Server.record(p2, "win", goalSize) -- finishes it; only what fits counts
Server.flushAll(true)
check("progress capped at the goal", guilds[gid].goals.progress[goalId] == goalSize)
check("finishing pings the guild", pings == 1)
check("share capped too", guilds[gid].goals.contrib["2"][goalId] == goalSize - 6)
ok, v = actions.claimGuildGoal(p1, goalId)
check("contributor can claim", ok and coins[1] == Goals.REWARD_COINS)
ok, v = actions.claimGuildGoal(p1, goalId)
check("claim once only", not ok and v == "Already collected" and coins[1] == Goals.REWARD_COINS)
ok, v = actions.claimGuildGoal(p3, goalId)
check("non-contributor can't claim", not ok and coins[3] == nil)
ok, v = actions.claimGuildGoal(p4, goalId)
check("player outside the guild can't claim", not ok and v == "Join a guild first" and coins[4] == nil)
local outsider = Goals.roll(Goals.copy(guilds[gid].goals), week, gid)
outsider.contrib["9"] = { [goalId] = 5 }
check("rules refuse a non-member", Goals.claim(outsider, "9", goalId, false) == nil)
ok, v = actions.guildGoals(p2, nil)
check("view offers collect", ok and goalOf(v).canClaim and v.hasClaim)
ok, v = actions.guildGoals(p1, nil)
check("view after collect", ok and goalOf(v).claimed and not goalOf(v).canClaim)

-- A failed payment gives the claim back.
payDown = true
ok = actions.claimGuildGoal(p2, goalId)
check("failed pay refused", not ok and coins[2] == nil and not guilds[gid].goals.claimed["2"][goalId])
payDown = false
ok = actions.claimGuildGoal(p2, goalId)
check("claim works after a failed pay", ok and coins[2] == Goals.REWARD_COINS)

-- Bad remote arguments.
ok, v = actions.claimGuildGoal(p1, nil)
check("nil arg rejected", not ok and v == "Pick a goal")
for _, bad in { 5, true, {}, { id = goalId }, "", string.rep("x", 100), "notAGoal" } do
	ok, v = actions.claimGuildGoal(p1, bad)
	check("bad arg rejected " .. tostring(bad), not ok and v == "Pick a goal")
end
local notThisWeek: string? = nil
for _, def in Goals.POOL do
	if not table.find(guilds[gid].goals.ids, def.id) then
		notThisWeek = def.id
	end
end
ok, v = actions.claimGuildGoal(p2, notThisWeek)
check("goal from another week rejected", not ok and v == "No such goal this week")
blocked[p2] = true
ok, v = actions.claimGuildGoal(p2, goalId)
check("rate limited", not ok and v == "Slow down a little")
blocked[p2] = nil

-- Week boundary: last week's unwritten play is dropped, and the new week starts fresh.
Server.record(p1, "win", 3)
clock = now + toReset
Server.flushAll(true)
check("old play not written into the new week", guilds[gid].goals.week == week)
for stat in Goals.STATS do -- every stat, so at least one of the new week's goals moves
	Server.record(p1, stat, 2)
end
Server.flushAll(true)
local fresh = guilds[gid].goals
check("new week rolled", fresh.week == week + 1 and next(fresh.claimed) == nil)
local total = 0
for _, amount in fresh.progress do
	total += amount
end
check("new week progress fresh", total > 0 and total <= 2 * Goals.GOALS_PER_WEEK)
ok, v = actions.claimGuildGoal(p1, goalId)
check("last week's goal can't be claimed now", not ok and coins[1] == Goals.REWARD_COINS)

-- Old or broken data in the guild record.
check("roll replaces junk", Goals.roll("junk", week, "x").week == week)
check("roll replaces last week", Goals.roll({ week = week - 1, ids = {} }, week, "x").week == week)
check("roll fills missing parts", type(Goals.roll({ week = week, ids = { goalId } }, week, "x").claimed) == "table")

Server.reset()
assert(fails == 0, fails .. " guild goal checks failed")
print("all guild goal checks passed")
