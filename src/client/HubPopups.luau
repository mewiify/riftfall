--!strict
-- One pop-up each time the player is back in the hub (Earl, 2026-12-22, feedback board 8a). The daily calendar,
-- the welcome-back window, the page tips and the new-currency pop-ups share one turn per return, so they never
-- come one after another. The rest wait for the next return.
--   * A return starts when the hub's home page (Campaign) opens: after a fight, or back from another page.
--   * takeHome() is for pop-ups that open by themselves: only on the home page, with nothing else open.
--   * take() is for a tip about the page the player just opened.
-- Tips in or right after a fight (turns, rows, abilities, combos, round limit) don't use the turn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local battleGui = playerGui:WaitForChild("RiftfallGui")
local battleEvent = ReplicatedStorage:WaitForChild("RiftfallRemotes"):WaitForChild("BattleEvent") :: RemoteEvent

local HOME = "campaign"
local SETTLE = 1 -- seconds on the home page first: Retry and Next stage pass through it on the way to a fight

local HubPopups = {}

local free = true
local homeSince: number? = nil
local fighting = false
local fightCount = 0

-- Screens that are only on the screen, or only switched on, while they are open.
local EXISTS = { "RiftfallResults", "RiftfallBattleLog", "GuardTip", "SummonRewards", "StoryGui", "FallIn", "RiftfallTip", "BackstoryGui", "DuoRejoin" }
local ENABLED = { "RewardsGui", "WelcomeBackGui", "TutorialGui", "RiftfallSettings", "SocialGui", "EchoDuels" }

local function windowOpen(): boolean
	-- "Window": Shop, Codex, News or Rewards. "Summoning": a summon is waiting on the server.
	if battleGui:GetAttribute("Window") == true or battleGui:GetAttribute("Summoning") == true then
		return true
	end
	for _, name in EXISTS do
		if playerGui:FindFirstChild(name) then
			return true
		end
	end
	for _, name in ENABLED do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			return true
		end
	end
	return false
end

local function closeWindows()
	for _, name in { "RewardsGui", "SocialGui" } do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") then
			gui.Enabled = false
		end
	end
	for name, inside in { RiftfallShop = "ShopWindow", CodexGui = "Codex" } do -- News closes itself
		local gui = playerGui:FindFirstChild(name)
		local window = gui and gui:FindFirstChild(inside, true)
		if window and window:IsA("GuiObject") then
			window.Visible = false
		end
	end
end

-- True when a pop-up may open by itself now: this return's turn is free and only the home page shows.
function HubPopups.homeFree(): boolean
	return free
		and not fighting
		and homeSince ~= nil
		and os.clock() - homeSince >= SETTLE
		and not player:GetAttribute("Loading")
		and battleGui:GetAttribute("Tutorial") ~= true
		and not windowOpen()
end

-- Takes this return's turn for a pop-up that opens by itself. False: not now, ask again later.
function HubPopups.takeHome(): boolean
	if not HubPopups.homeFree() then
		return false
	end
	free = false
	return true
end

-- Takes this return's turn for a tip about a page the player opened. False: it is used up.
function HubPopups.take(): boolean
	local was = free
	free = false
	return was
end

local function look()
	if battleGui:GetAttribute("Panel") == HOME then
		if not homeSince then
			homeSince = os.clock()
			free = true
		end
	else
		homeSince = nil
	end
end
battleGui:GetAttributeChangedSignal("Panel"):Connect(look)
look()

battleEvent.OnClientEvent:Connect(function(message: any)
	if typeof(message) ~= "table" then
		return
	end
	if message.type == "start" then
		fightCount += 1
		fighting = true
		if message.mode == "duo" then
			-- The partner can start a Duo fight at any time: whatever is open must not cover it.
			closeWindows()
		end
	elseif message.type == "replayStopped" then
		fighting = false
	elseif message.type == "end" then
		if message.replay then
			-- Auto retry or Auto next starts another fight in a moment. If it never comes, let go.
			local count = fightCount
			task.delay(6, function()
				if fightCount == count then
					fighting = false
				end
			end)
		else
			fighting = false
		end
	end
end)

return HubPopups
