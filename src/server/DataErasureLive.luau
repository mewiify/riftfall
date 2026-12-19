--!strict
-- Runs a right-to-erasure request against the real stores (the rules are in DataErasure.luau).
-- Two ways in, both owner only:
--   * the dev panel: Progress tab, "Right to erasure" (DevService checks it is the game's owner), or
--   * Studio's command bar, with the place open and API access on:
--       require(game.ServerScriptService.Server.DataErasureLive).run(123456789)
-- Clients cannot reach this module. Roblox sends erasure requests by its Right to Erasure webhook or
-- message; run this with the user ID from that request.
-- The player must be offline: a running session would save their data again when they leave. That is checked
-- with the save's session lock, which Studio can read too (DataStores are shared with the live game).
-- In Studio the MemoryStore is separate from the live game's, so the MemoryStore steps are left out and
-- reported as skipped; they run out by themselves (guild chat after 30 days, the guild list after 45).

local DataStoreService = game:GetService("DataStoreService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataErasure = require(script.Parent.DataErasure)
local ProfileStore = require(script.Parent.Packages.ProfileStore)
local Progression = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression")
local DuoTower = require(Progression:WaitForChild("DuoTower"))
local WeeklyChallenge = require(Progression:WaitForChild("WeeklyChallenge"))

local CHAT_SECONDS = 30 * 86400 -- how long guild chat is kept, as in SocialStores.luau

local DataErasureLive = {}

local profiles: any = nil -- the save store, made on first use
local running: { [number]: boolean } = {}

-- A MemoryStore hash or sorted map in the shape DataErasure expects.
local function memoryMap(name: string): any
	local map: any = if name == DataErasure.GUILD_INDEX
		then MemoryStoreService:GetSortedMap(name)
		else MemoryStoreService:GetHashMap(name)
	return {
		GetAsync = function(_, key: string): any
			return map:GetAsync(key)
		end,
		UpdateAsync = function(_, key: string, change: (any) -> any): any
			return map:UpdateAsync(key, change, CHAT_SECONDS)
		end,
		RemoveAsync = function(_, key: string): any
			map:RemoveAsync(key)
			return nil
		end,
	}
end

local function access(): DataErasure.Access
	profiles = profiles or ProfileStore.New(DataErasure.PROFILE_STORE)
	local now = os.time()
	return {
		removeProfile = function(key: string): boolean
			return profiles:RemoveAsync(key)
		end,
		data = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		memory = if RunService:IsStudio() then nil else memoryMap,
		duoSeason = DuoTower.season(now),
		week = WeeklyChallenge.weekOf(now),
	}
end

-- Erases one player. Returns whether it all worked and a short summary; the full list goes to the output.
function DataErasureLive.run(rawUserId: any): (boolean, string)
	local userId = DataErasure.validUserId(rawUserId)
	if not userId then
		return false, "Not a user ID: it must be a whole number above 0"
	end
	if running[userId] then
		return false, "Already erasing " .. userId
	end
	if Players:GetPlayerByUserId(userId) then
		return false, "They are in this server. Kick them, wait a minute, then try again"
	end
	-- Their save's session lock says whether a server has it open, live game or Studio alike.
	profiles = profiles or ProfileStore.New(DataErasure.PROFILE_STORE)
	local read, profile = pcall(function()
		return profiles:GetAsync("User_" .. userId)
	end)
	if not read then
		return false, "Couldn't read their save to check whether they are online, try again"
	end
	if profile and DataErasure.liveSession(profile.Session, profile.KeyInfo and profile.KeyInfo.UpdatedTime, os.time()) then
		return false, "Their save is open in a game server. Try again after they leave"
	end
	if not RunService:IsStudio() then
		local checked, online = pcall(function()
			return MemoryStoreService:GetHashMap(DataErasure.PRESENCE):GetAsync(tostring(userId))
		end)
		if not checked then
			return false, "Couldn't check whether they are online, try again"
		elseif online ~= nil then
			return false, "They are playing in another server. Try again after they leave"
		end
	end

	running[userId] = true
	local ok, report, problem = pcall(DataErasure.erase, userId, access())
	running[userId] = nil
	if not ok or not report then
		return false, "Erasure stopped: " .. tostring(if ok then problem else report)
	end
	print(("Data erasure for %d: %d place(s) cleared, %d failed"):format(userId, #report.cleared, #report.failed))
	for _, line in report.cleared do
		print("  cleared", line)
	end
	for _, line in report.notes do
		print("  note", line)
	end
	for _, line in report.failed do
		warn("  FAILED", line)
	end
	for _, line in report.skipped do
		warn("  SKIPPED (Studio's MemoryStore is not the live one)", line)
	end
	local skippedNote = if #report.skipped > 0
		then (" %d MemoryStore step(s) skipped in Studio; they run out by themselves within 45 days."):format(#report.skipped)
		else ""
	if report.done then
		return true, ("Erased %d: %d place(s) held data, all deleted.%s"):format(userId, #report.cleared, skippedNote)
	end
	return false, ("Erased %d with %d failure(s); see the output and run it again"):format(userId, #report.failed)
end

return DataErasureLive
