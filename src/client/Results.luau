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
-- Set when a button other than Continue was pressed, for the hub: { units = true, hero? } opens the party or a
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
	Results.jump = nil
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
	-- Details opens the battle log: damage split, effects, Shields, defeats, and the enemies too.
	if type(message.stats) == "table" and #message.stats > 0 then
		local details = button({ Name = "Details", Text = "Details", Position = UDim2.fromScale(0.8, 0.03), Size = UDim2.fromScale(0.17, 0.08), MaxText = 22, ZIndex = 3 })
		details.Activated:Connect(function()
			BattleLog.show(message)
		end)
		details.Parent = panel
	end
	label({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, 0.12), Font = Enum.Font.Merriweather, Outline = false, Text = if won then "Victory" else "Defeat", TextColor3 = if won then COLORS.active else Color3.fromHex("FF9993"), MaxText = 52 }).Parent = panel
	-- A defeat says what to do in plain words, shows team power against the stage, and has big buttons to
	-- the weakest hero (Level up) and the party (Units). help comes from HubUI: { team, power, recommended?, weakest? }.
	local help = if not won and not again then message.help else nil
	local nav = if not again then message.nav else nil -- campaign: { retry, next? } (HubUI)
	-- The Codex combos the team landed, kept on the message so Last battle shows them again.
	if message.combos == nil and not again then
		message.combos = FightTally.comboText(FightTally.get().combos) or false
	end
	local combos = if type(message.combos) == "string" then "Combos: " .. message.combos else nil
	-- With the campaign buttons, an upright phone gets them two by two instead of four across.
	local view = workspace.CurrentCamera.ViewportSize
	local tall = nav ~= nil and view.Y > view.X
	local function slot(i: number): (UDim2, UDim2) -- 1 Retry, 2 Next stage, 3 Repeat, 4 Continue
		if tall then
			return UDim2.fromScale(if i % 2 == 1 then 0.06 else 0.52, if i <= 2 then 0.79 else 0.895), UDim2.fromScale(0.42, 0.085)
		end
		return UDim2.fromScale(0.03 + (i - 1) * 0.245, 0.87), UDim2.fromScale(0.205, 0.1)
	end
	local top = 0.225 -- where the stats table starts
	if help then
		-- The main reason for the loss (LossReason.luau), or the general hint.
		label({ Name = "Hint", Position = UDim2.fromScale(0.05, 0.13), Size = UDim2.fromScale(0.9, 0.11), Text = help.reason or (string.gsub(text, "^Defeat%. ", "")), TextWrapped = true, MaxText = 22 }).Parent = panel
		local short = help.recommended and help.power < help.recommended
		local line = "Your power " .. num(help.power) .. (if help.recommended then "  /  Recommended " .. num(help.recommended) else "")
		local power = label({ Name = "Power", Position = UDim2.fromScale(0.1, 0.245), Size = UDim2.fromScale(0.8, 0.065), Text = line, TextColor3 = if not help.recommended then COLORS.text elseif short then Color3.fromHex("FF8A80") else Color3.fromHex("7DFFA0"), MaxText = 24 })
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
	local bottom = if tall then (if help then 0.675 else 0.77) elseif help then 0.74 else 0.85 -- the help buttons take a row above Continue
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

	local continue = button({ Name = "Continue", Text = if again then "Close" else "Continue", Position = UDim2.fromScale(0.36, 0.87), Size = UDim2.fromScale(0.28, 0.1), BackgroundColor3 = COLORS.green, MaxText = 28 })
	if nav then
		continue.Position, continue.Size = slot(4)
	end
	continue.Activated:Connect(function()
		done:Fire(true)
	end)
	continue.Parent = panel
	if help then
		local function go(name: string, caption: string, icon: string, x: number, hero: string?)
			local b = button({ Name = name, Text = caption, Icon = icon, IconSide = "Left", Position = UDim2.fromScale(x, if tall then 0.69 else 0.755), Size = UDim2.fromScale(0.42, if tall then 0.085 else 0.1), BackgroundColor3 = COLORS.yellow, MaxText = 28 })
			b.Activated:Connect(function()
				Results.jump = { units = true, hero = hero }
				done:Fire(true)
			end)
			b.Parent = panel
		end
		if help.weakest then
			go("LevelUp", "Level up", "LevelUp", 0.06, help.weakest)
		end
		go("Units", "Units", "Units", if help.weakest then 0.52 else 0.29)
	end
	if nav then
		-- Campaign: Retry the stage, go on to the Next stage, and the Repeat switch. Repeat is the same switch as
		-- Replay on the campaign page and Repeat in battle (the AutoReplay attribute, CampaignAuto.client.luau):
		-- on, a won fight starts again by itself.
		local function icon(key: string): string?
			return if UIKit.hasIcon(key) then key else nil
		end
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
		stageButton("Retry", "Retry", "Reset", 1, nav.retry)
		stageButton("Next", "Next stage", "AutoNext", 2, nav.next)
		local at, size = slot(3)
		local repeatButton = button({ Name = "Repeat", Text = "", Icon = icon("Replay"), IconSide = "Left", Position = at, Size = size, MaxText = 26 })
		local function showRepeat()
			local on = player:GetAttribute("AutoReplay") == true
			repeatButton.Text = if on then "Repeat: ON" else "Repeat: OFF"
			repeatButton.BackgroundColor3 = if on then COLORS.green else COLORS.panelLight
		end
		repeatButton.Activated:Connect(function()
			player:SetAttribute("AutoReplay", player:GetAttribute("AutoReplay") ~= true)
		end)
		local watch = player:GetAttributeChangedSignal("AutoReplay"):Connect(showRepeat)
		repeatButton.Destroying:Connect(function()
			watch:Disconnect()
		end)
		showRepeat()
		repeatButton.Parent = panel
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	task.delay(delay, function() -- lets the last hit play out first
		gui.Enabled = true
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
