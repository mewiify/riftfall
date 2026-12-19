--!strict
-- Runs the analytics that are not tied to one action (see Analytics.luau): the onboarding funnel checks and
-- the clients' FPS and device reports. Money is logged where it changes, one line each.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)
local RateLimit = require(script.Parent.RateLimit)
local Analytics = require(script.Parent.Analytics)

local CHECK_EVERY = 10 -- seconds between funnel checks; steps still go out in order, just a little later

-- Client -> server: (fps, device) every few minutes from ClientStats.client.luau.
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local clientStats = Instance.new("RemoteEvent")
clientStats.Name = "ClientStats"
clientStats.Parent = remotes

local allow = RateLimit.new(2, 60) -- the client sends one every 5 minutes; anything faster is dropped

clientStats.OnServerEvent:Connect(function(player: Player, fps: any, device: any)
	if allow(player) then
		Analytics:client(player, fps, device) -- checks, clamps and buckets the numbers; bad ones are dropped
	end
end)

local function onPlayer(player: Player)
	local data = PlayerData.wait(player)
	if data and player.Parent == Players then
		Analytics:joined(player, data)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	Analytics:forget(player)
end)

-- Funnel steps come from save entries that many scripts change, so they are checked here on a timer.
while true do
	task.wait(CHECK_EVERY)
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data then
			Analytics:progress(player, data)
		end
	end
end
