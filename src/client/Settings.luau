--!strict
-- The settings window, opened by the gear button in the hub and in battles.

local player = game:GetService("Players").LocalPlayer
local Audio = require(script.Parent:WaitForChild("Audio"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local make, label, button, COLORS = UIKit.make, UIKit.label, UIKit.button, UIKit.COLORS
local STEP = 0.1

local Settings = {}
local open: ScreenGui? = nil

function Settings.open()
	if open then
		return
	end
	local gui = make("ScreenGui", { Name = "RiftfallSettings", DisplayOrder = 60, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	open = gui
	local function close()
		gui:Destroy()
		open = nil
	end
	local dim = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.3 })
	dim.Activated:Connect(close)
	dim.Parent = gui
	local panel = make("TextButton", { -- a button, so clicks on it do not reach the one behind and close it
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.46, 0.56),
		BackgroundColor3 = COLORS.panel,
		ZIndex = 2,
	}, { UIKit.corner(0.06), UIKit.outline(4), UIKit.shade(0.75) })
	panel.Parent = UIKit.stage(gui)
	label({ Position = UDim2.fromScale(0.1, 0.06), Size = UDim2.fromScale(0.8, 0.15), Text = "Settings", TextColor3 = COLORS.active, MaxText = 36 }).Parent = panel

	for i, kind in { "Sound", "Music" } do
		local y = 0.27 + (i - 1) * 0.24
		label({ Position = UDim2.fromScale(0.07, y), Size = UDim2.fromScale(0.22, 0.15), Text = kind, MaxText = 26, TextXAlignment = Enum.TextXAlignment.Left }).Parent = panel
		local bar = make("TextButton", { Name = kind .. "Bar", Text = "", AutoButtonColor = false, Position = UDim2.fromScale(0.41, y + 0.02), Size = UDim2.fromScale(0.4, 0.11), BackgroundColor3 = COLORS.inset }, { UIKit.corner(0.4), UIKit.outline(2) })
		local fill = make("Frame", { BackgroundColor3 = COLORS.green }, { UIKit.corner(0.4), UIKit.shade(0.7) })
		fill.Parent = bar
		local amount = label({ Size = UDim2.fromScale(1, 1), Text = "", MaxText = 22, ZIndex = 2 })
		amount.Parent = bar
		local function draw()
			local value = Audio.volume(kind)
			fill.Size = UDim2.fromScale(value, 1)
			amount.Text = string.format("%.0f%%", value * 100)
		end
		local function set(value: number)
			Audio.setVolume(kind, math.round(value / STEP) * STEP)
			draw()
		end
		-- Click or tap anywhere on the bar, or step with the buttons (these also work on a gamepad).
		bar.Activated:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.Gamepad1 then
				set((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X)
			end
		end)
		for _, side in { { "Less", "-", 0.3, -STEP }, { "More", "+", 0.83, STEP } } :: { { any } } do
			local b = button({ Name = kind .. side[1], Text = side[2], Position = UDim2.fromScale(side[3], y), Size = UDim2.fromScale(0.09, 0.15), BackgroundColor3 = COLORS.blue, MaxText = 32 })
			b.Activated:Connect(function()
				set(Audio.volume(kind) + side[4])
			end)
			b.Parent = panel
		end
		bar.Parent = panel
		draw()
	end

	local done = button({ Name = "Close", Text = "Close", Icon = "Close", IconSide = "Left", Position = UDim2.fromScale(0.33, 0.79), Size = UDim2.fromScale(0.34, 0.15), BackgroundColor3 = COLORS.blue })
	done.Activated:Connect(close)
	done.Parent = panel
	gui.Parent = player:WaitForChild("PlayerGui")
end

return Settings
