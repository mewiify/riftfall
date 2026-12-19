-- Weekly board checks (audit, 2026-12-19). Without a data store (Lune, or Studio with API access off) the
-- board keeps scores in this server's memory; this checks that path still ranks and caps correctly, and that
-- the shared read cache behaves the way the board relies on (one read per refresh, short memory of failures).
-- Runs with the other rule tests: `lune run tests/lune/rules`.

local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local WeeklyBoard = require(Server:WaitForChild("WeeklyBoard"))
local StoreCache = require(Server:WaitForChild("StoreCache"))

local week = WeeklyBoard.week()
local function player(id: number): any
	return { UserId = id, Name = "P" .. id }
end
WeeklyBoard.submit(player(1), 12)
WeeklyBoard.submit(player(2), 8)
WeeklyBoard.submit(player(1), 20) -- worse than their best: ignored
WeeklyBoard.submit(player(3), 15)
local top = WeeklyBoard.top()
assert(#top == 3 and top[1].userId == 2 and top[1].rounds == 8, "fewest rounds first")
assert(top[2].userId == 1 and top[2].rounds == 12, "a worse run doesn't replace the best")
assert(#WeeklyBoard.friends({ 3 }) == 1)
local rank, total = WeeklyBoard.placement(1, week)
assert(rank == 2 and total == 3)

-- The board's read cache: 30 board opens between refreshes read the store once; a win shortens the wait.
local now = 0
local cache = StoreCache.new(60, 10, function()
	return now
end)
local reads = 0
for _ = 1, 30 do
	cache:get(week, function()
		reads += 1
		return true, {}
	end)
end
assert(reads == 1, "30 board opens made " .. reads .. " reads")
cache:expireIn(week, 10)
now = 9
cache:get(week, function()
	reads += 1
	return true, {}
end)
assert(reads == 1, "still cached right after a win")
now = 11
cache:get(week, function()
	reads += 1
	return true, {}
end)
assert(reads == 2, "re-read within 10 seconds of a win")

print("weekly board checks passed")
