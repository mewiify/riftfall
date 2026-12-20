--!strict
-- Saves each player's settings (volumes, mute, Auto, battle speed, text size, reduced motion and effects) in their profile, so they follow the player
-- to any device. The client's Settings module loads them on join and sends changes back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local RateLimit = require(script.Parent:WaitForChild("RateLimit"))

-- What each setting may hold. Anything else the client sends is ignored.
local CHECKS: { [string]: (any) -> any } = {
	music = function(v)
		return if typeof(v) == "number" and v == v then math.clamp(v, 0, 1) else nil
	end,
	effects = function(v)
		return if typeof(v) == "number" and v == v then math.clamp(v, 0, 1) else nil
	end,
	muted = function(v)
		return if typeof(v) == "boolean" then v else nil
	end,
	auto = function(v)
		return if typeof(v) == "boolean" then v else nil
	end,
	speed = function(v) -- 3 only does something for Rift Pass owners; BattleService checks that
		return if v == 1 or v == 2 or v == 3 then v else nil
	end,
	-- Accessibility. Kept inside the existing settings entry; a save without them uses the client's defaults.
	textSize = function(v)
		return if v == 1 or v == 2 or v == 3 then v else nil
	end,
	reducedMotion = function(v)
		return if v == "device" or v == "on" or v == "off" then v else nil
	end,
	reducedEffects = function(v)
		return if typeof(v) == "boolean" then v else nil
	end,
}

local request = Instance.new("RemoteFunction")
request.Name = "SettingsRequest"

local allow = RateLimit.new(10, 5)

local lastSet: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player)
	lastSet[player] = nil
end)

request.OnServerInvoke = function(player: Player, action: any, values: any)
	if not allow(player) then
		-- The client asks once on join and sends at most one batch a second, so this only stops spam.
		-- false makes a real client try its change again shortly, as for the 0.5 second check below.
		return if action == "set" then false else nil
	end
	local data = PlayerData.wait(player, 15)
	if not data then
		return nil
	end
	local saved = (data :: any).settings
	if action == "get" then
		return table.clone(saved)
	elseif action == "set" and typeof(values) == "table" then
		local now = os.clock()
		if lastSet[player] and now - lastSet[player] < 0.5 then
			return false -- the client batches its changes, so this only stops spam
		end
		lastSet[player] = now
		for key, check in CHECKS do
			local value = check(values[key])
			if value ~= nil then
				saved[key] = value
			end
		end
		return true
	end
	return nil
end

request.Parent = ReplicatedStorage:WaitForChild("RiftfallRemotes")
