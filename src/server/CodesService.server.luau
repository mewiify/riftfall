--!strict
-- Redeems codes. The client only sends the text; everything is checked and paid here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Codes = require(script.Parent:WaitForChild("Codes"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local CodeRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("CodeRules"))

local request = Instance.new("RemoteFunction")
request.Name = "CodeRequest"

-- Group codes (CodeRules: group = true or a group id). IsInGroupAsync asks Roblox fresh; IsInGroup is the older
-- call, which Roblox caches for the session. nil = the check failed, so the player is told to try again.
local function member(player: Player): (number) -> boolean?
	return function(groupId: number): boolean?
		-- Reading a member a Player doesn't have throws, so look IsInGroupAsync up in its own pcall:
		-- otherwise a missing method would skip the IsInGroup fallback and every group code would fail.
		local p = player :: any
		local hasAsync = pcall(function()
			return p.IsInGroupAsync
		end) and typeof(p.IsInGroupAsync) == "function"
		local ok, result = pcall(function()
			if hasAsync then
				return p:IsInGroupAsync(groupId)
			end
			return p:IsInGroup(groupId)
		end)
		if ok and typeof(result) == "boolean" then
			return result
		end
		return nil
	end
end
local ownerGroup: number? = if game.CreatorType == Enum.CreatorType.Group then game.CreatorId else nil

local WAIT = 1 -- seconds between tries, so nobody can guess codes quickly
local lastTry: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player)
	lastTry[player] = nil
end)

request.OnServerInvoke = function(player: Player, text: any)
	local now = os.clock()
	if lastTry[player] and now - lastTry[player] < WAIT then
		return { ok = false, message = "Wait a moment and try again" }
	end
	lastTry[player] = now
	local data: any = PlayerData.wait(player, 15)
	if not data then
		return { ok = false, message = "Still loading" }
	end
	local code = CodeRules.clean(text)
	local pay, problem = CodeRules.check(Codes.all(), data.codes, code, os.time(), member(player), ownerGroup)
	if not pay then
		return { ok = false, message = problem }
	end
	-- The group check above waits on Roblox, and a second request can arrive in that time (WAIT is only 1 s).
	-- So look again now: marking and paying below have no wait in between, so this check can't be raced.
	if table.find(data.codes, code) then
		return { ok = false, message = "You already used that code" }
	end
	table.insert(data.codes, code)
	data.gold += pay.gold
	data.gems += pay.gems
	data.cores += pay.cores
	Analytics:paid(player, data, pay, "Gameplay", "code")
	return { ok = true, pay = pay }
end

request.Parent = ReplicatedStorage:WaitForChild("RiftfallRemotes")
