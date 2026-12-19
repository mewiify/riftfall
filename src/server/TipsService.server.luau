--!strict
-- Remembers which first-time tips each player has seen (Shared/Progression/Tips), so every tip shows once
-- per account, on any device. The client's Tips module asks for the list on join and reports each tip it shows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local RateLimit = require(script.Parent:WaitForChild("RateLimit"))
local Tips = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Tips"))

local allow = RateLimit.new(40, 10) -- a few fights can bring several tips at once; this only stops spam

local request = Instance.new("RemoteFunction")
request.Name = "TipsRequest"

request.OnServerInvoke = function(player: Player, action: any, ids: any)
	if not allow(player) then
		return nil
	end
	local data = PlayerData.wait(player, 15)
	if not data then
		return nil
	end
	local seen = (data :: any).tips
	if typeof(seen) ~= "table" then
		return nil
	end
	if action == "get" then
		return table.clone(seen)
	elseif action == "seen" and typeof(ids) == "table" then
		local n = 0
		for _, id in ids do
			n += 1
			if n > Tips.count() then
				break
			end
			if Tips.valid(id) then
				seen[id] = true
			end
		end
		return true
	end
	return nil
end

request.Parent = ReplicatedStorage:WaitForChild("RiftfallRemotes")
