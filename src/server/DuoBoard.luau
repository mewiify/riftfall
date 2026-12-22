--!strict
-- Duo Tower leaderboard: each player's best floor this season, ties broken by fewer rounds (approved
-- 2026-12-17). One OrderedDataStore per 4-week season, so a new season starts empty.
-- Each player shows up once, with their best score and the partner they got it with (Earl, 2026-12-17).
-- The top 50 of a season each earn a mystery capsule (Earl, 2026-12-17), handed out by capsuleRank.
-- Without data store access (Studio with API access off) it keeps scores in memory for this server.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local DuoTower = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("DuoTower"))

local DuoBoard = {}

local REFRESH_SECONDS = 120 -- each refresh reads the partner of every listed player
local RETRY_SECONDS = 10 -- how long to wait after the data store failed

export type Entry = { rank: number, name: string, partner: string, floor: number, rounds: number, userId: number }

local stores: { [number]: OrderedDataStore } = {}
local partnerStores: { [number]: DataStore } = {}
local memory: { [number]: { [string]: number } } = {} -- fallback scores by season and user id
local memoryPartners: { [number]: { [string]: string } } = {}
type Row = { key: string, value: number }
-- live = read while the season was still running, so it may miss the last scores.
type Board = { expires: number, live: boolean, readable: boolean, rows: { Row }, top: { Entry }? }
local cache: { [number]: Board } = {}
local busy: { [string]: boolean } = {}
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

-- Runs `work` unless another thread is already on the same job; then it only waits for that one.
local function once(job: string, work: () -> ())
	if busy[job] then
		while busy[job] do
			task.wait()
		end
		return
	end
	busy[job] = true
	local ok, problem = pcall(work)
	busy[job] = nil
	if not ok then
		warn("Duo leaderboard:", problem)
	end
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
			-- The partner's user ID is kept with the name, so erasing the partner's data can find and remove
			-- their name here too (older entries are a plain name).
			local partnerPlayer = Players:FindFirstChild(partner)
			local entry: any = if partnerPlayer and partnerPlayer:IsA("Player")
				then { id = partnerPlayer.UserId, name = partner }
				else partner
			pcall(function()
				partnerStore:SetAsync(key, entry)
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
end

local function fresh(s: number): Board?
	local board = cache[s]
	if board and os.clock() < board.expires and board.live == (s == DuoBoard.season()) then
		return board
	end
	return nil
end

-- The top scores of a season, best first, one row per player. Cached to stay inside data store limits.
-- readable is false when the data store failed this time.
local function boardFor(s: number): Board
	if not fresh(s) then
		once("rows" .. s, function()
			local rows: { Row } = {}
			local live = s == DuoBoard.season()
			local store = storeFor(s)
			local ok = false
			if store then
				ok = pcall(function()
					for _, row in store:GetSortedAsync(false, DuoTower.CAPSULE_RANKS):GetCurrentPage() do
						table.insert(rows, { key = row.key, value = row.value })
					end
				end)
			end
			if not ok then
				rows = {}
				for key, value in memory[s] or {} do
					table.insert(rows, { key = key, value = value })
				end
				table.sort(rows, function(a, b)
					return a.value > b.value
				end)
			end
			local readable = ok or not store
			cache[s] = {
				expires = os.clock() + (if readable then REFRESH_SECONDS else RETRY_SECONDS),
				live = live,
				readable = readable,
				rows = rows,
			}
		end)
	end
	return cache[s]
end

-- Looks up all missing names with one request.
local function loadNames(rows: { Row })
	local missing = {}
	for _, row in rows do
		local userId = tonumber(row.key)
		if userId and not names[userId] then
			table.insert(missing, userId)
		end
	end
	if #missing > 0 then
		pcall(function()
			for _, info in UserService:GetUserInfosByUserIdsAsync(missing) do
				names[info.Id] = info.Username
			end
		end)
	end
end

local function loadPartners(s: number, rows: { Row }): { [string]: string }
	local partners = table.clone(memoryPartners[s] or {})
	local _, partnerStore = storeFor(s)
	if partnerStore then
		local left = #rows
		for _, row in rows do
			task.spawn(function()
				local ok, partner = pcall(function()
					return partnerStore:GetAsync(row.key)
				end)
				if ok and typeof(partner) == "string" then
					partners[row.key] = partner
				elseif ok and typeof(partner) == "table" and typeof(partner.name) == "string" then
					partners[row.key] = partner.name
				end
				left -= 1
			end)
		end
		while left > 0 do
			task.wait()
		end
	end
	return partners
end

-- The current season's list, ready to show.
function DuoBoard.top(): { Entry }
	local s = DuoBoard.season()
	local board = boardFor(s)
	if not board.top then
		once("top" .. s, function()
			loadNames(board.rows)
			local partners = loadPartners(s, board.rows)
			local top: { Entry } = {}
			for i, row in board.rows do
				if i > DuoTower.CAPSULE_RANKS then
					break
				end
				local userId = tonumber(row.key) or 0
				local floor, rounds = DuoTower.unscore(row.value)
				table.insert(top, {
					rank = i,
					name = names[userId] or "Player " .. userId,
					partner = partners[row.key] or "?",
					floor = floor,
					rounds = rounds,
					userId = userId,
				})
			end
			board.top = top
		end)
	end
	return board.top or {}
end

-- The player's rank in a finished season if it earns a capsule (top 50), 0 if it does not, or nil
-- if the board could not be read (try again later).
function DuoBoard.capsuleRank(userId: number, season: number): number?
	local board = boardFor(season)
	if not board.readable then
		return nil
	end
	for rank, row in board.rows do
		if rank <= DuoTower.CAPSULE_RANKS and row.key == tostring(userId) then
			return rank
		end
	end
	return 0
end

-- Partner lock check (Earl, 2026-12-17: a locked partner who hasn't played for 7 days frees the other).
-- One record per player: when they were last in the game, and who they are locked with (0 = nobody).
-- Studio without data store access keeps it in memory for this server. DuoSeen.luau caches the reads and
-- skips writes that change nothing, so spammed Duo taps can't use up the data store budget.
local DuoSeen = require(script.Parent:WaitForChild("DuoSeen"))

local seenStore: DataStore? = nil
pcall(function()
	seenStore = DataStoreService:GetDataStore("RiftfallDuoSeen_v1")
end)
local seen = DuoSeen.new(if seenStore
	then {
		read = function(userId: number): any
			return (seenStore :: DataStore):GetAsync("u" .. userId)
		end,
		write = function(userId: number, record: any)
			(seenStore :: DataStore):SetAsync("u" .. userId, record)
		end,
	}
	else nil)

function DuoBoard.setSeen(userId: number, partnerId: number)
	seen:set(userId, partnerId)
end

-- The player's last record, or nil when there is none or it couldn't be read. The second result is true
-- when the read worked (so nil then means there is no record at all).
function DuoBoard.getSeen(userId: number): ({ at: number, partner: number }?, boolean)
	return seen:get(userId)
end

return DuoBoard
