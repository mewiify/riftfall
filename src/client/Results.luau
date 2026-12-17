--!strict
-- The screen after a fight: the result, the rewards and what every hero on the team did.

local player = game:GetService("Players").LocalPlayer
local HeroData = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Combat.HeroData)
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local make, label, button, COLORS = UIKit.make, UIKit.label, UIKit.button, UIKit.COLORS
local LEFT = Enum.TextXAlignment.Left

local COLUMNS: { { name: string, value: (any) -> number } } = {
	{ name = "Damage", value = function(row) return row.damage end },
	{ name = "Healed others", value = function(row) return row.healing - row.healedSelf end },
	{ name = "Healed self", value = function(row) return row.healedSelf end },
	{ name = "Damage blocked", value = function(row) return row.blocked end },
}

local Results = {}
local finish: BindableEvent? = nil
Results.last = nil :: { message: { [string]: any }, text: string }? -- the newest fight, for the Last battle button

-- A new fight closes the screen of the last one.
function Results.close()
	if finish then
		finish:Fire(false)
	end
end

-- message is the server's "end" message, text the line with the rewards.
-- Waits for the player. Returns true for Continue and false when a new fight took over.
function Results.show(message: { [string]: any }, text: string, delay: number, again: boolean?): boolean
	Results.close()
	local done = Instance.new("BindableEvent")
	finish = done
	local gui = make("ScreenGui", { Name = "RiftfallResults", DisplayOrder = 14, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.25 }).Parent = gui
	local panel = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.78, 0.86),
		BackgroundColor3 = COLORS.panel,
		ZIndex = 2,
	}, { UIKit.corner(0.04), UIKit.outline(4), UIKit.shade(0.75) })
	UIKit.panel(panel)
	panel.Parent = UIKit.stage(gui)

	local won = message.result == "win"
	label({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, 0.12), Font = Enum.Font.Merriweather, Outline = false, Text = if won then "Victory" else "Defeat", TextColor3 = if won then COLORS.active else Color3.fromHex("FF9993"), MaxText = 52 }).Parent = panel
	label({ Position = UDim2.fromScale(0.05, 0.14), Size = UDim2.fromScale(0.9, 0.07), Text = (string.gsub(text, "^Defeat%. ", "")), MaxText = 22 }).Parent = panel

	local rows = {}
	for _, row in message.stats or {} do
		if row.side == "P" then
			table.insert(rows, row)
		end
	end
	local you = message.you -- Duo Tower only: own heroes first
	table.sort(rows, function(a, b)
		if a.owner ~= b.owner then
			return a.owner == (you or 1)
		end
		return a.damage > b.damage
	end)
	local best = {}
	for i, column in COLUMNS do
		best[i] = 1 -- so nobody wins a column of zeroes
		for _, row in rows do
			best[i] = math.max(best[i], column.value(row))
		end
		label({ Position = UDim2.fromScale(0.37 + (i - 1) * 0.152, 0.225), Size = UDim2.fromScale(0.147, 0.06), Text = column.name, TextColor3 = COLORS.muted, MaxText = 18 }).Parent = panel
	end
	local height = math.min(0.108, 0.56 / math.max(1, #rows))
	for n, row in rows do
		local line = make("Frame", { Name = "Row" .. n, Position = UDim2.fromScale(0.03, 0.29 + (n - 1) * height), Size = UDim2.fromScale(0.94, height * 0.9), BackgroundColor3 = COLORS.inset }, { UIKit.corner(0.2) })
		local def = HeroData[row.defId]
		if def then
			UIKit.classTag(def.class, { Position = UDim2.fromScale(0.01, 0.17), Size = UDim2.fromScale(0.09, 0.66) }).Parent = line
		end
		local name = if you and row.owner ~= you then row.name .. " (partner)" else row.name
		label({ Position = UDim2.fromScale(0.115, 0.12), Size = UDim2.fromScale(0.245, 0.76), Text = name, TextColor3 = if row.alive then COLORS.text else COLORS.muted, TextXAlignment = LEFT, MaxText = 24 }).Parent = line
		for i, column in COLUMNS do
			local value = column.value(row)
			label({ Name = column.name, Position = UDim2.fromScale(0.362 + (i - 1) * 0.1617, 0.12), Size = UDim2.fromScale(0.156, 0.76), Text = tostring(math.floor(value)), TextColor3 = if value == best[i] then COLORS.active else COLORS.text, MaxText = 24 }).Parent = line
		end
		line.Parent = panel
	end

	local continue = button({ Name = "Continue", Text = if again then "Close" else "Continue", Position = UDim2.fromScale(0.36, 0.87), Size = UDim2.fromScale(0.28, 0.1), BackgroundColor3 = COLORS.green, MaxText = 28 })
	continue.Activated:Connect(function()
		done:Fire(true)
	end)
	continue.Parent = panel
	gui.Parent = player:WaitForChild("PlayerGui")
	task.delay(delay, function() -- lets the last hit play out first
		gui.Enabled = true
	end)

	local pressed = done.Event:Wait()
	gui:Destroy()
	if finish == done then
		finish = nil
	end
	return pressed
end

-- Opens the stats of the newest fight again.
function Results.reopen()
	if Results.last then
		Results.show(Results.last.message, Results.last.text, 0, true)
	end
end

return Results
