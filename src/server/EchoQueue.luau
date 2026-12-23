--!strict
-- Echo Duels matchmaking (D-068 to D-072: ranked PvP finds opponents across servers).
--
-- How it works:
--   1. A player who queues is first paired with someone waiting in the same server.
--   2. Otherwise their entry goes into a shared MemoryStore map that every server reads.
--      The player with the lower UserId of a pair starts the match: their server reserves a
--      private duel server, writes the match (keyed by that server's id) to a second map, and
--      marks both queue entries with the access code.
--   3. Each server teleports its own player there. The duel server reads the match record by its
--      own PrivateServerId, so the players can't fake who they are meant to fight.
--   4. After the duel, both players go back to a normal server.
-- Studio can't reserve servers or teleport, so there only step 1 is used.

local Players = game:GetService("Players")
local MemoryStoreService = game:GetService("MemoryStoreService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EchoDuels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("EchoDuels"))

local EchoQueue = {}

export type Match = { id: string, a: number, b: number }

local QUEUE_MAP = "RiftfallEchoQueue_v1"
local MATCH_MAP = "RiftfallEchoMatch_v1"
local MATCH_TTL = 300 -- seconds a match record lives

local isStudio = RunService:IsStudio()
local canCross = not isStudio and game.PlaceId ~= 0

local waiting: { Player } = {} -- players queued in this server, oldest first
local onLocalMatch: ((Player, Player) -> ())? = nil
local onStatus: ((Player, string) -> ())? = nil

local queueMap = if canCross then MemoryStoreService:GetSortedMap(QUEUE_MAP) else nil
local matchMap = if canCross then MemoryStoreService:GetSortedMap(MATCH_MAP) else nil

local function status(player: Player, text: string)
	if onStatus then
		onStatus(player, text)
	end
end

-- callback(a, b) runs when two players in this server are paired (or arrive in a duel server).
function EchoQueue.setHandlers(match: (Player, Player) -> (), statusText: (Player, string) -> ())
	onLocalMatch, onStatus = match, statusText
end

function EchoQueue.isQueued(player: Player): boolean
	return table.find(waiting, player) ~= nil
end

local function removeShared(player: Player)
	if queueMap then
		local map = queueMap :: MemoryStoreSortedMap
		pcall(function()
			map:RemoveAsync(tostring(player.UserId))
		end)
	end
end

function EchoQueue.leave(player: Player)
	local i = table.find(waiting, player)
	if i then
		table.remove(waiting, i)
		task.spawn(removeShared, player)
	end
end

function EchoQueue.join(player: Player)
	if EchoQueue.isQueued(player) then
		return
	end
	-- Someone in this server is already waiting: pair them right away.
	for i, other in waiting do
		if other ~= player and other.Parent == Players then
			table.remove(waiting, i)
			task.spawn(removeShared, other)
			if onLocalMatch then
				task.spawn(onLocalMatch :: any, other, player)
			end
			return
		end
	end
	table.insert(waiting, player)
	status(player, "Looking for an opponent...")
end

-- Cross-server ---------------------------------------------------------------

local function teleportTo(player: Player, code: string, matchId: string)
	EchoQueue.leave(player)
	status(player, "Opponent found! Travelling to the duel...")
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = code
	options:SetTeleportData({ echo = matchId }) -- for display only; the duel server checks MATCH_MAP
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn("Echo Duels teleport failed:", err)
		status(player, "Couldn't reach the duel. Try again.")
	end
end

-- Starts a match between our player and another server's player. Returns true if it worked.
local function claim(player: Player, otherKey: string): boolean
	local map, matches = queueMap :: MemoryStoreSortedMap, matchMap :: MemoryStoreSortedMap
	local okReserve, code, serverId = pcall(function()
		return TeleportService:ReserveServer(game.PlaceId)
	end)
	if not okReserve or typeof(code) ~= "string" then
		warn("Echo Duels: could not reserve a duel server:", code)
		return false
	end
	local matchId = HttpService:GenerateGUID(false)
	local taken = false
	local okClaim = pcall(function()
		map:UpdateAsync(otherKey, function(old: any)
			if typeof(old) ~= "table" or old.code or os.time() - (old.at or 0) > EchoDuels.QUEUE_ENTRY_TTL then
				return nil -- gone, already matched, or stale: leave it alone
			end
			if not player.Parent or not EchoQueue.isQueued(player) then
				return nil -- our player stopped looking or left while the server was being reserved
			end
			taken = true
			old.code, old.match = code, matchId
			return old
		end, EchoDuels.QUEUE_ENTRY_TTL)
	end)
	if not okClaim or not taken then
		return false
	end
	pcall(function()
		matches:SetAsync(serverId, { id = matchId, a = player.UserId, b = tonumber(otherKey) }, MATCH_TTL)
	end)
	teleportTo(player, code, matchId)
	return true
end

local function pollOnce()
	local map = queueMap :: MemoryStoreSortedMap
	local now = os.time()
	-- Refresh our entries, and follow any match another server started for us.
	for _, player in table.clone(waiting) do
		local key = tostring(player.UserId)
		local found: any = nil
		pcall(function()
			map:UpdateAsync(key, function(old: any)
				if typeof(old) == "table" and old.code then
					found = old
					return nil -- keep it as it is
				end
				return { job = game.JobId, at = now }
			end, EchoDuels.QUEUE_ENTRY_TTL)
		end)
		if found then
			pcall(function()
				map:RemoveAsync(key)
			end)
			teleportTo(player, found.code, found.match)
		elseif not EchoQueue.isQueued(player) then
			-- They stopped looking or left while the write was on its way, and leave()'s remove may have
			-- landed first: take the fresh entry out again, so nobody is sent to a duel they won't come to.
			removeShared(player)
		end
	end
	if #waiting == 0 then
		return
	end
	-- Look for someone waiting in another server.
	local okRange, entries = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Ascending, 50)
	end)
	if not okRange then
		return
	end
	for _, player in table.clone(waiting) do
		if not EchoQueue.isQueued(player) then
			continue
		end
		for _, entry in entries :: any do
			local v = entry.value
			local otherId = tonumber(entry.key)
			if typeof(v) == "table" and not v.code and v.job ~= game.JobId and otherId and otherId > player.UserId
				and now - (v.at or 0) <= EchoDuels.QUEUE_ENTRY_TTL then
				if claim(player, entry.key) then
					break
				end
			end
		end
	end
end

-- Duel server ----------------------------------------------------------------

-- In a reserved duel server: the match it was made for, or nil in a normal server.
local function duelMatch(): Match?
	if not canCross or game.PrivateServerId == "" or game.PrivateServerOwnerId ~= 0 then
		return nil
	end
	local matches = matchMap :: MemoryStoreSortedMap
	for _ = 1, 5 do
		local ok, record = pcall(function()
			return matches:GetAsync(game.PrivateServerId)
		end)
		if ok and typeof(record) == "table" then
			return record :: any
		end
		task.wait(1)
	end
	return nil
end

-- Sends a player back to a normal server after a duel.
function EchoQueue.sendHome(player: Player)
	if not canCross or game.PrivateServerId == "" then
		return
	end
	pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player })
	end)
end

function EchoQueue.isDuelServer(): boolean
	return canCross and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

function EchoQueue.start()
	if not EchoDuels.isOn(isStudio) then
		return
	end
	Players.PlayerRemoving:Connect(EchoQueue.leave)
	if EchoQueue.isDuelServer() then
		task.spawn(function()
			local match = duelMatch()
			if not match then
				for _, p in Players:GetPlayers() do
					EchoQueue.sendHome(p)
				end
				return
			end
			-- Wait for both players to arrive, then start the duel.
			local started = os.clock()
			while os.clock() - started < EchoDuels.MATCH_WAIT do
				local a, b = Players:GetPlayerByUserId(match.a), Players:GetPlayerByUserId(match.b)
				if a and b then
					task.wait(3) -- give both clients time to load the battle screen
					if onLocalMatch then
						onLocalMatch(a, b)
					end
					return
				end
				task.wait(0.5)
			end
			for _, p in Players:GetPlayers() do
				status(p, "Your opponent didn't arrive. Heading back.")
				EchoQueue.sendHome(p)
			end
		end)
		return
	end
	if canCross then
		task.spawn(function()
			while true do
				task.wait(EchoDuels.QUEUE_POLL)
				if #waiting > 0 then
					local ok, err = pcall(pollOnce)
					if not ok then
						warn("Echo Duels queue:", err)
					end
				end
			end
		end)
	end
end

return EchoQueue
