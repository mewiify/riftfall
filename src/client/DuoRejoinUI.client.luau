--!strict
-- "Your Duo fight is still going. Rejoin?" for a player who dropped out of a Duo fight (src/server/DuoReturn.luau).
-- A small window like Settings and Welcome back: title, question, two choices and the shared X (= No thanks).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local make, label, button, COLORS = UIKit.make, UIKit.label, UIKit.button, UIKit.COLORS

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent

local open: ScreenGui? = nil
local function close()
	if open then
		open:Destroy()
		open = nil
	end
end

local function ask()
	close()
	local gui = make("ScreenGui", {
		Name = "DuoRejoin",
		DisplayOrder = 31, -- just above the first-time tips
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.45 }).Parent = gui
	local panel = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UIKit.WINDOW_SMALL,
		BackgroundColor3 = COLORS.panel,
		ZIndex = 2,
	}, { UIKit.corner(0.05) :: Instance, UIKit.outline(4), UIKit.shade(0.72), make("UISizeConstraint", { MinSize = Vector2.new(300, 190) }) })
	UIKit.panel(panel)
	UIKit.heading(panel, "Modes", "Duo fight", 0.14)
	label({
		Position = UDim2.fromScale(0.08, 0.24),
		Size = UDim2.fromScale(0.84, 0.36),
		Text = "Your Duo fight is still going. Do you want to rejoin it?",
		TextWrapped = true,
		Outline = false,
		MaxText = 26,
		ZIndex = 3,
	}).Parent = panel
	UIKit.closeButton(panel, function()
		close()
		battleAction:FireServer("duoRejoin", false)
	end)
	for i, choice in { { text = "Rejoin", yes = true, color = COLORS.yellow }, { text = "No thanks", yes = false, color = COLORS.panelLight } } do
		local b = button({
			Name = choice.text,
			Text = choice.text,
			Position = UDim2.fromScale(if i == 1 then 0.08 else 0.53, 0.72),
			Size = UDim2.fromScale(0.39, 0.17),
			BackgroundColor3 = choice.color,
			MaxText = 24,
			ZIndex = 3,
		})
		b.Activated:Connect(function()
			close()
			battleAction:FireServer("duoRejoin", choice.yes)
		end)
		b.Parent = panel
	end
	panel.Parent = UIKit.stage(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	open = gui
end

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "duoRejoin" then
		ask()
	elseif message.type == "start" then
		close() -- another fight started first
	end
end)
