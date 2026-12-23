--!strict
-- The welcome-back window (plan task afk-screen): once per visit, when a player joins with at least
-- WelcomeBack.MIN_MINUTES of offline rewards waiting, it shows how long their heroes kept fighting
-- and what they earned, with a Claim button. "Later" leaves the rewards on the Rewards button.
-- It waits for the loading screen, the guided first battle, any running battle and the Rewards
-- window (the daily calendar pops up first), so it never covers them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression")
local Rules = require(Progression:WaitForChild("Rules"))
local WelcomeBack = require(Progression:WaitForChild("WelcomeBack"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local HubPopups = require(script.Parent:WaitForChild("HubPopups"))
local COLORS = UIKit.COLORS
local make = UIKit.make

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local hubRequest = remotes:WaitForChild("HubRequest") :: RemoteFunction
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleGui = playerGui:WaitForChild("RiftfallGui")

local gui = make("ScreenGui", {
	Name = "WelcomeBackGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 14, -- with the Rewards page: above the hub and notices, under summons and dev tools
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
UIKit.dim(gui, COLORS.bg, 0.35)
local stage = UIKit.stage(gui)
stage.ZIndex = 2 -- above the dim, so taps on the window never reach it

local card = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UIKit.WINDOW_SMALL,
	BackgroundColor3 = COLORS.panel,
	ZIndex = 2,
}, { UIKit.corner(0.05) :: Instance, UIKit.outline(4), UIKit.shade(0.72) })
card.Parent = stage
UIKit.panel(card)

local function label(props: { [string]: any }): TextLabel
	props.ZIndex = props.ZIndex or 3
	return UIKit.label(props)
end

local title = label({ Position = UDim2.fromScale(0.05, 0.05), Size = UDim2.fromScale(0.9, 0.16), Text = "", TextColor3 = COLORS.active, MaxText = 34 })
title.Parent = card
local away = label({ Position = UDim2.fromScale(0.06, 0.24), Size = UDim2.fromScale(0.88, 0.12), Text = "", MaxText = 22, Outline = false })
away.Parent = card
local earned = label({ Position = UDim2.fromScale(0.06, 0.38), Size = UDim2.fromScale(0.88, 0.17), Text = "", TextColor3 = COLORS.ready, MaxText = 32 })
earned.Parent = card
local note = label({ Position = UDim2.fromScale(0.06, 0.56), Size = UDim2.fromScale(0.88, 0.1), Text = "", TextColor3 = COLORS.muted, MaxText = 18, Outline = false })
note.Parent = card
local claim = UIKit.button({ Name = "ClaimOffline", Position = UDim2.fromScale(0.08, 0.74), Size = UDim2.fromScale(0.5, 0.17), Text = "Claim", BackgroundColor3 = COLORS.green, MaxText = 26, ZIndex = 3 })
claim.Parent = card
local later = UIKit.button({ Name = "Later", Position = UDim2.fromScale(0.62, 0.74), Size = UDim2.fromScale(0.3, 0.17), Text = "Later", MaxText = 22, ZIndex = 3 })
later.Parent = card
gui.Parent = playerGui

local done = false -- shown (or skipped) once per visit
local enough = false -- the first look found enough waiting: show it at the next free return to the hub
local fighting = false
local busy = false
local claimed = false -- a second tap in the moment before the window closes would claim again

-- Screens that are only switched on while open.
local WHOLE = { "RewardsGui", "RiftfallResults", "SummonRewards", "RiftfallBattleLog" }
-- Screens that stay switched on and show or hide one window inside: ScreenGui name -> window name.
local INNER = { NewsGui = "News", CodexGui = "Codex" }

local function otherWindow(): boolean
	for _, name in WHOLE do
		local g = playerGui:FindFirstChild(name)
		if g and g:IsA("ScreenGui") and g.Enabled then
			return true
		end
	end
	for name, window in INNER do
		local g = playerGui:FindFirstChild(name)
		local w = g and g:IsA("ScreenGui") and g.Enabled and g:FindFirstChild(window, true)
		if w and w:IsA("GuiObject") and w.Visible then
			return true
		end
	end
	return false
end

-- Asks the hub to fetch fresh data so its gold and XP update after claiming.
local function refreshHub()
	local hub = playerGui:FindFirstChild("RiftfallHub")
	local control = hub and hub:FindFirstChild("DevControl")
	if control and control:IsA("BindableFunction") then
		pcall(function()
			control:Invoke("refresh")
		end)
	end
end

local function close()
	gui.Enabled = false
end

local function tryShow()
	if done or busy then
		return
	end
	local moment = {
		loading = player:GetAttribute("Loading") ~= nil, -- a step name like "home" while the loading screen shows
		tutorial = battleGui:GetAttribute("Tutorial") == true,
		fighting = fighting,
		otherWindow = otherWindow(),
	}
	if moment.loading or moment.tutorial or moment.fighting or moment.otherWindow then
		return -- not now; a later check tries again
	end
	if enough and not HubPopups.homeFree() then
		return -- another pop-up had this return to the hub
	end
	busy = true
	local ok, res = pcall(function()
		return hubRequest:InvokeServer("get")
	end)
	busy = false
	if not ok or typeof(res) ~= "table" or typeof(res.view) ~= "table" then
		return
	end
	local offline = res.view.offline
	if not WelcomeBack.shouldShow(offline, moment) then
		done = true -- one look per visit: rewards that pile up later stay on the Rewards button
		return
	end
	enough = true
	if not HubPopups.takeHome() then
		return
	end
	done = true
	local lines = WelcomeBack.lines(offline)
	title.Text = lines.title
	away.Text = lines.away
	earned.Text = lines.earned
	note.Text = lines.note
	claim.Text = "Claim"
	claim.Active = true
	claimed = false
	gui.Enabled = true
end

claim.Activated:Connect(function()
	if busy or claimed then
		return
	end
	busy = true
	claim.Text = "..."
	local ok, res = pcall(function()
		return hubRequest:InvokeServer("claimOffline")
	end)
	busy = false
	if ok and typeof(res) == "table" and res.ok and typeof(res.result) == "table" then
		-- The server's numbers include gold boosts, so show those.
		earned.Text = string.format("+%d gold and +%d XP", res.result.gold, res.result.xp)
		local joined = Rules.joinedText(res.result.joined)
		note.Text = if joined ~= "" then joined else "Collected!"
		claimed = true
		claim.Text = "Collected"
		refreshHub()
		task.delay(1.4, close)
	else
		note.Text = if ok and typeof(res) == "table" and res.message then tostring(res.message) else "Couldn't reach the server. Try the Rewards button."
		claim.Text = "Claim"
	end
end)
later.Activated:Connect(close) -- no X here (Gabr): Claim or Later, and the background never closes it

battleEvent.OnClientEvent:Connect(function(message: any)
	if typeof(message) ~= "table" then
		return
	end
	if message.type == "start" then
		fighting = true
	elseif message.type == "end" then
		fighting = false
		task.delay(4, tryShow) -- after the result has shown
	end
end)
battleGui:GetAttributeChangedSignal("Tutorial"):Connect(function()
	if battleGui:GetAttribute("Tutorial") ~= true then
		task.delay(2, tryShow)
	end
end)
task.spawn(function()
	while player:GetAttribute("Loading") do -- never over the loading screen
		player:GetAttributeChangedSignal("Loading"):Wait()
	end
	task.wait(3) -- let the daily calendar pop up first; this waits until it is closed
	local looks = 0
	-- Two minutes for the first look, then it is left to the Rewards button. Once there is something to show,
	-- it waits for its turn (HubPopups).
	while not done and (enough or looks < 40) do
		tryShow()
		looks += 1
		task.wait(3)
	end
end)
