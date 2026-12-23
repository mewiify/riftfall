--!strict
-- Decides when each first-time tip comes up (Tips.luau draws them, Shared/Progression/Tips has the words):
--   * fights: the first fight after the guided one (turns, rows), the first ability, the first combo, and the first loss on time
--   * hub screens: the first time each one opens (HubUI sets the RiftfallGui "Panel" attribute)
--   * the Rewards page: AFK rewards
-- Screen tips take the one pop-up of this return to the hub (HubPopups). If it is used up, the tip waits for
-- the next time its screen opens.
-- During the guided first battle nothing pops up; winning it marks what it taught as seen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubPopups = require(script.Parent:WaitForChild("HubPopups"))
local Tips = require(script.Parent:WaitForChild("Tips"))
local TipData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Tips"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent

local tutorial = false -- the guided first battle is running
local sides: { [string]: string } = {} -- unit id -> "P" or "E" in the running fight

local function remember(state: any)
	if typeof(state) == "table" and typeof(state.units) == "table" then
		for _, u in state.units do
			sides[u.id] = u.side
		end
	end
end

local function lookAt(events: any)
	if tutorial or typeof(events) ~= "table" then
		return
	end
	for _, e in events do
		if e.type == "combo" or e.type == "codex" then
			Tips.show("combo")
		elseif e.type == "ability" and sides[e.source] == "P" then
			Tips.show("abilities")
		end
	end
end

battleEvent.OnClientEvent:Connect(function(message: any)
	if typeof(message) ~= "table" then
		return
	end
	local kind = message.type
	if kind == "start" then
		sides = {}
		remember(message.state)
		tutorial = message.mode == "tutorial"
		-- Duo Tower and Echo Duels are shared with another player, so they never hold for a tip.
		Tips.inFight = not tutorial and message.mode ~= "duo" and message.mode ~= "echo"
		if not tutorial then
			Tips.show("turnOrder")
			Tips.show("rows")
		end
	elseif kind == "join" then
		remember(message.state)
	elseif kind == "turn" or kind == "action" then
		remember(message.state)
		lookAt(message.events)
	elseif kind == "await" then
		if not tutorial then
			Tips.show("abilities")
		end
	elseif kind == "end" then
		Tips.inFight = false
		if message.mode == "tutorial" then
			tutorial = false
			if message.result == "win" then
				Tips.markSeen(TipData.TAUGHT_BY_TUTORIAL)
			end
		elseif message.hitLimit then
			Tips.show("roundLimit")
		end
	end
end)

local function pageTip(id: string)
	if Tips.ready() and not Tips.seen(id) and HubPopups.take() then
		Tips.show(id)
	end
end

-- Hub screens
task.spawn(function()
	local riftGui = playerGui:WaitForChild("RiftfallGui")
	local function check()
		local panel = riftGui:GetAttribute("Panel")
		local id = if typeof(panel) == "string" then TipData.PANELS[panel] else nil
		if id then
			pageTip(id)
		end
	end
	riftGui:GetAttributeChangedSignal("Panel"):Connect(check)
	check()
end)

-- The Rewards page (AFK rewards, daily tasks, calendar)
task.spawn(function()
	local rewards = playerGui:WaitForChild("RewardsGui") :: ScreenGui
	local function check()
		if rewards.Enabled then
			pageTip("afk")
		end
	end
	rewards:GetPropertyChangedSignal("Enabled"):Connect(check)
	check()
end)
