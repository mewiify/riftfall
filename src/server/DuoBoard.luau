--!strict
-- Duo Tower leaderboard: each player's best floor this season, ties broken by fewer rounds (approved
-- 2026-12-17). One OrderedDataStore per 4-week season, so a new season starts empty.
-- Each player shows up once, with their best score and the partner they got it with (Earl, 2026-12-17).
-- The top 50 of a season each earn a mystery capsule (Earl, 2026-12-17), handed out by capsuleRank.
-- Without data store access (Studio with API access off) it keeps scores in memory for this server.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DuoTower = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("DuoTower"))

local DuoBoard = {}

local REFRESH_SECONDS = 120 -- each refresh reads the partner of every listed player

export type Entry = { rank: number, name: string, partner: string, floor: number, rounds: number, userId: number }

local stores: { [number]: OrderedDataStore } = {}
local partnerStores: { [number]: DataStore } = {}
local memory: { [number]: { [string]: number } } = {} -- fallback scores by season and user id
local memoryPartners: { [number]: { [string]: string } } = {}
local cache: { [number]: { at: number, top: { Entry } } } = {}
local names: { [number]: string } = {}

local function storeFor(season: number): (OrderedDataStore?, DataStore?)
	if stores[season] then
		return stores[season], partnerStores[season]
	end
	local ok = pcall(function()
		stores[season] = DataStoreService:GetOrderedDataStore("RiftfallDuo_S" .. season)
		partnerStores[season] = DataStoreService:GetDataStore("RiftfallDuoPartner_S" .. season)
	end)
	if ok then
		return stores[season], partnerStores[season]
	end
	stores[season] = nil
	partnerStores[season] = nil
	return nil, nil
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

-- Records a cleared floor. Keeps only the player's best score this season, and remembers who the
-- partner was for that best score.
function DuoBoard.submit(player: Player, partner: string, floor: number, rounds: number)
	names[player.UserId] = player.Name
	local season = DuoBoard.season()
	local score = DuoTower.score(floor, rounds)
	local key = tostring(player.UserId)
	local improved = false
	local saved = false
	local store, partnerStore = storeFor(season)
	if store then
		saved = pcall(function()
			store:UpdateAsync(key, function(old: number?)
				if old and old >= score then
					improved = false
					return nil -- keep the better score
				end
				improved = true
				return score
			end)
		end)
		if saved and improved and partnerStore then
			pcall(function()
				partnerStore:SetAsync(key, partner)
			end)
		end
	end
	if not saved then
		memory[season] = memory[season] or {}
		memoryPartners[season] = memoryPartners[season] or {}
		if score > (memory[season][key] or 0) then
			memory[season][key] = score
			memoryPartners[season][key] = partner
		end
	end
	cache[season] = nil -- show the new score on the next look
end

-- The top of a season, best first, one row per player. Cached to stay inside data store limits.
-- Also says whether the list could be read (false when the data store failed this time).
local function fetch(s: number): ({ Entry }, boolean)
	local cached = cache[s]
	if cached and os.clock() - cached.at < REFRESH_SECONDS then
		return cached.top, true
	end
	local rows: { { key: string, value: number, partner: string? } } = {}
	local store, partnerStore = storeFor(s)
	local ok = false
	if store then
		ok = pcall(function()
			local pages = store:GetSortedAsync(false, DuoTower.CAPSULE_RANKS)
			for _, row in pages:GetCurrentPage() do
				table.insert(rows, { key = row.key, value = row.value })
			end
		end)
		if ok and partnerStore then
			for _, row in rows do
				pcall(function()
					row.partner = partnerStore:GetAsync(row.key)
				end)
			end
		end
	end
	if not ok then
		rows = {}
		for key, value in memory[s] or {} do
			table.insert(rows, { key = key, value = value, partner = (memoryPartners[s] or {})[key] })
		end
		table.sort(rows, function(a, b)
			return a.value > b.value
		end)
	end
	local top: { Entry } = {}
	for i, row in rows do
		if i > DuoTower.CAPSULE_RANKS then
			break
		end
		local userId = tonumber(row.key) or 0
		local floor, rounds = DuoTower.unscore(row.value)
		table.insert(top, {
			rank = i,
			name = nameOf(userId),
			partner = if typeof(row.partner) == "string" then row.partner else "?",
			floor = floor,
			rounds = rounds,
			userId = userId,
		})
	end
	local readable = ok or not store
	if readable then
		cache[s] = { at = os.clock(), top = top }
	end
	return top, readable
end

function DuoBoard.top(season: number?): { Entry }
	return (fetch(season or DuoBoard.season()))
end

-- The player's rank in a finished season if it earns a capsule (top 50), 0 if it does not, or nil
-- if the board could not be read (try again later).
function DuoBoard.capsuleRank(userId: number, season: number): number?
	local list, readable = fetch(season)
	if not readable then
		return nil
	end
	for _, e in list do
		if e.userId == userId then
			return e.rank
		end
	end
	return 0
end

return DuoBoard
