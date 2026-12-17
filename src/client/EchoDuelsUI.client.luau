--!strict
-- Echo Duels (live PvP, update 1): a small button and panel for finding a duel.
-- Shown only when the server says the mode is on (off by default; on in Studio for testing).
-- Kept out of HubUI on purpose, so it can move into the styled hub once the design is approved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent

local gui = UIKit.make("ScreenGui", {
	Name = "EchoDuels",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 5,
	Enabled = false,
})

local openButton = UIKit.button({
	Name = "Open",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.012),
	Size = UDim2.fromScale(0.13, 0.06),
	Text = "Echo Duels",
	BackgroundColor3 = UIKit.COLORS.panel,
})
openButton.Parent = gui

local panel = UIKit.make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.085),
	Size = UDim2.fromScale(0.39, 0.37),
	BackgroundColor3 = UIKit.COLORS.panel,
	BorderSizePixel = 0,
	Visible = false,
}, { UIKit.corner(0.06), UIKit.outline(3) })
UIKit.panel(panel)
panel.Parent = gui

UIKit.label({
	Name = "Title", Font = Enum.Font.Merriweather, TextColor3=UIKit.COLORS.active, Outline=false,
	Position = UDim2.fromScale(0.05, 0.04),
	Size = UDim2.fromScale(0.9, 0.18),
	Text = "Echo Duels",
	MaxText = 30,
}).Parent = panel

local info = UIKit.label({
	Name = "Info",
	Position = UDim2.fromScale(0.06, 0.24),
	Size = UDim2.fromScale(0.88, 0.36),
	Text = "Fight another player live. Equal stats, your campaign team, 10 seconds per move.",
	TextWrapped = true,
	MaxText = 18,
})
info.Parent = panel

local findButton = UIKit.button({
	Name = "Find",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.66),
	Size = UDim2.fromScale(0.6, 0.26),
	Text = "Find a duel",
	BackgroundColor3 = UIKit.COLORS.yellow,
})
findButton.Parent = panel

local on, queued, fighting = false, false, false
local DEFAULT_INFO = info.Text

local function refresh(note: string?)
	gui.Enabled = on and not fighting
	findButton.Text = if queued then "Cancel" else "Find a duel"
	findButton.BackgroundColor3 = if queued then UIKit.COLORS.red else UIKit.COLORS.yellow
	if note then
		info.Text = note
	elseif not queued then
		info.Text = DEFAULT_INFO
	end
end

openButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)

findButton.Activated:Connect(function()
	battleAction:FireServer(if queued then "echoLeave" else "echoJoin")
end)

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "echoState" then
		on = message.on == true
		if message.queued ~= nil then
			queued = message.queued == true
		end
		refresh(message.note)
	elseif message.type == "start" then
		fighting = true
		queued = false
		refresh()
	elseif message.type == "end" then
		fighting = false
		if message.mode == "echo" then
			local text = if message.result == "win" then "You won the duel!"
				elseif message.result == "draw" then "The duel was a draw."
				else "You lost the duel."
			if message.forfeit then
				text ..= if message.result == "win" then " Your opponent gave up." else " You gave up."
			end
			panel.Visible = true
			refresh(text)
		else
			refresh()
		end
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
battleAction:FireServer("echoState")
