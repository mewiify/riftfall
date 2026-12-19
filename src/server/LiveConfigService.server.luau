--!strict
-- Reads the live config (Creator Hub > Configs) and puts its numbers into the game: the rules and safe
-- defaults are in Shared/Progression/LiveValues.luau. Same ConfigService pattern as Codes.luau.
-- The numbers in use are copied to attributes on ReplicatedStorage.LiveValues, so each player's copy
-- (LiveValues.client.luau) matches the server.

local ConfigService = game:GetService("ConfigService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LiveValues = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("LiveValues"))

local folder = Instance.new("Folder")
folder.Name = "LiveValues"
folder.Parent = ReplicatedStorage

local function publish(used: { [string]: number })
	for key, value in used do
		folder:SetAttribute(key, value)
	end
end

publish(LiveValues.apply(function()
	return nil -- the defaults until the live config arrives
end))

local function load(snapshot: any)
	publish(LiveValues.apply(function(key: string)
		return snapshot:GetValue(key)
	end))
end

task.spawn(function()
	for _ = 1, 5 do
		local ok, result = pcall(function()
			return (ConfigService :: any):GetConfigAsync()
		end)
		if ok and result then
			load(result)
			result.UpdateAvailable:Connect(function()
				local refreshed = pcall(function()
					result:Refresh()
				end)
				if refreshed then
					load(result)
				end
			end)
			return
		end
		task.wait(30)
	end
	warn("Live config could not be read; the game's own numbers are used")
end)
