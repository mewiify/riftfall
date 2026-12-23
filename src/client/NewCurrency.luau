--!strict
-- A pop-up the first time a player earns a new currency (Earl, 2026-12-22). Gold and gems are there from the start.
-- The words are tips (Shared/Progression/Tips), so the server already remembers which ones a player has seen.
-- It waits for the player's next free moment in the hub (HubPopups).

local HubPopups = require(script.Parent:WaitForChild("HubPopups"))
local Tips = require(script.Parent:WaitForChild("Tips"))

local ORDER = { "cores", "shards", "bells" } -- tip ids

local NewCurrency = {}

local waiting: { [string]: boolean } = {}
local running = false

local function run()
	if running then
		return
	end
	running = true
	while next(waiting) do
		if Tips.ready() then
			for _, id in ORDER do
				if waiting[id] and Tips.seen(id) then
					waiting[id] = nil
				elseif waiting[id] and HubPopups.takeHome() then
					waiting[id] = nil
					Tips.show(id)
				end
			end
		end
		task.wait(0.5)
	end
	running = false
end

-- HubUI calls this with fresh hub data.
function NewCurrency.check(view: any)
	local have = { cores = view.cores, shards = view.shards, bells = view.winter and view.winter.bells }
	for _, id in ORDER do
		if (have[id] or 0) > 0 and not Tips.seen(id) then
			waiting[id] = true
		end
	end
	if next(waiting) then
		task.spawn(run)
	end
end

return NewCurrency
