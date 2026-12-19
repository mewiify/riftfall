--!strict
-- The codes players can redeem. Server only, so players can't read the list.
--
-- Two places hold codes:
--   1. The live config "codes" on the Creator Hub (Configs page, type JSON). New codes there work within
--      minutes, without a game update. Example: { "MYCODE": { "gems": 1, "expires": "2026-12-31" } }
--      Group-only code: add "group": true (the group that owns the game) or "group": 12345 (that group's id).
--   2. CODES below, for codes that ship with an update.
-- Write codes in capitals. Codes and their rewards need an OK from Earl, Gabr or Spencer; none is decided yet.

local ConfigService = game:GetService("ConfigService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CodeRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("CodeRules"))

local CODES: { [string]: CodeRules.Code } = {}

if RunService:IsStudio() then
	CODES.TEST = { gold = 1 } -- placeholder, works in Studio only
	CODES.TESTOLD = { gold = 1, expires = "2020-01-01" }
	CODES.TESTGROUP = { gold = 1, group = true } -- needs the game's group; in a person-owned place it never pays
end

local Codes = {}

local snapshot: any = nil
task.spawn(function()
	for _ = 1, 5 do
		local ok, result = pcall(function()
			return (ConfigService :: any):GetConfigAsync()
		end)
		if ok and result then
			snapshot = result
			result.UpdateAvailable:Connect(function()
				result:Refresh()
			end)
			return
		end
		task.wait(30)
	end
end)

-- Every code that exists right now. A live code replaces a shipped one with the same name.
function Codes.all(): { [string]: CodeRules.Code }
	local all = table.clone(CODES)
	local live = if snapshot then snapshot:GetValue("codes") else nil
	if typeof(live) == "string" then -- saved as text instead of JSON
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, live)
		live = if ok then decoded else nil
	end
	if typeof(live) == "table" then
		for name, entry in live do
			local code = CodeRules.clean(name)
			if code and typeof(entry) == "table" then
				all[code] = entry
			end
		end
	end
	return all
end

return Codes
