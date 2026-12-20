--!strict
-- A hero's three backstory entries, shown from the hero's page (Earl, 2026-12-17).
-- Entries open at 1, 3 and 5 stars. Locked ones say how many stars they need.
-- Text: shared/Codex/Backstories (generated from the approved Hero Bios).
--
-- Use: Backstory.open(heroId, stars) from the hero page's "Story" button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Backstories = require(Shared:WaitForChild("Codex"):WaitForChild("Backstories")) :: any
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData")) :: any

local COLORS = UIKit.COLORS
local make = UIKit.make

local Backstory = {}
Backstory.STARS = { 1, 3, 5 } -- stars needed for entries 1, 2 and 3

function Backstory.has(heroId: string): boolean
	return Backstories[heroId] ~= nil
end

-- How many entries are open at this many stars.
function Backstory.unlocked(stars: number): number
	local n = 0
	for _, need in Backstory.STARS do
		if stars >= need then
			n += 1
		end
	end
	return n
end

local openGui: ScreenGui? = nil

function Backstory.close()
	if openGui then
		openGui:Destroy()
		openGui = nil
	end
end

function Backstory.open(heroId: string, stars: number)
	Backstory.close()
	local bio = Backstories[heroId]
	if not bio then
		return
	end
	local def = HeroData[heroId]
	local gui = make("ScreenGui", {
		Name = "BackstoryGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 15,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	openGui = gui
	local shade = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
	})
	shade.Parent = gui
	shade.Activated:Connect(Backstory.close)
	local stage = UIKit.stage(gui)
	local panel = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.62, 0.84),
		BackgroundColor3 = COLORS.panel,
		Active = true,
		ZIndex = 2,
	}, { UIKit.corner(0.04), UIKit.outline(3) })
	panel.Parent = stage

	UIKit.label({
		Position = UDim2.fromScale(0.04, 0.025),
		Size = UDim2.fromScale(0.6, 0.08),
		Text = (if def then def.name else heroId) .. "'s story",
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxText = 30,
		ZIndex = 3,
	}).Parent = panel
	local closeButton = UIKit.button({
		Position = UDim2.fromScale(0.82, 0.025),
		Size = UDim2.fromScale(0.15, 0.08),
		Text = "Close",
		BackgroundColor3 = COLORS.red,
		ZIndex = 3,
	})
	closeButton.Parent = panel
	closeButton.Activated:Connect(Backstory.close)

	local list = make("ScrollingFrame", {
		Position = UDim2.fromScale(0.04, 0.13),
		Size = UDim2.fromScale(0.92, 0.84),
		BackgroundColor3 = COLORS.inset,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ZIndex = 3,
	}, {
		UIKit.corner(0.03),
		make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", {
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 18),
		}),
	})
	list.Parent = panel

	local order = 0
	local function text(s: string, size: number, color: Color3?, font: Enum.Font?)
		order += 1
		make("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = s,
			RichText = true,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextSize = UIKit.px(size),
			TextColor3 = color or COLORS.text,
			Font = font or Enum.Font.BuilderSans,
			LayoutOrder = order,
			ZIndex = 4,
		}).Parent = list
	end

	text("<i>\"" .. bio.card .. "\"</i>", 20, COLORS.active, Enum.Font.BuilderSansBold)
	local open = Backstory.unlocked(stars)
	for i, entry in bio.entries do
		text(string.format("%d. %s", i, entry.title), 21, COLORS.text, Enum.Font.BuilderSansExtraBold)
		if i <= open then
			text(entry.text, 17)
		else
			text(string.format("Opens at %d stars.", Backstory.STARS[i]), 17, COLORS.muted)
		end
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Backstory
