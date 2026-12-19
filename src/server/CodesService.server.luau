--!strict
-- Redeems codes. The client only sends the text; everything is checked and paid here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Codes = require(script.Parent:WaitForChild("Codes"))
local CodeRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("CodeRules"))

local request = Instance.new("RemoteFunction")
request.Name = "CodeRequest"

-- Group codes (CodeRules: group = true or a group id). IsInGroupAsync asks Roblox fresh; IsInGroup is the older
-- call, which Roblox caches for the session. nil = the check failed, so the player is told to try again.
local function member(player: Player): (number) -> boolean?
	return function(groupId: number): boolean?
		local ok, result = pcall(function()
			local p = player :: any
			if typeof(p.IsInGroupAsync) == "function" then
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
	-- Marked as used first and paid right after, with no wait in between, so it can't pay twice.
	table.insert(data.codes, code)
	data.gold += pay.gold
	data.gems += pay.gems
	data.cores += pay.cores
	return { ok = true, pay = pay }
end

request.Parent = ReplicatedStorage:WaitForChild("RiftfallRemotes")
