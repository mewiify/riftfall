--!strict
-- Right to erasure: deletes one player's data from every store the game keeps, by user ID.
-- This file only holds the rules. It never touches Roblox services itself: it is handed the stores (see
-- Access), so tests can run it against a fake store. The live wiring and the owner check are in
-- DataErasureLive.luau. Checked by tests/erasure.luau and tests/lune/erasure_stores.luau.
--
-- Erases: the ProfileStore save, the Duo rejoin note (PR 184), the Duo Tower board (score and partner, every season up to now), the
-- Duo partner-lock record, the friends board's Tower scores (every season up to now), the weekly challenge board (every week up to now), the social record
-- (friends, gifts, card), the player's guild membership and guild chat lines, and their presence.
-- Running it twice is safe: the second run finds nothing left. Anything that fails is listed in the
-- report so it can be run again.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Social = require(Shared:WaitForChild("Social"):WaitForChild("Social"))

local DataErasure = {}

-- Store names and key formats. They must match the modules that write them (checked by
-- tests/lune/erasure_stores.luau).
DataErasure.PROFILE_STORE = "RiftfallPlayers_v1" -- PlayerData.luau, key "User_<userId>"
DataErasure.DUO = "RiftfallDuo_S" -- DuoBoard.luau, ordered, one per season, key "<userId>"
DataErasure.DUO_PARTNER = "RiftfallDuoPartner_S" -- DuoBoard.luau, one per season, key "<userId>"
DataErasure.DUO_SEEN = "RiftfallDuoSeen_v1" -- DuoBoard.luau, key "u<userId>"
DataErasure.TOWER = "RiftfallTower_S" -- SocialBoards.luau (friends board, PR 206), ordered, one per Tower season (= Duo season), key "<userId>"
DataErasure.WEEKLY = "RiftfallWeekly_W" -- WeeklyBoard.luau, ordered, one per week, key "<userId>"
DataErasure.SOCIAL = "RiftfallSocial_v1" -- SocialStores.luau, key "S_<userId>"
DataErasure.GUILDS = "RiftfallGuilds_v1" -- SocialStores.luau, key "G_<guildId>"
DataErasure.GUILD_NAMES = "RiftfallGuildNames_v1" -- SocialStores.luau, lower-case name -> guild id
DataErasure.PRESENCE = "RiftfallPresence_v1" -- SocialStores.luau, MemoryStore hash map, key "<userId>"
DataErasure.CHAT = "RiftfallGuildChat_v1" -- SocialStores.luau, MemoryStore hash map, key "<guildId>"
DataErasure.DUO_RETURN = "RiftfallDuoReturn_v1" -- DuoReturn.luau (Duo rejoin, PR 184), MemoryStore hash map, key "<userId>"; also runs out after an hour
DataErasure.GUILD_INDEX = "RiftfallGuildIndex_v1" -- SocialStores.luau, MemoryStore sorted map, key "<guildId>"

-- The maps in a social record that are keyed by other players' user IDs.
local PEER_MAPS = { "friends", "incoming", "outgoing", "giftsIn", "sent" }

-- A store as Roblox gives it: GetAsync, UpdateAsync (return nil from the change to leave it alone) and
-- RemoveAsync (returns what was there). MemoryStore maps are wrapped to the same shape.
export type Store = any

export type Access = {
	removeProfile: (key: string) -> boolean, -- ProfileStore:RemoveAsync
	data: (name: string) -> Store, -- DataStoreService:GetDataStore
	ordered: (name: string) -> Store, -- DataStoreService:GetOrderedDataStore
	memory: ((name: string) -> Store)?, -- MemoryStore maps; leave out to skip them
	duoSeason: number, -- the current Duo season (0 = preseason)
	week: number, -- the current weekly challenge week (starts at 1)
}

export type Report = {
	userId: number,
	cleared: { string }, -- "store/key" for every place that held their data and was deleted
	failed: { string }, -- steps that errored; run the erasure again for these
	notes: { string }, -- what happened to their guild and friends
	done: boolean, -- true when nothing failed
}

-- A real Roblox user ID: a whole number above 0. Anything else gives nil.
function DataErasure.validUserId(value: any): number?
	if type(value) ~= "number" or value ~= value or value <= 0 or value >= math.huge or value % 1 ~= 0 then
		return nil
	end
	return value
end

local function hasKey(map: any, userId: number): boolean
	return type(map) == "table" and (map[tostring(userId)] ~= nil or map[userId] ~= nil)
end

local function dropKey(map: any, userId: number): boolean
	if not hasKey(map, userId) then
		return false
	end
	map[tostring(userId)] = nil
	map[userId] = nil
	return true
end

local function countMembers(guild: any): number
	local count = 0
	for _ in guild.members do
		count += 1
	end
	return count
end

-- After the leader leaves: the highest role takes over, oldest member first (the same order as
-- SocialServer's removeMember). Returns the new leader's key, or nil if a leader is still there.
local function passLeader(guild: any): string?
	for _, member in guild.members do
		if type(member) == "table" and member.role == "Leader" then
			return nil
		end
	end
	local best, bestRank, bestJoined = nil, 0, math.huge
	for id, member in guild.members do
		if type(member) == "table" then
			local rank = Social.RoleRank[member.role] or 1
			local joined = tonumber(member.joined) or math.huge
			if rank > bestRank or (rank == bestRank and joined < bestJoined) then
				best, bestRank, bestJoined = id, rank, joined
			end
		end
	end
	if best then
		guild.members[best].role = "Leader"
	end
	return best
end

-- Deletes everything stored for `userId`. Returns the report, or nil and a reason when the user ID is not
-- valid. The stores yield, so call it from a thread that may wait.
function DataErasure.erase(rawUserId: any, access: Access): (Report?, string?)
	local userId = DataErasure.validUserId(rawUserId)
	if not userId then
		return nil, "Not a user ID: it must be a whole number above 0"
	end
	local id = tostring(userId)
	local memory = access.memory
	local report: Report = { userId = userId, cleared = {}, failed = {}, notes = {}, done = false }

	-- Runs one step. `work` returns true when it deleted something.
	local function step(label: string, work: () -> boolean?)
		local ok, found = pcall(work)
		if not ok then
			table.insert(report.failed, label .. ": " .. tostring(found))
		elseif found then
			table.insert(report.cleared, label)
		end
	end

	-- Deletes one key. `open` is access.data, access.ordered or access.memory; it runs inside the step, so
	-- a store that cannot even be opened counts as a failed step, not a stopped erasure.
	local function remove(open: (string) -> Store, name: string, key: string)
		step(name .. "/" .. key, function()
			return open(name):RemoveAsync(key) ~= nil
		end)
	end

	-- 1. The save.
	step(DataErasure.PROFILE_STORE .. "/User_" .. id, function()
		if not access.removeProfile("User_" .. id) then
			error("ProfileStore could not remove it")
		end
		return true
	end)

	-- 2. The social record. It is read first: it says which guild they are in and who their friends are.
	-- If it cannot be read it is left in place, so a second run can still find the guild.
	local readOk, record = pcall(function()
		return access.data(DataErasure.SOCIAL):GetAsync("S_" .. id)
	end)
	if not readOk then
		table.insert(report.failed, DataErasure.SOCIAL .. "/S_" .. id .. " (read): " .. tostring(record))
	elseif type(record) == "table" then
		local failedBefore = #report.failed
		-- 2a. Their guild: leave it, hand on the leader role, or delete the guild if they were the last one.
		local guildId = record.guild
		if type(guildId) == "string" and guildId ~= "" then
			local emptied, newLeader, guildName = false, nil :: string?, nil :: string?
			step(DataErasure.GUILDS .. "/G_" .. guildId, function()
				local changed = false
				access.data(DataErasure.GUILDS):UpdateAsync("G_" .. guildId, function(g: any): any
					changed, emptied, newLeader = false, false, nil
					if type(g) ~= "table" or type(g.members) ~= "table" then
						return nil
					end
					guildName = g.name
					local wasMember = dropKey(g.members, userId)
					local hadRequest = dropKey(g.requests, userId)
					if not wasMember and not hadRequest then
						return nil
					end
					changed = true
					if countMembers(g) == 0 then
						emptied = true
					else
						newLeader = passLeader(g)
					end
					return g
				end)
				return changed
			end)
			if emptied then
				remove(access.data, DataErasure.GUILDS, "G_" .. guildId)
				if type(guildName) == "string" then
					local nameKey = string.lower(guildName)
					step(DataErasure.GUILD_NAMES .. "/" .. nameKey, function()
						local names = access.data(DataErasure.GUILD_NAMES)
						if names:GetAsync(nameKey) ~= guildId then
							return false
						end
						names:RemoveAsync(nameKey)
						return true
					end)
				end
				table.insert(report.notes, "They were the last member, so guild " .. guildId .. " was deleted")
			elseif newLeader then
				table.insert(report.notes, "They led guild " .. guildId .. "; " .. newLeader .. " leads it now")
			end
			if memory then
				if emptied then
					remove(memory, DataErasure.CHAT, guildId)
					remove(memory, DataErasure.GUILD_INDEX, guildId)
				else
					local open: (string) -> Store = memory
					step(DataErasure.CHAT .. "/" .. guildId, function()
						local dropped = false
						open(DataErasure.CHAT):UpdateAsync(guildId, function(list: any): any
							dropped = false
							if type(list) ~= "table" then
								return nil
							end
							local kept = {}
							for _, message in list do
								if type(message) == "table" and tonumber(message.u) == userId then
									dropped = true
								else
									table.insert(kept, message)
								end
							end
							return if dropped then kept else nil
						end)
						return dropped
					end)
				end
			end
		end

		-- 2b. Other players' records that point at them (friends, requests, gifts).
		local others: { [string]: boolean } = {}
		for _, mapName in PEER_MAPS do
			local map = record[mapName]
			if type(map) == "table" then
				for other in map do
					local otherId = DataErasure.validUserId(tonumber(other))
					if otherId and otherId ~= userId then
						others[tostring(otherId)] = true
					end
				end
			end
		end
		local updated = 0
		for other in others do
			step(DataErasure.SOCIAL .. "/S_" .. other .. " (link to them)", function()
				local changed = false
				access.data(DataErasure.SOCIAL):UpdateAsync("S_" .. other, function(r: any): any
					changed = false
					if type(r) ~= "table" then
						return nil
					end
					for _, mapName in PEER_MAPS do
						if dropKey(r[mapName], userId) then
							changed = true
						end
					end
					return if changed then r else nil
				end)
				if changed then
					updated += 1
				end
				return changed
			end)
		end
		if updated > 0 then
			table.insert(report.notes, "Removed them from " .. updated .. " other player(s)' friends, requests or gifts")
		end

		-- 2c. Their own record. Kept if 2a or 2b failed, so the next run can still find their guild and friends.
		if #report.failed == failedBefore then
			remove(access.data, DataErasure.SOCIAL, "S_" .. id)
		else
			table.insert(report.failed, DataErasure.SOCIAL .. "/S_" .. id .. ": kept until the steps above work")
		end
	end

	-- 3. Duo Tower: the board and partner for every season so far, and the partner-lock record. Also the
	-- friends board's Tower score, which uses the same seasons. (The guild board only keeps guild totals.)
	for season = 0, math.max(0, math.floor(access.duoSeason)) do
		remove(access.ordered, DataErasure.DUO .. season, id)
		remove(access.data, DataErasure.DUO_PARTNER .. season, id)
		remove(access.ordered, DataErasure.TOWER .. season, id)
	end
	remove(access.data, DataErasure.DUO_SEEN, "u" .. id)

	-- 4. Weekly challenge board, every week so far.
	for week = 1, math.max(1, math.floor(access.week)) do
		remove(access.ordered, DataErasure.WEEKLY .. week, id)
	end

	-- 5. Presence and the Duo rejoin note (both also run out by themselves, after minutes and an hour).
	if memory then
		remove(memory, DataErasure.PRESENCE, id)
		remove(memory, DataErasure.DUO_RETURN, id)
	end

	report.done = #report.failed == 0
	return report, nil
end

return DataErasure
