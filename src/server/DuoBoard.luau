--!strict
-- Duo Tower leaderboard: each player's best floor this season, ties broken by fewer rounds (approved
-- 2026-12-17). One OrderedDataStore per 4-week season, so a new season starts empty.
-- Without data store access (Studio with API access off) it keeps scores in memory for this server.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DuoTower = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("DuoTower"))

local DuoBoard = {}

local TOP_COUNT = 10
local REFRESH_SECONDS = 60

export type Entry = { rank: number, name: string, floor: number, rounds: number, userId: number }

local stores: { [number]: OrderedDataStore } = {}
local memory: { [number]: { [string]: number } } = {} -- fallback scores by season and user id
local cache: { [number]: { at: number, top: { Entry } } } = {}
local names: { [number]: string } = {}

local function storeFor(season: number): OrderedDataStore?
	if stores[season] then
		return stores[season]
	end
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore("RiftfallDuo_S" .. season)
	end)
	if ok then
		stores[season] = store
		return store
	end
	return nil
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

function DuoBoard.season(): number
	return DuoTower.season(os.time())
end

-- Records a cleared floor. Keeps only the player's best score this season.
function DuoBoard.submit(player: Player, floor: number, rounds: number)
	names[player.UserId] = player.Name
	local season = DuoBoard.season()
	local score = DuoTower.score(floor, rounds)
	local key = tostring(player.UserId)
	local saved = false
	local store = storeFor(season)
	if store then
		saved = pcall(function()
			store:UpdateAsync(key, function(old: number?)
				if old and old >= score then
					return nil -- keep the better score
				end
				return score
			end)
		end)
	end
	if not saved then
		memory[season] = memory[season] or {}
		memory[season][key] = math.max(memory[season][key] or 0, score)
	end
	cache[season] = nil -- show the new score on the next look
end

-- The top 10 this season. Cached for a minute to stay inside data store limits.
function DuoBoard.top(): { Entry }
	local season = DuoBoard.season()
	local cached = cache[season]
	if cached and os.clock() - cached.at < REFRESH_SECONDS then
		return cached.top
	end
	local rows: { { key: string, value: number } } = {}
	local store = storeFor(season)
	local ok = false
	if store then
		ok = pcall(function()
			local pages = store:GetSortedAsync(false, TOP_COUNT)
			for _, row in pages:GetCurrentPage() do
				table.insert(rows, { key = row.key, value = row.value })
			end
		end)
	end
	if not ok then
		rows = {}
		for key, value in memory[season] or {} do
			table.insert(rows, { key = key, value = value })
		end
		table.sort(rows, function(a, b)
			return a.value > b.value
		end)
	end
	local top: { Entry } = {}
	for i, row in rows do
		if i > TOP_COUNT then
			break
		end
		local userId = tonumber(row.key) or 0
		local floor, rounds = DuoTower.unscore(row.value)
		table.insert(top, { rank = i, name = nameOf(userId), floor = floor, rounds = rounds, userId = userId })
	end
	cache[season] = { at = os.clock(), top = top }
	return top
end

return DuoBoard
