--!strict
-- Duo Tower matchmaking: "Find a partner from any server" (Earl, 2026-12-18; no AI partner).
-- Built on the same MemoryStore queue idea as Echo Duels (EchoQueue.luau), but a Duo pair plays in a
-- normal server (D-070), so nobody needs a reserved server:
--   1. A player who queues is first matched with someone waiting in the same server.
--   2. Otherwise their entry goes into a shared MemoryStore map. The player with the lower UserId of a
--      pair claims the match: their server writes its own JobId into the other player's entry.
--   3. The other server sees it and teleports its player to that server. On arrival, the partner who
--      stayed has sent them an invite; tapping Join confirms the pair (and the season lock).
-- Studio can't teleport, so there only step 1 is used.

local Players = game:GetService("Players")
local MemoryStoreService = game:GetService("MemoryStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DuoTower = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("DuoTower"))

local Rejoin = require(script.Parent.Rejoin)

local DuoQueue = {}

local QUEUE_MAP = "RiftfallDuoQueue_v1"

local canCross = not RunService:IsStudio() and game.PlaceId ~= 0
local queueMap = if canCross then MemoryStoreService:GetSortedMap(QUEUE_MAP) else nil

local waiting: { Player } = {} -- players queued in this server, oldest first
-- Players whose entry this server may have written to the shared map. Only those need a RemoveAsync when
-- they stop looking, so tapping the queue button on and off costs no MemoryStore calls (audit, 2026-12-19:
-- each tap used to spend one call from the quota every server shares).
local shared: { [Player]: boolean } = {}
local expected: { [number]: { host: Player, at: number } } = {} -- players on their way here, by UserId
-- match(host, guest): host stays, guest gets an invite from host. status(player, text): a note to show.
local onMatch: ((Player, Player) -> ())? = nil
local onStatus: ((Player, string) -> ())? = nil

local function status(player: Player, text: string)
	if onStatus then
		onStatus(player, text)
	end
end

function DuoQueue.setHandlers(match: (Player, Player) -> (), statusText: (Player, string) -> ())
	onMatch, onStatus = match, statusText
end

function DuoQueue.isQueued(player: Player): boolean
	return table.find(waiting, player) ~= nil
end

local function removeShared(player: Player)
	local map = queueMap
	if map and shared[player] then
		shared[player] = nil
		pcall(function()
			map:RemoveAsync(tostring(player.UserId))
		end)
	end
end

function DuoQueue.leave(player: Player)
	local i = table.find(waiting, player)
	if i then
		table.remove(waiting, i)
		task.spawn(removeShared, player)
	end
end

function DuoQueue.join(player: Player)
	if DuoQueue.isQueued(player) then
		return
	end
	for i, other in waiting do
		if other ~= player and other.Parent == Players then
			table.remove(waiting, i)
			task.spawn(removeShared, other)
			if onMatch then
				task.spawn(onMatch :: any, other, player)
			end
			return
		end
	end
	table.insert(waiting, player)
	status(player, if canCross then "Looking for a Duo partner in every server..." else "Looking for a Duo partner in this server...")
end

-- Called when a player joins this server: if they were matched with someone here, hand them over.
function DuoQueue.arrived(player: Player)
	local e = expected[player.UserId]
	if not e then
		return
	end
	expected[player.UserId] = nil
	if e.host.Parent == Players and onMatch then
		onMatch(e.host, player)
	else
		status(player, "Your partner left before you arrived. Tap Find a partner to look again.")
	end
end

-- Cross-server ---------------------------------------------------------------

local function travel(player: Player, job: string, hostId: number)
	DuoQueue.leave(player)
	status(player, "Partner found! Travelling to their server...")
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = job
	options:SetTeleportData({ duoMatch = hostId })
	-- Waits for the move, so a full or closed server is noticed too (Roblox reports that later, not as an error).
	if not Rejoin.teleport(player, options) and player.Parent then
		status(player, "Couldn't reach your partner's server. Tap Find a partner to look again.")
	end
end

-- Matches our player with another server's player, who will come here. Returns true if it worked.
local function claim(player: Player, otherKey: string): boolean
	local map = queueMap :: MemoryStoreSortedMap
	local taken = false
	local ok = pcall(function()
		map:UpdateAsync(otherKey, function(old: any)
			if typeof(old) ~= "table" or old.joinJob or os.time() - (old.at or 0) > DuoTower.QUEUE_ENTRY_TTL then
				return nil -- gone, already matched, or stale
			end
			if not player.Parent or not DuoQueue.isQueued(player) then
				return nil -- our player stopped looking or left while this was on its way: don't call the other one here
			end
			taken = true
			old.joinJob, old.host = game.JobId, player.UserId
			return old
		end, DuoTower.QUEUE_ENTRY_TTL)
	end)
	if not ok or not taken then
		return false
	end
	if not player.Parent or not DuoQueue.isQueued(player) then
		-- Our player stopped looking or started a fight while the match was being written: take it back.
		pcall(function()
			map:UpdateAsync(otherKey, function(old: any)
				if typeof(old) ~= "table" or old.joinJob ~= game.JobId or old.host ~= player.UserId then
					return nil
				end
				old.joinJob, old.host = nil, nil
				return old
			end, DuoTower.QUEUE_ENTRY_TTL)
		end)
		return true -- nothing more to look for with this player
	end
	DuoQueue.leave(player)
	local otherId = tonumber(otherKey) :: number
	expected[otherId] = { host = player, at = os.time() }
	status(player, "Partner found! They're on their way to this server...")
	task.delay(DuoTower.MATCH_WAIT, function()
		local e = expected[otherId]
		if e and e.host == player then
			expected[otherId] = nil
			status(player, "Your partner didn't arrive. Tap Find a partner to look again.")
		end
	end)
	return true
end

local function pollOnce()
	local map = queueMap :: MemoryStoreSortedMap
	local now = os.time()
	-- Refresh our entries, and follow any match another server made for us.
	for _, player in table.clone(waiting) do
		local key = tostring(player.UserId)
		local found: any = nil
		shared[player] = true -- set before the call: if they leave meanwhile, leave() still removes the entry
		pcall(function()
			map:UpdateAsync(key, function(old: any)
				if typeof(old) == "table" and old.joinJob then
					found = old
					return nil
				end
				return { job = game.JobId, at = now }
			end, DuoTower.QUEUE_ENTRY_TTL)
		end)
		if found then
			local looking = DuoQueue.isQueued(player) -- false: they cancelled or started a fight during the write
			removeShared(player)
			if looking then
				task.spawn(travel, player, found.joinJob, found.host)
			end
		elseif not DuoQueue.isQueued(player) then
			-- They stopped looking or left while the write was on its way, and leave()'s remove may have
			-- landed first: take the fresh entry out again, so no server claims a player who isn't coming.
			shared[player] = true
			removeShared(player)
		end
	end
	if #waiting == 0 then
		return
	end
	local okRange, entries = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Ascending, 50)
	end)
	if not okRange then
		return
	end
	for _, player in table.clone(waiting) do
		if not DuoQueue.isQueued(player) then
			continue
		end
		for _, entry in entries :: any do
			local v = entry.value
			local otherId = tonumber(entry.key)
			if typeof(v) == "table" and not v.joinJob and v.job ~= game.JobId and otherId and otherId > player.UserId
				and now - (v.at or 0) <= DuoTower.QUEUE_ENTRY_TTL then
				if claim(player, entry.key) then
					break
				end
			end
		end
	end
end

function DuoQueue.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		DuoQueue.leave(player)
		if shared[player] then
			task.spawn(removeShared, player)
		end
	end)
	if not canCross then
		return
	end
	task.spawn(function()
		while true do
			task.wait(DuoTower.QUEUE_POLL)
			if #waiting > 0 then
				local ok, err = pcall(pollOnce)
				if not ok then
					warn("Duo queue:", err)
				end
			end
		end
	end)
end

return DuoQueue
