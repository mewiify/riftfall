--!strict
-- Starts the friends and guild leaderboards (SocialBoards.luau) and their remote. No screen yet.
--
-- Remote (read-only): ReplicatedStorage.RiftfallRemotes.BoardRequest, a RemoteFunction.
--   BoardRequest:InvokeServer("friends") -> {
--     ok = true, kind = "friends", season = number, endsIn = seconds left in the season (or nil),
--     partial = boolean, -- true: some friends' scores could not be read this time
--     entries = { { rank, userId, name, floor, you } }, -- you and up to 50 friends, best first
--   }
--   BoardRequest:InvokeServer("guild") -> {
--     ok = true, kind = "guild", season, endsIn, partial,
--     entries = { { rank, guildId, name, floors, yours } }, -- top 50 guilds; floors = members' sum
--   }
--   Anything else -> { ok = false, reason = "bad request" }. More than 6 calls in 30 seconds ->
--   { ok = false, reason = "slow down" }. A server error -> { ok = false, reason = "try again" }.
-- Equal scores share a rank. Both boards rank this Tower season's best floor. The client only names a
-- board: every score comes from the server-held save (PlayerData.towerSeasonBest), checked once a
-- minute and when a player joins or leaves.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local DuoTower = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("DuoTower"))
local BoardRules = require(script.Parent:WaitForChild("BoardRules"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local RateLimit = require(script.Parent:WaitForChild("RateLimit"))
local SocialBoards = require(script.Parent:WaitForChild("SocialBoards"))
local SocialServer = require(script.Parent:WaitForChild("SocialServer"))
local Stores = require(script.Parent:WaitForChild("SocialStores"))

local CHECK_SECONDS = 60

local limit = RateLimit.new(6, 30)

local function socialRecord(userId: number): any
	local record = Stores.getSocial(userId) -- errors when the store fails
	return if type(record) == "table" then record else {}
end

-- A leaving player's Tower best, read before PlayerData closes the save (its leave handler may run first).
local leavingScore: { [number]: number } = {}
PlayerData.beforeLeave(function(player: Player, data: any)
	leavingScore[player.UserId] = PlayerData.towerSeasonBest(data)
end)

local boards = SocialBoards.new({
	season = function(): number
		return DuoTower.season(os.time())
	end,
	clock = os.clock,
	ordered = function(name: string): any
		return DataStoreService:GetOrderedDataStore(name)
	end,
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	budget = function(): number
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetAsync)
	end,
	scoreOf = function(userId: number): number?
		if leavingScore[userId] then
			return leavingScore[userId] -- read just before the save closed (the player is leaving)
		end
		local player = Players:GetPlayerByUserId(userId)
		local data = if player then PlayerData.get(player) else nil
		return if data then PlayerData.towerSeasonBest(data) else nil
	end,
	guildIdOf = function(userId: number): string?
		local player = assert(Players:GetPlayerByUserId(userId), "Player left")
		return SocialServer.guildId(player) -- from memory: this runs every minute
	end,
	guild = function(id: string): { name: string, members: { string } }?
		local guild = Stores.getGuild(id) -- errors when the store fails
		if type(guild) ~= "table" or type(guild.members) ~= "table" then
			return nil
		end
		local members = {}
		for key in guild.members do
			table.insert(members, tostring(key))
		end
		return { name = if type(guild.name) == "string" then guild.name else "Guild", members = members }
	end,
	friendsOf = function(userId: number): ({ number }, { number })
		local gameFriends = {}
		for key in socialRecord(userId).friends or {} do
			local id = tonumber(key)
			if id then
				table.insert(gameFriends, id)
			end
		end
		local robloxFriends = {}
		pcall(function()
			local pages = Players:GetFriendsAsync(userId)
			while #robloxFriends < BoardRules.FRIENDS_CAP do
				for _, friend in pages:GetCurrentPage() do
					table.insert(robloxFriends, friend.Id)
				end
				if pages.IsFinished then
					break
				end
				pages:AdvanceToNextPageAsync()
			end
		end)
		return gameFriends, robloxFriends
	end,
	namesOf = function(userIds: { number }): { [number]: string }
		local found = {}
		for _, info in UserService:GetUserInfosByUserIdsAsync(userIds) do
			found[info.Id] = info.Username
		end
		return found
	end,
	allow = function(userId: number): boolean
		local player = Players:GetPlayerByUserId(userId)
		return player ~= nil and limit(player)
	end,
	endsIn = function(): number?
		return DuoTower.secondsLeft(os.time())
	end,
	log = warn,
})

local request = Instance.new("RemoteFunction")
request.Name = "BoardRequest"
request.OnServerInvoke = function(player: Player, ...: any): any
	local ok, result = pcall(boards.handle, player.UserId, ...)
	if ok then
		return result
	end
	warn("Friends and guild boards:", result)
	return { ok = false, reason = "try again" }
end
request.Parent = ReplicatedStorage:WaitForChild("RiftfallRemotes")

local function onPlayerAdded(player: Player)
	if PlayerData.wait(player, 30) and player.Parent then
		pcall(boards.refresh, player.UserId, true)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	pcall(boards.refresh, player.UserId)
	leavingScore[player.UserId] = nil
	boards.forget(player.UserId)
end)

-- Once a minute: save scores that went up, then sum the guilds that changed.
task.spawn(function()
	while true do
		task.wait(CHECK_SECONDS)
		for _, player in Players:GetPlayers() do
			pcall(boards.refresh, player.UserId)
		end
		pcall(boards.flushGuilds)
	end
end)
