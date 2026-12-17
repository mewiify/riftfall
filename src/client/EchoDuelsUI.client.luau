--!strict
-- Echo Duels (live PvP, update 1): a small panel for finding a duel.
-- While the mode is off for players there is no button on the hub (a floating one covered the title
-- bar). Open it from the dev panel (Battle tab), which fires PlayerGui.OpenEchoDuels. It only opens
-- when the server says the mode is on (Studio while STUDIO_ENABLED). Before update 1 turns it on,
-- it needs a card on the hub's Modes page that fires the same event.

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
	DisplayOrder = 15, -- above the results screen (14), under Social (120) and the dev panel (150)
	Enabled = false,
})

local panel = UIKit.make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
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

local closeButton = UIKit.button({
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(0.97, 0.04),
	Size = UDim2.fromScale(0.12, 0.18),
	Text = "X",
	BackgroundColor3 = Color3.fromRGB(170, 70, 70),
})
closeButton.Parent = panel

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
local lastResult: string? = nil -- the last duel's result stays up until the player queues again

local function refresh(note: string?)
	gui.Enabled = on and not fighting and panel.Visible
	findButton.Text = if queued then "Cancel" else "Find a duel"
	findButton.BackgroundColor3 = if queued then UIKit.COLORS.red else UIKit.COLORS.yellow
	if note then
		info.Text = note
	elseif not queued then
		info.Text = lastResult or DEFAULT_INFO
	end
end

-- The dev panel (and later the hub's Modes page) opens the window with this event.
local openEvent = Instance.new("BindableEvent")
openEvent.Name = "OpenEchoDuels"
openEvent.Event:Connect(function()
	panel.Visible = true
	battleAction:FireServer("echoState")
	refresh()
end)

closeButton.Activated:Connect(function()
	lastResult = nil
	panel.Visible = false
	refresh()
end)

findButton.Activated:Connect(function()
	lastResult = nil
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
			lastResult = text
			panel.Visible = true -- show the result in the window
			refresh(text)
		else
			refresh()
		end
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
openEvent.Parent = gui.Parent
battleAction:FireServer("echoState")
