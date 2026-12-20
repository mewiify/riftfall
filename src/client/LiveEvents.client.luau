--!strict
-- Applies the live event config the server copied to ReplicatedStorage (attribute "LiveEvents"), so this client's
-- Events module has the same dates, banner heroes, costs and floor rewards as the server.
-- See src/server/LiveEvents.server.luau.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Events = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Events"))

local function apply()
	local text = ReplicatedStorage:GetAttribute("LiveEvents")
	local live = nil
	if typeof(text) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, text)
		live = if ok then decoded else nil
	end
	Events.setLive(live) -- the server already printed any problems
end

apply()
ReplicatedStorage:GetAttributeChangedSignal("LiveEvents"):Connect(apply)
