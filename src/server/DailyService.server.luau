--!strict
-- Answers the Rewards page: daily tasks and the login calendar (see DailyRewards.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)
local DailyRewards = require(script.Parent.DailyRewards)
local Analytics = require(script.Parent.Analytics)

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local dailyRequest = Instance.new("RemoteFunction")
dailyRequest.Name = "DailyRequest"
dailyRequest.Parent = remotes
if not remotes:FindFirstChild("DailyUpdate") then
	local update = Instance.new("RemoteEvent")
	update.Name = "DailyUpdate"
	update.Parent = remotes
end

dailyRequest.OnServerInvoke = function(player: Player, action: any, arg: any)
	local handler = if typeof(action) == "string" then DailyRewards.handlers[action] else nil
	if not handler then
		return { ok = false, message = "Unknown request" }
	end
	local data = PlayerData.wait(player)
	if not data then
		return { ok = false, message = "Still loading" }
	end
	local ok, result = handler(player, data, arg)
	if ok and action ~= "swap" then Analytics:paid(player, data, result, "TimedReward", "daily_" .. action) end -- claimTask, claimCalendar, claimAll
	return {
		ok = ok,
		message = if ok then nil else result,
		result = if ok then result else nil,
		daily = DailyRewards.view(player, data),
	}
end
