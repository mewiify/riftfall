--!strict
-- The battle log window (plan task battle-log): every hero's damage (split by attacks, abilities,
-- Burn, Poison and Thorns), healing, Shields, effects given, damage taken and blocked, combos,
-- defeats and saves from the fight that just ended. Tabs switch between your team and the enemies.
-- It opens from the Details button on the results screen and reads the server's end message
-- (message.stats, from BattleStats), so it works the same for every mode.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local StatLines = require(Combat:WaitForChild("StatLines"))
local HeroData = require(Combat:WaitForChild("HeroData")) :: { [string]: any }
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local make, label, button, COLORS = UIKit.make, UIKit.label, UIKit.button, UIKit.COLORS
local LEFT = Enum.TextXAlignment.Left

local BattleLog = {}

local open: ScreenGui? = nil

-- 4200 -> "4,200"
local function num(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			return s
		end
	end
end

function BattleLog.close()
	if open then
		open:Destroy()
		open = nil
	end
end

-- message: the server's "end" message. Does nothing if it has no stats.
function BattleLog.show(message: { [string]: any })
	BattleLog.close()
	local rows = message.stats
	if type(rows) ~= "table" or #rows == 0 then
		return
	end
	local gui = make("ScreenGui", { Name = "RiftfallBattleLog", DisplayOrder = 16, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local dim = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.3 })
	dim.Parent = gui
	local panel = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.82, 0.88),
		BackgroundColor3 = COLORS.panel,
		ZIndex = 2,
	}, { UIKit.corner(0.04) :: Instance, UIKit.outline(4), UIKit.shade(0.75) })
	UIKit.panel(panel)
	local stage = UIKit.stage(gui)
	stage.ZIndex = 2 -- above the dim, so taps on the window never reach it and close it
	panel.Parent = stage

	label({ Position = UDim2.fromScale(0.04, 0.02), Size = UDim2.fromScale(0.5, 0.1), Text = "Battle log", Font = Enum.Font.Merriweather, Outline = false, TextColor3 = COLORS.active, TextXAlignment = LEFT, MaxText = 40, ZIndex = 3 }).Parent = panel
	local closeButton = button({ Name = "Close", Text = "Close", Position = UDim2.fromScale(0.83, 0.025), Size = UDim2.fromScale(0.14, 0.085), MaxText = 22, ZIndex = 3 })
	closeButton.Parent = panel
	local mineTab = button({ Name = "YourTeam", Text = "Your team", Position = UDim2.fromScale(0.04, 0.13), Size = UDim2.fromScale(0.2, 0.075), MaxText = 20, ZIndex = 3 })
	mineTab.Parent = panel
	local enemyTab = button({ Name = "Enemies", Text = "Enemies", Position = UDim2.fromScale(0.26, 0.13), Size = UDim2.fromScale(0.2, 0.075), MaxText = 20, ZIndex = 3 })
	enemyTab.Parent = panel
	local totals = label({ Name = "Totals", Position = UDim2.fromScale(0.48, 0.13), Size = UDim2.fromScale(0.49, 0.075), Text = "", TextColor3 = COLORS.muted, TextXAlignment = Enum.TextXAlignment.Right, Outline = false, MaxText = 17, ZIndex = 3 })
	totals.Parent = panel

	local list = make("ScrollingFrame", {
		Name = "Units",
		Position = UDim2.fromScale(0.03, 0.23),
		Size = UDim2.fromScale(0.94, 0.74),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = COLORS.active,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 3,
	}, {
		make("UIGridLayout", {
			CellSize = UDim2.new(0.495, -4, 0, 10), -- height set per draw
			CellPadding = UDim2.fromOffset(8, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	list.Parent = panel
	local grid = list:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout

	local function draw(side: string)
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		UIKit.tab(mineTab, side == "P")
		UIKit.tab(enemyTab, side == "E")
		local t = StatLines.side(rows, side)
		totals.Text = string.format("%s damage  ·  %s healed  ·  %d of %d standing", num(t.damage), num(t.healing), t.standing, t.count)
		local units = StatLines.order(rows, side, if side == "P" then message.you else nil)
		-- Every card is as tall as the longest one, so the grid lines up.
		-- Each card's rows: a stat per row, and the damage split on its own row under Damage dealt.
		local longest = 1
		local cards = {}
		for i, row in units do
			local out: { { label: string?, value: string?, split: string? } } = {}
			for _, line in StatLines.unit(row) do
				table.insert(out, { label = line.label, value = num(line.value) })
				if line.note and line.label == "Damage dealt" then
					table.insert(out, { split = line.note })
				end
			end
			cards[i] = out
			longest = math.max(longest, #out)
		end
		local lineHeight = math.max(22, math.floor(list.AbsoluteSize.Y * 0.075))
		grid.CellSize = UDim2.new(0.5, -4, 0, lineHeight * (longest + 1.4))
		for i, row in units do
			local card = make("Frame", { Name = "Unit" .. i, LayoutOrder = i, BackgroundColor3 = COLORS.inset, ZIndex = 4 }, { UIKit.corner(0.06) :: Instance })
			local def = HeroData[row.defId]
			local x = 0.03
			if def and def.class then
				UIKit.classTag(def.class, { Position = UDim2.new(0.03, 0, 0, lineHeight * 0.2), Size = UDim2.new(0.16, 0, 0, lineHeight * 0.8), ZIndex = 5 }).Parent = card
				x = 0.21
			end
			local name = if message.you and row.side == "P" and row.owner ~= message.you then row.name .. " (partner)" else row.name
			local state = if row.alive then "" else "  (fell)"
			label({ Position = UDim2.new(x, 0, 0, lineHeight * 0.1), Size = UDim2.new(0.95 - x, 0, 0, lineHeight), Text = name .. state, TextColor3 = if row.alive then COLORS.active else COLORS.muted, TextXAlignment = LEFT, MaxText = 22, ZIndex = 5 }).Parent = card
			if #cards[i] == 0 then
				label({ Position = UDim2.new(0.05, 0, 0, lineHeight * 1.2), Size = UDim2.new(0.9, 0, 0, lineHeight), Text = "Didn't get a turn", TextColor3 = COLORS.muted, TextXAlignment = LEFT, Outline = false, MaxText = 18, ZIndex = 5 }).Parent = card
			end
			for k, line in cards[i] do
				local y = lineHeight * (0.2 + k)
				if line.split then
					-- "Attacks 690, Burn 443" under the damage number, as large as the other rows.
					label({ Position = UDim2.new(0.08, 0, 0, y), Size = UDim2.new(0.88, 0, 0, lineHeight), Text = line.split, TextColor3 = COLORS.muted, TextXAlignment = LEFT, Outline = false, MaxText = 18, ZIndex = 5 }).Parent = card
				else
					label({ Position = UDim2.new(0.05, 0, 0, y), Size = UDim2.new(0.45, 0, 0, lineHeight), Text = line.label or "", TextColor3 = COLORS.muted, TextXAlignment = LEFT, Outline = false, MaxText = 18, ZIndex = 5 }).Parent = card
					label({ Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.new(0.46, 0, 0, lineHeight), Text = line.value or "", TextXAlignment = LEFT, MaxText = 18, ZIndex = 5 }).Parent = card
				end
			end
			card.Parent = list
		end
	end

	closeButton.Activated:Connect(BattleLog.close)
	dim.Activated:Connect(BattleLog.close)
	mineTab.Activated:Connect(function()
		draw("P")
	end)
	enemyTab.Activated:Connect(function()
		draw("E")
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	open = gui
	task.defer(draw, "P") -- after layout, so line heights come from the real list size
end

return BattleLog
