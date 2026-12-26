--!strict
-- Right to erasure: deletes one player's data from every store the game keeps, by user ID.
-- This file only holds the rules. It never touches Roblox services itself: it is handed the stores (see
-- Access), so tests can run it against a fake store. The live wiring and the owner check are in
-- DataErasureLive.luau. Checked by tests/erasure.luau and tests/lune/erasure_stores.luau.
--
-- Erases: the ProfileStore save, the Duo rejoin note (PR 184), the Duo Tower board (score and partner, every season up to now), the
-- Duo partner-lock record, the friends board's Tower scores (every season up to now), the weekly challenge board (every week up to now), the social record
-- (friends, gifts, card), the player's guild membership, a guild join request they have waiting, guild chat lines, their presence,
-- and their party entries (PR 182). When they were a guild's last member, the guild's friends board rows (PR 206) go too.
-- MemoryStore steps need a live server: Studio's MemoryStore is separate, so DataErasureLive leaves them out there and
-- the report lists them as skipped.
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
DataErasure.GUILD_BOARD = "RiftfallGuildBoard_S" -- SocialBoards.luau (guild board, PR 206), ordered, one per season, key "<guildId>"
DataErasure.GUILD_BOARD_NAME = "RiftfallGuildBoardName_S" -- SocialBoards.luau (PR 206), one per season, key "<guildId>" -> guild name
DataErasure.PARTY = "RiftfallParty_v1" -- SocialStores.luau (parties, PR 182), MemoryStore hash map, keys "U_<userId>" and "I_<userId>"; runs out after 3 hours
DataErasure.ASSUME_DEAD = 630 -- seconds; as ProfileStore's ASSUME_DEAD, a save lock not refreshed for this long belongs to a crashed server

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
	skipped: { string }, -- MemoryStore steps left out because there was no live MemoryStore (Studio)
	done: boolean, -- true when nothing failed
}

-- True while the player's save is open in a game server: ProfileStore's session lock is set and the save
-- was written in the last ASSUME_DEAD seconds (a running server saves every 5 minutes). Erasing then would
-- be undone when that server saves again. `updatedMs` is the save's DataStoreKeyInfo.UpdatedTime.
function DataErasure.liveSession(session: any, updatedMs: number?, now: number): boolean
	if session == nil then
		return false
	end
	if type(updatedMs) ~= "number" then
		return true -- locked, and no time to tell how old the lock is
	end
	return now - updatedMs / 1000 < DataErasure.ASSUME_DEAD
end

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
	local report: Report = { userId = userId, cleared = {}, failed = {}, notes = {}, skipped = {}, done = false }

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

	-- A MemoryStore key, or a line in report.skipped when there is no live MemoryStore.
	local function removeMemory(name: string, key: string)
		if memory then
			remove(memory, name, key)
		else
			table.insert(report.skipped, name .. "/" .. key)
		end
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
					-- The weekly goals keep what each member added and collected under their user ID.
					local goals = if type(g.goals) == "table" then g.goals else {}
					local helped = dropKey(goals.contrib, userId)
					local collected = dropKey(goals.claimed, userId)
					if not (wasMember or hadRequest or helped or collected) then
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
				-- The guild's rows on the guild board (PR 206) carry its name, which a player chose.
				for season = 0, math.max(0, math.floor(access.duoSeason)) do
					remove(access.ordered, DataErasure.GUILD_BOARD .. season, guildId)
					remove(access.data, DataErasure.GUILD_BOARD_NAME .. season, guildId)
				end
				table.insert(report.notes, "They were the last member, so guild " .. guildId .. " was deleted")
			elseif newLeader then
				table.insert(report.notes, "They led guild " .. guildId .. "; " .. newLeader .. " leads it now")
			end
			if not memory then
				table.insert(report.skipped, DataErasure.CHAT .. "/" .. guildId)
				if emptied then
					table.insert(report.skipped, DataErasure.GUILD_INDEX .. "/" .. guildId)
				end
			else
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

		-- 2a'. A join request waiting in another guild (record.applied): the guild keeps it under their user ID, with their name.
		local appliedId = record.applied
		if type(appliedId) == "string" and appliedId ~= "" and appliedId ~= guildId then
			step(DataErasure.GUILDS .. "/G_" .. appliedId .. " (join request)", function()
				local dropped = false
				access.data(DataErasure.GUILDS):UpdateAsync("G_" .. appliedId, function(g: any): any
					dropped = type(g) == "table" and dropKey(g.requests, userId)
					return if dropped then g else nil
				end)
				return dropped
			end)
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
	-- Their partners' board rows name them too ("best floor with <name>"). Find those partners first: the
	-- partner-lock record (the current partner) and their own rows, which keep the partner's ID since the
	-- 2026-12-22 audit. Then swap their name in each partner's row for "Deleted player". (A partner's row from
	-- before that, a plain name in an older season, can't be matched to them and is left.)
	local partners: { [number]: boolean } = {} -- true: their current locked partner
	pcall(function()
		local seenRecord = access.data(DataErasure.DUO_SEEN):GetAsync("u" .. id)
		local partner = if type(seenRecord) == "table" then DataErasure.validUserId(tonumber(seenRecord.partner)) else nil
		if partner then
			partners[partner] = true
		end
	end)
	for season = 0, math.max(0, math.floor(access.duoSeason)) do
		pcall(function()
			local own = access.data(DataErasure.DUO_PARTNER .. season):GetAsync(id)
			local partner = if type(own) == "table" then DataErasure.validUserId(own.id) else nil
			if partner and partners[partner] == nil then
				partners[partner] = false
			end
		end)
	end
	local current = math.max(0, math.floor(access.duoSeason))
	for partner, locked in partners do
		for season = 0, current do
			step(DataErasure.DUO_PARTNER .. season .. "/" .. partner .. " (their name)", function()
				local changed = false
				access.data(DataErasure.DUO_PARTNER .. season):UpdateAsync(tostring(partner), function(entry: any): any
					changed = false
					-- A row with their ID, or (this season, when they were locked together) a plain name.
					local named = (type(entry) == "table" and entry.id == userId) or (locked and type(entry) == "string" and season == current)
					if not named then
						return nil
					end
					changed = true
					return "Deleted player"
				end)
				return changed
			end)
		end
	end

	for season = 0, math.max(0, math.floor(access.duoSeason)) do
		remove(access.ordered, DataErasure.DUO .. season, id)
		remove(access.data, DataErasure.DUO_PARTNER .. season, id)
		remove(access.ordered, DataErasure.TOWER .. season, id)
	end
	-- Removing the lock record also frees their partner's lock (and the name kept in the partner's save) the
	-- next time the partner opens Duo Tower (BattleService refreshLock).
	remove(access.data, DataErasure.DUO_SEEN, "u" .. id)

	-- 4. Weekly challenge board, every week so far.
	for week = 1, math.max(1, math.floor(access.week)) do
		remove(access.ordered, DataErasure.WEEKLY .. week, id)
	end

	-- 5. Presence, the Duo rejoin note and their party entries (these also run out by themselves, after
	-- minutes, an hour and 3 hours). A party they were in is kept by its leader's server and ends with the session.
	removeMemory(DataErasure.PRESENCE, id)
	removeMemory(DataErasure.DUO_RETURN, id)
	removeMemory(DataErasure.PARTY, "U_" .. id)
	removeMemory(DataErasure.PARTY, "I_" .. id)

	report.done = #report.failed == 0
	return report, nil
end

return DataErasure
