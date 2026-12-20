--!strict
-- Live event config: reads the entry "events" from the live config on the Creator Hub (Configs page, type JSON) and
-- applies it with Events.setLive, so the team can set an event's dates, banner heroes, pull costs and floor rewards
-- without a game update. The format is in docs/EVENTS.md. A wrong entry is refused (the event keeps what shipped)
-- and the reason is printed in the server output.
--
-- Clients get the same entry through the ReplicatedStorage attribute "LiveEvents" and apply it the same way
-- (src/client/LiveEvents.client.luau), so the Events screen shows the same dates and rewards.

local ConfigService = game:GetService("ConfigService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Events = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Events"))

local KEY = "events"

local function apply(snapshot: any)
	local live = snapshot:GetValue(KEY)
	if typeof(live) == "string" then -- saved as text instead of JSON
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, live)
		if not ok then
			warn(`Live config "{KEY}" is not valid JSON, so every event keeps what shipped`)
		end
		live = if ok then decoded else nil
	end
	if live ~= nil and typeof(live) ~= "table" then
		warn('Live config "events" must be a JSON object, like { "Winter": { "start": "2026-12-21" } }')
		live = nil
	end
	for _, problem in Events.setLive(live) do
		warn(problem)
	end
	ReplicatedStorage:SetAttribute("LiveEvents", if live then HttpService:JSONEncode(live) else nil)
end

task.spawn(function()
	for _ = 1, 5 do
		local ok, snapshot = pcall(function()
			return (ConfigService :: any):GetConfigAsync()
		end)
		if ok and snapshot then
			apply(snapshot)
			snapshot.UpdateAvailable:Connect(function()
				snapshot:Refresh()
				apply(snapshot)
			end)
			return
		end
		task.wait(30)
	end
	warn("Live config could not be read; events use what shipped")
end)
