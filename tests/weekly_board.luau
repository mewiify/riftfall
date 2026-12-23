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

-- A fight started last week and won after the reset goes on last week's board, not this one (audit 2026-12-22).
WeeklyBoard.submit(player(4), 5, week - 1)
assert(#WeeklyBoard.top() == 3, "last week's fight stays off this week's board")
local lastRank = WeeklyBoard.placement(4, week - 1)
assert(lastRank == 1, "it ranks on last week's board")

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

-- Exact ranks from score tallies (audit follow-up): ties share a rank, moving to a better score leaves
-- the old one, and ranks past the first 1,000 players are still exact.
do
	local Tally = require(Server:WaitForChild("WeeklyTally"))
	local shards = {}
	local function win(userId: number, old: number?, new: number)
		local s = Tally.shard(userId) + 1
		shards[s] = Tally.move(shards[s], old, new)
	end
	-- 3,000 winners: 1 at score 900, 1,999 at 800, 1,000 at 700.
	win(1, nil, 900)
	for id = 2, 2000 do
		win(id, nil, 800)
	end
	for id = 2001, 3000 do
		win(id, nil, 700)
	end
	local list = {}
	for i = 1, Tally.SHARDS do
		list[i] = shards[i] or {}
	end
	local r, total = Tally.rank(list, 900)
	assert(r == 1 and total == 3000, "best player is first of 3,000")
	r = Tally.rank(list, 800)
	assert(r == 2, "ties share rank 2")
	r = Tally.rank(list, 700)
	assert(r == 2001, "rank past 1,000 is exact: " .. r)
	local WeeklyChallenge =
		require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("WeeklyChallenge"))
	assert(WeeklyChallenge.reward(2001, 3000) == WeeklyChallenge.CLEAR_GEMS, "rank 2,001 of 3,000 gets no top-half bonus")
	-- Player 2001 improves from 700 to 900: one fewer at 700, one more at 900.
	win(2001, 700, 900)
	for i = 1, Tally.SHARDS do
		list[i] = shards[i] or {}
	end
	r, total = Tally.rank(list, 900)
	assert(r == 1 and total == 3000, "an improved score is counted once")
	r = Tally.rank(list, 800)
	assert(r == 3, "two players above the 800s now")
	-- Tallies save as plain maps with string keys.
	for k in Tally.move(nil, nil, 5) do
		assert(type(k) == "string")
	end
	print("weekly tally checks passed")
end
