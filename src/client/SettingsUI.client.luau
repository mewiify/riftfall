--!strict
-- The Settings window, opened by the gear button at the top left of the battle screen.
-- First version: music volume, sound effects volume, and mute.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Sound = require(script.Parent:WaitForChild("Sound"))

local make = UIKit.make
local COLORS = UIKit.COLORS
local player = Players.LocalPlayer

-- Other scripts open the window by firing this.
local openEvent = Instance.new("BindableEvent")
openEvent.Name = "OpenSettings"
openEvent.Parent = script.Parent

local gui = make("ScreenGui", {
	Name = "RiftfallSettings",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 40,
	Enabled = false,
})

-- Dark cover behind the window; tapping it closes the window.
local cover = make("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.45,
	Text = "",
	AutoButtonColor = false,
})
cover.Parent = gui

local stage = UIKit.stage(gui)
local window = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.42, 0.56),
	BackgroundColor3 = COLORS.panel,
	Active = true, -- taps inside the window don't reach the cover
}, { UIKit.corner(0.06), UIKit.outline(3) })
make("UISizeConstraint", { MinSize = Vector2.new(300, 240) }).Parent = window
window.Parent = stage

UIKit.label({
	Text = "Settings",
	Position = UDim2.fromScale(0.05, 0.03),
	Size = UDim2.fromScale(0.9, 0.13),
	MaxText = 34,
}).Parent = window

local closeButton = UIKit.button({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(0.97, 0.03),
	Size = UDim2.fromScale(0.12, 0.12),
	Text = "X",
	BackgroundColor3 = COLORS.red,
	MaxText = 26,
})
closeButton.Parent = window

local function close()
	gui.Enabled = false
end
closeButton.Activated:Connect(close)
cover.Activated:Connect(close)
openEvent.Event:Connect(function()
	gui.Enabled = true
end)
-- Esc opens Roblox's own menu, so close the window when that menu opens.
GuiService.MenuOpened:Connect(close)

-- One row: a name on the left, a control on the right.
local function row(index: number, name: string): Frame
	local r = make("Frame", {
		Position = UDim2.fromScale(0.06, 0.2 + (index - 1) * 0.2),
		Size = UDim2.fromScale(0.88, 0.16),
		BackgroundColor3 = COLORS.inset,
	}, { UIKit.corner(0.25) })
	UIKit.label({
		Text = name,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromScale(0.05, 0.15),
		Size = UDim2.fromScale(0.36, 0.7),
		MaxText = 24,
	}).Parent = r
	r.Parent = window
	return r
end

-- A slider from 0 to 100 for one setting. Drag or tap anywhere on the bar.
local function slider(index: number, name: string, key: string, preview: string)
	local r = row(index, name)
	local bar = make("Frame", {
		Position = UDim2.fromScale(0.42, 0.38),
		Size = UDim2.fromScale(0.42, 0.24),
		BackgroundColor3 = COLORS.outline,
	}, { UIKit.corner(1) })
	bar.Parent = r
	-- The bar is thin, so the area that takes a press is the full height of the row.
	local grab = make("TextButton", {
		Position = UDim2.fromScale(0.4, 0),
		Size = UDim2.fromScale(0.46, 1),
		BackgroundTransparency = 1,
		Text = "",
		Selectable = false, -- no button click: the slider plays its own preview
		ZIndex = 3,
	})
	grab.Parent = r
	local fill = make("Frame", {
		Size = UDim2.fromScale(Settings.get(key), 1),
		BackgroundColor3 = COLORS.yellow,
	}, { UIKit.corner(1) })
	fill.Parent = bar
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(Settings.get(key), 0.5),
		Size = UDim2.fromScale(1.9, 1.9),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = COLORS.text,
		ZIndex = 2,
	}, { UIKit.corner(1), UIKit.outline(2) })
	knob.Parent = bar
	local number = UIKit.label({
		Position = UDim2.fromScale(0.87, 0.2),
		Size = UDim2.fromScale(0.12, 0.6),
		MaxText = 22,
	})
	number.Parent = r

	local function show(value: number)
		fill.Size = UDim2.fromScale(value, 1)
		knob.Position = UDim2.fromScale(value, 0.5)
		number.Text = tostring(math.round(value * 100))
	end
	show(Settings.get(key))
	Settings.changed:Connect(function(k, value)
		if k == key then
			show(value)
		end
	end)

	local dragging: InputObject? = nil
	local function setFrom(x: number)
		local value = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		Settings.set(key, math.round(value * 20) / 20) -- steps of 5
	end
	grab.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging) then
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			Sound.play(preview) -- let the player hear the new level
		end
	end)
end

slider(1, "Music", "music", "click")
slider(2, "Sound effects", "effects", "hit")

-- Mute: one switch for everything.
do
	local r = row(3, "Mute all")
	local toggle = UIKit.button({
		Position = UDim2.fromScale(0.62, 0.12),
		Size = UDim2.fromScale(0.34, 0.76),
		Text = "",
		MaxText = 22,
	})
	toggle.Parent = r
	local function show()
		local muted = Settings.get("muted")
		toggle.Text = if muted then "Muted" else "Sound on"
		toggle.BackgroundColor3 = if muted then COLORS.red else COLORS.green
	end
	show()
	toggle.Activated:Connect(function()
		Settings.set("muted", not Settings.get("muted"))
	end)
	Settings.changed:Connect(function(k)
		if k == "muted" then
			show()
		end
	end)
end

-- Back to the starting values.
local resetButton = UIKit.button({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.82),
	Size = UDim2.fromScale(0.4, 0.12),
	Text = "Reset",
	BackgroundColor3 = COLORS.panelLight,
	MaxText = 22,
})
resetButton.Parent = window
resetButton.Activated:Connect(Settings.reset)

gui.Parent = player:WaitForChild("PlayerGui")
