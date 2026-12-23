--!strict
-- Reads the live config (Creator Hub > Configs) and puts its numbers into the game: the rules and safe
-- defaults are in Shared/Progression/LiveValues.luau. Same ConfigService pattern as Codes.luau.
-- The numbers in use are copied to attributes on ReplicatedStorage.LiveValues, so each player's copy
-- (LiveValues.client.luau) matches the server.

local ConfigService = game:GetService("ConfigService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression")
local LiveValues = require(Progression:WaitForChild("LiveValues"))
local LiveNews = require(Progression:WaitForChild("LiveNews"))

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

-- The News "Now" page (LiveNews.luau): the "news" JSON is sent to players as the "news" attribute (JSON
-- text). Each player's copy checks and tidies it with LiveNews.clean, which also drops events outside their
-- days, so an event starts and ends on time without a config change. Oversized or broken JSON sends nothing.
local NEWS_LIMIT = 20000 -- characters
local function publishNews(raw: any)
	if typeof(raw) == "string" then -- saved as text instead of JSON
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		raw = if ok then decoded else nil
	end
	local text = nil
	if typeof(raw) == "table" then
		local ok, encoded = pcall(HttpService.JSONEncode, HttpService, raw)
		text = if ok and #encoded <= NEWS_LIMIT then encoded else nil
	end
	folder:SetAttribute(LiveNews.KEY, text)
end

local function load(snapshot: any)
	publish(LiveValues.apply(function(key: string)
		return snapshot:GetValue(key)
	end))
	local ok, raw = pcall(function()
		return snapshot:GetValue(LiveNews.KEY)
	end)
	publishNews(if ok then raw else nil)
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
