--!strict
-- The screen after a fight: the result, the rewards and what every hero on the team did.

local player = game:GetService("Players").LocalPlayer
local HeroData = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Combat.HeroData)
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local FightTally = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("FightTally"))
local BattleLog = require(script.Parent:WaitForChild("BattleLog"))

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
-- Set when a button other than Main menu was pressed, for the hub: { units = true, hero? } opens the party or a
-- hero card, { stage = n } fights campaign stage n (Retry and Next stage).
Results.jump = nil :: { units: boolean?, hero: string?, stage: number? }?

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

-- Guard's tip after three campaign losses in a row on the same stage. Counted for this visit only (not saved).
local lossStage: number? = nil
local lossCount = 0
local GUARD_LINE = "That stage has beaten us three times in a row. Let's get stronger before we try again: "
	.. "level up the party, star up or evolve a hero, or change who stands in the front row on the Units page."

local function guardTip(over: ScreenGui)
	local gui = make("ScreenGui", { Name = "GuardTip", DisplayOrder = over.DisplayOrder + 1, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	UIKit.dim(gui, COLORS.bg, 0.45)
	local panel = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UIKit.WINDOW_SMALL,
		BackgroundColor3 = COLORS.panel,
		ZIndex = 2,
	}, { UIKit.corner(0.05) :: Instance, UIKit.outline(4) :: Instance, UIKit.shade(0.72) :: Instance })
	UIKit.panel(panel)
	-- Guard's nameplate uses the Units icon, as the story cards do.
	local face = make("Frame", { Position = UDim2.fromScale(0.08, 0.06), Size = UDim2.fromScale(0.2, 0.26), BackgroundTransparency = 1, ZIndex = 3 }, { make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	face.Parent = panel
	UIKit.icon("Units", { Size = UDim2.fromScale(1, 1), ZIndex = 4 }).Parent = face
	label({ Position = UDim2.fromScale(0.3, 0.08), Size = UDim2.fromScale(0.55, 0.12), Text = "Guard", FontFace = UIKit.TITLE_FONT, TextColor3 = COLORS.active, TextXAlignment = LEFT, Outline = false, MaxText = 34, ZIndex = 3 }).Parent = panel
	label({ Position = UDim2.fromScale(0.08, 0.38), Size = UDim2.fromScale(0.84, 0.32), Text = GUARD_LINE, TextWrapped = true, TextXAlignment = LEFT, Outline = false, MaxText = 24, ZIndex = 3 }).Parent = panel
	local function close()
		gui:Destroy()
	end
	UIKit.closeButton(panel, close)
	local ok = button({ Name = "GotIt", Text = "Got it", Position = UDim2.fromScale(0.3, 0.76), Size = UDim2.fromScale(0.4, 0.16), BackgroundColor3 = COLORS.yellow, MaxText = 26, ZIndex = 3 })
	ok.Activated:Connect(close)
	ok.Parent = panel
	panel.Parent = UIKit.stage(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	over.Destroying:Connect(close) -- a new fight or Main menu takes both away
end

-- A new fight closes the screen of the last one.
function Results.close()
	if finish then
		finish:Fire(false)
	end
end

-- message is the server's "end" message, text the line with the rewards.
-- Waits for the player. Returns true for Main menu (and the other buttons) and false when a new fight took over.
function Results.show(message: { [string]: any }, text: string, delay: number, again: boolean?): boolean
	Results.close()
	Results.jump = nil
	local done = Instance.new("BindableEvent")
	finish = done
	local gui = make("ScreenGui", { Name = "RiftfallResults", DisplayOrder = 14, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	UIKit.dim(gui, COLORS.bg, 0.25)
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
	label({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, 0.12), FontFace = UIKit.TITLE_FONT, Outline = false, Text = if won then "Victory" else "Defeat", TextColor3 = if won then COLORS.active else Color3.fromHex("FF9993"), MaxText = 52 }).Parent = panel
	-- A defeat says what to do in plain words and shows team power against the stage.
	-- help comes from HubUI: { team, power, recommended?, weakest? }.
	local help = if not won and not again then message.help else nil
	local nav = if not again then message.nav else nil -- campaign: { retry, next? } (HubUI)
	-- Three campaign losses in a row on one stage: Guard steps in with a tip (shown once the screen is up).
	local tip = false
	if not again then
		if won then
			lossStage, lossCount = nil, 0
		elseif nav and nav.retry then
			lossCount = if lossStage == nav.retry then lossCount + 1 else 1
			lossStage = nav.retry
			if lossCount >= 3 then
				tip = true
				lossCount = 0 -- three more in a row bring it back
			end
		end
	end
	-- The Codex combos the team landed, kept on the message so Last battle shows them again.
	if message.combos == nil and not again then
		message.combos = FightTally.comboText(FightTally.get().combos) or false
	end
	local combos = if type(message.combos) == "string" then "Combos: " .. message.combos else nil
	-- The bottom row, left to right: Battle info, Retry, Next stage, Main menu (Gabr). An upright phone gets the
	-- campaign buttons two by two instead of four across.
	local view = workspace.CurrentCamera.ViewportSize
	local tall = nav ~= nil and view.Y > view.X
	local function slot(i: number): (UDim2, UDim2) -- 1 Battle info, 2 Retry, 3 Next stage, 4 Main menu
		if tall then
			return UDim2.fromScale(if i % 2 == 1 then 0.06 else 0.52, if i <= 2 then 0.79 else 0.895), UDim2.fromScale(0.42, 0.085)
		end
		return UDim2.fromScale(0.03 + (i - 1) * 0.245, 0.87), UDim2.fromScale(0.205, 0.1)
	end
	local top = 0.225 -- where the stats table starts
	if help then
		-- The main reason for the loss (LossReason.luau), or the general hint.
		label({ Name = "Hint", Position = UDim2.fromScale(0.05, 0.13), Size = UDim2.fromScale(0.9, 0.11), Text = help.reason or (string.gsub(text, "^Defeat%. ", "")), TextWrapped = true, MaxText = 22 }).Parent = panel
		-- Red when short of recommended. Never green: this is a defeat, so "enough" would not be true (feedback board).
		local short = help.recommended and help.power < help.recommended
		local line = "Your power " .. num(help.power) .. (if help.recommended then "  /  Recommended " .. num(help.recommended) else "")
		local power = label({ Name = "Power", Position = UDim2.fromScale(0.1, 0.245), Size = UDim2.fromScale(0.8, 0.065), Text = line, TextColor3 = if short then Color3.fromHex("FF8A80") else COLORS.text, MaxText = 24 })
		power.Parent = panel
		top = 0.33
	else
		label({ Position = UDim2.fromScale(0.05, 0.14), Size = UDim2.fromScale(0.9, 0.07), Text = (string.gsub(text, "^Defeat%. ", "")), MaxText = 22 }).Parent = panel
	end
	if combos then
		label({ Name = "Combos", Position = UDim2.fromScale(0.1, top - 0.01), Size = UDim2.fromScale(0.8, 0.05), Text = combos, TextColor3 = COLORS.active, MaxText = 20 }).Parent = panel
		top += 0.05
	end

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
		label({ Position = UDim2.fromScale(0.37 + (i - 1) * 0.152, top), Size = UDim2.fromScale(0.147, 0.06), Text = column.name, TextColor3 = COLORS.muted, MaxText = 18 }).Parent = panel
	end
	local bottom = if tall then 0.77 else 0.85
	local height = math.min(0.108, (bottom - top - 0.065) / math.max(1, #rows))
	for n, row in rows do
		local line = make("Frame", { Name = "Row" .. n, Position = UDim2.fromScale(0.03, top + 0.065 + (n - 1) * height), Size = UDim2.fromScale(0.94, height * 0.9), BackgroundColor3 = COLORS.inset }, { UIKit.corner(0.2) })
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

	-- Main menu (the old Continue) goes back to the hub. Last battle (again) shows the same screen with Close.
	local continue = button({ Name = "Continue", Text = if again then "Close" else "Main menu", Position = UDim2.fromScale(0.36, 0.87), Size = UDim2.fromScale(0.28, 0.1), BackgroundColor3 = COLORS.green, MaxText = 28 })
	if nav then
		continue.Position, continue.Size = slot(4)
	end
	continue.Activated:Connect(function()
		done:Fire(true)
	end)
	continue.Parent = panel
	local function icon(key: string): string?
		return if UIKit.hasIcon(key) then key else nil
	end
	-- Battle info (bottom left) opens the battle log: damage split, effects, Shields, defeats, and the enemies too.
	if type(message.stats) == "table" and #message.stats > 0 then
		local at, size = slot(1)
		local info = button({ Name = "Details", Text = "Battle info", Icon = icon("Info"), IconSide = "Left", Position = at, Size = size, MaxText = 26, ZIndex = 3 })
		info.Activated:Connect(function()
			BattleLog.show(message)
		end)
		info.Parent = panel
	end
	if nav then
		-- Campaign: Retry the stage and go on to the Next stage. Auto retry and Auto next live in Settings.
		local function stageButton(name: string, caption: string, key: string, i: number, stage: number?)
			local at, size = slot(i)
			local b = button({ Name = name, Text = caption, Icon = icon(key), IconSide = "Left", Position = at, Size = size, BackgroundColor3 = if stage then COLORS.yellow else COLORS.panelLight, MaxText = 26 })
			if stage then
				b.Activated:Connect(function()
					Results.jump = { stage = stage }
					done:Fire(true)
				end)
			else
				b.AutoButtonColor = false
				b.BackgroundTransparency = 0.45
				b.TextColor3 = COLORS.muted
			end
			b.Parent = panel
		end
		stageButton("Retry", "Retry", "Reset", 2, nav.retry)
		if not nav.next and help then
			-- A defeat on the newest stage: a dead "Next stage" button looked broken (feedback board, 2026-12-21),
			-- so that spot opens Units on this team instead (HubUI reads jump.units).
			local at, size = slot(3)
			local units = button({ Name = "Units", Text = "Upgrade team", Icon = icon("Units"), IconSide = "Left", Position = at, Size = size, BackgroundColor3 = COLORS.yellow, MaxText = 26 })
			units.Activated:Connect(function()
				Results.jump = { units = true }
				done:Fire(true)
			end)
			units.Parent = panel
		else
			stageButton("Next", "Next stage", "AutoNext", 3, nav.next)
		end
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	task.delay(delay, function() -- lets the last hit play out first
		gui.Enabled = true
		if tip and gui.Parent then
			guardTip(gui)
		end
	end)

	local pressed = done.Event:Wait()
	BattleLog.close()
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
