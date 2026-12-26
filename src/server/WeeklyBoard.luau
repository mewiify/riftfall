--!strict
-- Weekly rule challenge leaderboard: each player's fewest rounds to win this week's fight.
-- One OrderedDataStore per week, so every week starts empty. Also counts how many players reached each
-- score (WeeklyTally), so rewards can pay the top 50% and 10% (WeeklyChallenge.reward) at the exact rank.
-- Without data store access (Studio with API access off) it keeps scores in memory for this server.
-- Not wired up yet: BattleService and HubUI are claimed by other branches (see docs/WORKING_ON.md).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeeklyChallenge =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("WeeklyChallenge"))
local StoreCache = require(script.Parent:WaitForChild("StoreCache"))
local WeeklyTally = require(script.Parent:WaitForChild("WeeklyTally"))

local WeeklyBoard = {}

local REFRESH_SECONDS = 60
local FAIL_SECONDS = 10 -- after a failed read, wait this long before asking the data store again
local AFTER_WIN_SECONDS = 10 -- a new score shows up on this server's board within this long

export type Entry = { rank: number, name: string, rounds: number, userId: number }

local stores: { [number]: OrderedDataStore } = {}
local tallies: DataStore? = nil
local memory: { [number]: { [string]: number } } = {}
-- A finished week's tallies don't change, so payouts on this server share one read of them.
local tallyCache = StoreCache.new(600, 10)
-- The top rows of each week. Audit fix (2026-12-19): requests that arrive together share one read, a failed
-- read is remembered for FAIL_SECONDS, and a new win only shortens the cache instead of clearing it. Before,
-- one player could spam the board button after a win (or during an outage) and use up the server's
-- sorted-read budget, which the Duo board and weekly payouts also need.
local cache = StoreCache.new(REFRESH_SECONDS, FAIL_SECONDS)
local names: { [number]: string } = {}

local function storeFor(week: number): OrderedDataStore?
	if stores[week] then
		return stores[week]
	end
	local ok = pcall(function()
		stores[week] = DataStoreService:GetOrderedDataStore("RiftfallWeekly_W" .. week)
		tallies = tallies or DataStoreService:GetDataStore("RiftfallWeeklyTally")
	end)
	return if ok then stores[week] else nil
end

-- Deletes a player's score for a week (the private-test wipe, BetaWipe). Errors if it can't.
function WeeklyBoard.clear(userId: number, week: number)
	local store = storeFor(week)
	if not store then
		error("the weekly board can't be reached")
	end
	store:RemoveAsync(tostring(userId))
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok and name then name else "Player " .. userId
	return names[userId]
end

function WeeklyBoard.week(): number
	return WeeklyChallenge.weekOf(os.time())
end

-- Records a win. Keeps only the player's best (fewest rounds) that week.
-- forWeek: the week the fight was started in (its enemies and rules). A fight that ends after Monday's
-- reset goes on the board of the week it was played for, not the new one.
function WeeklyBoard.submit(player: Player, rounds: number, forWeek: number?)
	names[player.UserId] = player.Name
	local week: number = forWeek or WeeklyBoard.week()
	local score = WeeklyChallenge.score(rounds)
	local key = tostring(player.UserId)
	local before: number? = nil
	local improved = false
	local saved = false
	local store = storeFor(week)
	if store then
		saved = pcall(function()
			store:UpdateAsync(key, function(old: number?)
				before = old
				improved = old == nil or old < score
				return if improved then score else nil
			end)
		end)
		local tallyStore = tallies
		if saved and improved and tallyStore then
			-- Retried, since a missed count would make every rank below this score one too good.
			local tallyKey = WeeklyTally.key(week, WeeklyTally.shard(player.UserId))
			for attempt = 1, 3 do
				local ok = pcall(function()
					tallyStore:UpdateAsync(tallyKey, function(old)
						return WeeklyTally.move(old, before, score)
					end)
				end)
				if ok then
					break
				end
				task.wait(attempt * 2)
			end
		end
	end
	if not saved then
		memory[week] = memory[week] or {}
		if score > (memory[week][key] or -1) then
			memory[week][key] = score
		end
	end
	cache:expireIn(week, AFTER_WIN_SECONDS)
end

local function entries(rows: { { key: string, value: number } }): { Entry }
	local top: { Entry } = {}
	for i, row in rows do
		if i > WeeklyChallenge.BOARD_SIZE then
			break
		end
		local userId = tonumber(row.key) or 0
		table.insert(top, { rank = i, name = nameOf(userId), rounds = WeeklyChallenge.unscore(row.value), userId = userId })
	end
	return top
end

local function fromMemory(week: number): { Entry }
	local rows = {}
	for key, value in memory[week] or {} do
		table.insert(rows, { key = key, value = value })
	end
	table.sort(rows, function(a, b)
		return a.value > b.value
	end)
	return entries(rows)
end

local function fetch(week: number): ({ Entry }, boolean)
	local store = storeFor(week)
	if not store then
		return fromMemory(week), true -- Studio without data store access: this server's scores only
	end
	local ok, top = cache:get(week, function()
		local rows: { { key: string, value: number } } = {}
		local pages = store:GetSortedAsync(false, WeeklyChallenge.BOARD_SIZE)
		for _, row in pages:GetCurrentPage() do
			table.insert(rows, { key = row.key, value = row.value })
		end
		return true, entries(rows)
	end)
	if ok then
		return top, true
	end
	return fromMemory(week), false -- the store failed: show what this server knows
end

function WeeklyBoard.top(week: number?): { Entry }
	return (fetch(week or WeeklyBoard.week()))
end

-- Top-50 rows of these players only (the friends board).
function WeeklyBoard.friends(userIds: { number }, week: number?): { Entry }
	local out = {}
	for _, e in WeeklyBoard.top(week) do
		if table.find(userIds, e.userId) then
			table.insert(out, e)
		end
	end
	return out
end

-- A player's rank and the number of winners in a finished week, for WeeklyChallenge.reward. Exact at any
-- size: players who share a score share a rank. Returns nil if it could not be read (try again later), or
-- rank 0 if the player did not win.
function WeeklyBoard.placement(userId: number, week: number): (number?, number)
	local store = storeFor(week)
	local key = tostring(userId)
	if not store then
		local mine = (memory[week] or {})[key]
		if mine == nil then
			return 0, 0
		end
		local tally: WeeklyTally.Tally = {}
		for _, v in memory[week] do
			WeeklyTally.move(tally, nil, v)
		end
		return WeeklyTally.rank({ tally }, mine)
	end
	local ok, mine = pcall(function()
		return store:GetAsync(key)
	end)
	if not ok then
		return nil, 0
	end
	if mine == nil then
		return 0, 0
	end
	local tallyStore = tallies
	if not tallyStore then
		return nil, 0
	end
	local okTally, all = tallyCache:get(week, function()
		local list = {}
		for shard = 0, WeeklyTally.SHARDS - 1 do
			list[shard + 1] = tallyStore:GetAsync(WeeklyTally.key(week, shard)) or {}
		end
		return true, list
	end)
	if not okTally then
		return nil, 0
	end
	local rank, total = WeeklyTally.rank(all, mine)
	if total > 0 then
		return rank, total
	end
	-- No tallies (a week from before they existed): the old way, the winner count plus better players from
	-- the sorted board, exact up to 1,000 better players.
	local old = 0
	local okCount = pcall(function()
		old = DataStoreService:GetDataStore("RiftfallWeeklyCount"):GetAsync("W" .. week) or 0
	end)
	local better = 0
	local okRank = pcall(function()
		local pages = store:GetSortedAsync(false, 100, mine + 1)
		while true do
			better += #pages:GetCurrentPage()
			if pages.IsFinished or better >= 1000 then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if not okRank or not okCount then
		return nil, 0
	end
	return better + 1, math.max(old, better + 1)
end

return WeeklyBoard
