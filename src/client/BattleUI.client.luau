--!strict
-- Combat-test battle screen, laid out from Earl's sketch (D-059, D-060):
--   stage name + info on top, settings top-left, Modes/Units/Social on the left,
--   Events on the right, battlefield in the middle, heroes + ability dots along the bottom.
-- Placeholder shapes for now (D-074). The server decides everything (D-069);
-- this script only draws the fight and sends choices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local Effects = require(Combat:WaitForChild("Effects"))
local HeroData = require(Combat:WaitForChild("HeroData"))
local EnemyData = require(Combat:WaitForChild("EnemyData"))
local FightData = require(Combat:WaitForChild("FightData"))

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent

-- Look ---------------------------------------------------------------------------

local COLORS = {
	bg = Color3.fromRGB(24, 22, 34),
	panel = Color3.fromRGB(40, 36, 56),
	panelLight = Color3.fromRGB(60, 54, 82),
	text = Color3.fromRGB(240, 236, 250),
	muted = Color3.fromRGB(170, 162, 190),
	hp = Color3.fromRGB(90, 210, 110),
	hpEnemy = Color3.fromRGB(230, 80, 80),
	ready = Color3.fromRGB(255, 205, 70),
	cooling = Color3.fromRGB(70, 66, 90),
	active = Color3.fromRGB(255, 230, 120),
	heal = Color3.fromRGB(110, 240, 140),
	damage = Color3.fromRGB(255, 255, 255),
}

local RARITY_COLORS = {
	Common = Color3.fromRGB(180, 180, 180),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 170, 40),
	Mythic = Color3.fromRGB(255, 80, 120),
}

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	return inst
end

local function corner(radius: number?): UICorner
	return make("UICorner", { CornerRadius = UDim.new(radius or 0.15, 0) })
end

local function label(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
	}
	for k, v in props do
		if k ~= "MaxText" then
			base[k] = v
		end
	end
	return make("TextLabel", base, { make("UITextSizeConstraint", { MaxTextSize = props.MaxText or 22 }) })
end

local function button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = COLORS.panelLight,
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		AutoButtonColor = true,
	}
	for k, v in props do
		if k ~= "MaxText" then
			base[k] = v
		end
	end
	return make("TextButton", base, { corner(0.2), make("UITextSizeConstraint", { MaxTextSize = props.MaxText or 22 }) })
end

local function defFor(defId: string)
	return HeroData[defId] or EnemyData[defId]
end

-- Screen layout --------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "RiftfallGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BorderSizePixel = 0 }, nil)
root.Parent = gui

-- Top: stage name + info
local banner = make("Frame", {
	Position = UDim2.fromScale(0.25, 0.01),
	Size = UDim2.fromScale(0.5, 0.085),
	BackgroundColor3 = COLORS.panel,
}, { corner(0.25) })
banner.Parent = root
local stageName = label({ Size = UDim2.fromScale(1, 0.55), Text = "Riftfall: Combat Test", MaxText = 26 })
stageName.Parent = banner
local stageInfo = label({
	Position = UDim2.fromScale(0, 0.55),
	Size = UDim2.fromScale(1, 0.4),
	Text = "",
	TextColor3 = COLORS.muted,
	Font = Enum.Font.Gotham,
	MaxText = 16,
})
stageInfo.Parent = banner

-- Turn order strip under the banner (D-013: visible turn order)
local turnStrip = make("Frame", {
	Position = UDim2.fromScale(0.25, 0.1),
	Size = UDim2.fromScale(0.5, 0.05),
	BackgroundTransparency = 1,
}, {
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.01, 0),
	}),
})
turnStrip.Parent = root

-- Top-left settings
local settingsButton = button({ Position = UDim2.fromScale(0.01, 0.015), Size = UDim2.fromScale(0.07, 0.06), Text = "Settings", MaxText = 16 })
settingsButton.Parent = root

-- Left column: Modes / Units / Social. On touch it collapses into one Menu button (D-060).
local leftColumn = make("Frame", {
	Position = UDim2.fromScale(0.01, 0.16),
	Size = UDim2.fromScale(0.1, 0.5),
	BackgroundTransparency = 1,
}, { make("UIListLayout", { Padding = UDim.new(0.04, 0) }) })
leftColumn.Parent = root
local navButtons = {}
for _, name in { "Modes", "Units", "Social" } do
	local b = button({ Size = UDim2.fromScale(1, 0.28), Text = name })
	b.Parent = leftColumn
	table.insert(navButtons, b)
end
local menuButton = button({ Position = UDim2.fromScale(0.01, 0.16), Size = UDim2.fromScale(0.08, 0.08), Text = "Menu", Visible = false })
menuButton.Parent = root

-- Right: Events
local eventsButton = button({ Position = UDim2.fromScale(0.89, 0.18), Size = UDim2.fromScale(0.1, 0.12), Text = "Events" })
eventsButton.Parent = root

-- Toast for buttons that aren't part of the combat test
local toast = label({
	Position = UDim2.fromScale(0.3, 0.155),
	Size = UDim2.fromScale(0.4, 0.04),
	Text = "",
	TextColor3 = COLORS.ready,
	MaxText = 18,
	ZIndex = 20,
})
toast.Parent = root
local function showToast(text: string)
	toast.Text = text
	task.delay(1.8, function()
		if toast.Text == text then
			toast.Text = ""
		end
	end)
end
for _, b in { settingsButton, eventsButton, table.unpack(navButtons) } do
	(b :: TextButton).Activated:Connect(function()
		showToast("Not in the combat test yet")
	end)
end

-- Center: battlefield
local battlefield = make("Frame", {
	Position = UDim2.fromScale(0.13, 0.165),
	Size = UDim2.fromScale(0.74, 0.56),
	BackgroundColor3 = Color3.fromRGB(34, 44, 46),
	ClipsDescendants = false,
}, { corner(0.08) })
battlefield.Parent = root

-- Plain-language log line under the battlefield (pillar 3: readable at a glance)
local logLabel = label({
	Position = UDim2.fromScale(0.13, 0.73),
	Size = UDim2.fromScale(0.74, 0.05),
	Text = "",
	Font = Enum.Font.Gotham,
	TextColor3 = COLORS.text,
	MaxText = 18,
})
logLabel.Parent = root

-- Bottom bar: Units + Abilities
local bottomBar = make("Frame", {
	Position = UDim2.fromScale(0.13, 0.795),
	Size = UDim2.fromScale(0.62, 0.19),
	BackgroundColor3 = COLORS.panel,
}, {
	corner(0.12),
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0.015, 0),
	}),
})
bottomBar.Parent = root

local attackButton = button({
	Position = UDim2.fromScale(0.765, 0.795),
	Size = UDim2.fromScale(0.105, 0.085),
	Text = "Attack",
	BackgroundColor3 = Color3.fromRGB(170, 70, 60),
	Visible = false,
})
attackButton.Parent = root
local autoButton = button({ Position = UDim2.fromScale(0.765, 0.895), Size = UDim2.fromScale(0.105, 0.085), Text = "Auto: OFF" })
autoButton.Parent = root
local speedButton = button({ Position = UDim2.fromScale(0.88, 0.895), Size = UDim2.fromScale(0.105, 0.085), Text = "Speed: 1x" })
speedButton.Parent = root

-- Hero card popup (D-065)
local cardPopup = make("Frame", {
	Position = UDim2.fromScale(0.3, 0.2),
	Size = UDim2.fromScale(0.4, 0.5),
	BackgroundColor3 = COLORS.panel,
	Visible = false,
	ZIndex = 30,
}, { corner(0.06), make("UIStroke", { Color = COLORS.muted, Thickness = 2 }) })
cardPopup.Parent = root
local cardText = make("TextLabel", {
	Position = UDim2.fromScale(0.05, 0.04),
	Size = UDim2.fromScale(0.9, 0.82),
	BackgroundTransparency = 1,
	TextColor3 = COLORS.text,
	Font = Enum.Font.Gotham,
	RichText = true,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextScaled = true,
	ZIndex = 31,
}, { make("UITextSizeConstraint", { MaxTextSize = 18 }) })
cardText.Parent = cardPopup
local closeCard = button({ Position = UDim2.fromScale(0.35, 0.88), Size = UDim2.fromScale(0.3, 0.09), Text = "Close", ZIndex = 31 })
closeCard.Parent = cardPopup
closeCard.Activated:Connect(function()
	cardPopup.Visible = false
end)

-- Fight menu / results overlay
local overlay = make("Frame", {
	Position = UDim2.fromScale(0.3, 0.22),
	Size = UDim2.fromScale(0.4, 0.46),
	BackgroundColor3 = COLORS.panel,
	ZIndex = 25,
}, { corner(0.06) })
overlay.Parent = root
local overlayTitle = label({ Position = UDim2.fromScale(0.05, 0.04), Size = UDim2.fromScale(0.9, 0.16), Text = "Combat Test", ZIndex = 26, MaxText = 30 })
overlayTitle.Parent = overlay
local overlaySub = label({
	Position = UDim2.fromScale(0.05, 0.2),
	Size = UDim2.fromScale(0.9, 0.1),
	Text = "Pick a fight",
	Font = Enum.Font.Gotham,
	TextColor3 = COLORS.muted,
	ZIndex = 26,
	MaxText = 18,
})
overlaySub.Parent = overlay
local fightList = make("Frame", {
	Position = UDim2.fromScale(0.1, 0.33),
	Size = UDim2.fromScale(0.8, 0.62),
	BackgroundTransparency = 1,
	ZIndex = 26,
}, { make("UIListLayout", { Padding = UDim.new(0.03, 0) }) })
fightList.Parent = overlay

-- State ----------------------------------------------------------------------------

local snapshot: { [string]: any }? = nil
local unitById: { [string]: { [string]: any } } = {}
local cards: { [string]: { [string]: any } } = {}
local portraits: { [string]: { [string]: any } } = {}
local awaitingUnit: string? = nil
local readyList: { number } = {}
local autoOn = false
local unlocked = 1

local function nameOf(id: string?): string
	if id and unitById[id] then
		local u = unitById[id]
		return (if u.side == "E" then "enemy " else "") .. u.name
	end
	return "?"
end

-- Hero card text
local function showCard(defId: string, unit: { [string]: any }?)
	local def = defFor(defId)
	if not def then
		return
	end
	local lines = {}
	local rarityColor = RARITY_COLORS[def.rarity] or COLORS.muted
	table.insert(
		lines,
		string.format(
			'<font size="24"><b>%s</b></font>  <font color="#%s">%s</font>',
			def.name,
			rarityColor:ToHex(),
			def.rarity
		)
	)
	if unit then
		table.insert(lines, string.format("Health %d / %d   Attack %d   Speed %d", unit.hp, unit.maxHp, unit.atk, unit.spd))
	else
		table.insert(lines, string.format("Health %d   Attack %d   Speed %d", def.hp, def.atk, def.spd))
	end
	table.insert(lines, "")
	table.insert(lines, "<b>Passive:</b> " .. def.passive.text)
	for i, ability in def.abilities do
		local cd = if unit and unit.cooldowns[i] and unit.cooldowns[i] > 0 then string.format(" (ready in %d)", unit.cooldowns[i]) else " (ready)"
		table.insert(lines, string.format("<b>%s</b> [cooldown %d]%s: %s", ability.name, ability.cooldown, if unit then cd else "", ability.text))
	end
	if def.rowBuffText ~= "" then
		table.insert(lines, "")
		table.insert(lines, string.format("<b>Suggested row:</b> %s. %s", def.row, def.rowBuffText))
		if unit then
			table.insert(lines, if unit.rowBuffActive then "Row buff: active" else "Row buff: not active in this row")
		end
	end
	table.insert(lines, "")
	for _, key in { "Burn", "Shield", "Mark" } do
		local info = Effects.Info[key]
		table.insert(lines, string.format('<font color="#%s"><b>%s</b></font>: %s', info.color:ToHex(), info.name, info.text))
	end
	cardText.Text = table.concat(lines, "\n")
	cardPopup.Visible = true
end

-- Battlefield cards -----------------------------------------------------------------

-- Player side on the left, enemies on the right, front rows facing each other.
local function cardPosition(side: string, row: string, slot: number, rowCount: number): UDim2
	local x
	if side == "P" then
		x = if row == "Front" then 0.3 else 0.08
	else
		x = if row == "Front" then 0.58 else 0.8
	end
	local cardHeight, gap = 0.3, 0.03
	local total = rowCount * cardHeight + (rowCount - 1) * gap
	local y = (1 - total) / 2 + (slot - 1) * (cardHeight + gap)
	return UDim2.fromScale(x, y)
end

local function badge(parent: Instance, name: string, color: Color3, order: number): TextLabel
	local b = label({
		Name = name,
		Size = UDim2.fromScale(0.32, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		TextColor3 = Color3.new(0, 0, 0),
		Text = name,
		LayoutOrder = order,
		Visible = false,
		MaxText = 13,
	})
	corner(0.3).Parent = b
	b.Parent = parent
	return b
end

local function buildCards(state: { [string]: any })
	for _, card in cards do
		card.frame:Destroy()
	end
	cards = {}
	local rowCounts: { [string]: number } = {}
	for _, u in state.units do
		local key = u.side .. u.row
		rowCounts[key] = (rowCounts[key] or 0) + 1
	end
	for _, u in state.units do
		local def = defFor(u.defId)
		local frame = make("TextButton", {
			Name = u.id,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.13, 0.3),
			Position = cardPosition(u.side, u.row, u.slot, rowCounts[u.side .. u.row]),
		})
		local body = make("Frame", {
			Name = "Body",
			Size = UDim2.fromScale(0.7, 0.55),
			Position = UDim2.fromScale(0.15, 0.05),
			BackgroundColor3 = def.color,
		}, { corner(0.5), make("UIStroke", { Name = "Stroke", Color = COLORS.active, Thickness = 0 }) })
		body.Parent = frame
		local nameLabel = label({ Size = UDim2.fromScale(1, 0.14), Position = UDim2.fromScale(0, 0.6), Text = u.name, MaxText = 15 })
		nameLabel.Parent = frame
		local hpBack = make("Frame", {
			Size = UDim2.fromScale(0.9, 0.07),
			Position = UDim2.fromScale(0.05, 0.75),
			BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		}, { corner(0.5) })
		hpBack.Parent = frame
		local hpFill = make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if u.side == "P" then COLORS.hp else COLORS.hpEnemy,
		}, { corner(0.5) })
		hpFill.Parent = hpBack
		local shieldFill = make("Frame", {
			Size = UDim2.fromScale(0, 0.5),
			Position = UDim2.fromScale(0, -0.6),
			BackgroundColor3 = Effects.Info.Shield.color,
		}, { corner(0.5) })
		shieldFill.Parent = hpBack
		local badges = make("Frame", {
			Size = UDim2.fromScale(1, 0.11),
			Position = UDim2.fromScale(0, 0.86),
			BackgroundTransparency = 1,
		}, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0.02, 0),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		badges.Parent = frame
		local burnBadge = badge(badges, "Burn", Effects.Info.Burn.color, 1)
		local shieldBadge = badge(badges, "Shield", Effects.Info.Shield.color, 2)
		local markBadge = badge(badges, "Mark", Effects.Info.Mark.color, 3)
		frame.Parent = battlefield
		frame.Activated:Connect(function()
			showCard(u.defId, unitById[u.id])
		end)
		cards[u.id] = {
			frame = frame,
			body = body,
			hpFill = hpFill,
			shieldFill = shieldFill,
			burnBadge = burnBadge,
			shieldBadge = shieldBadge,
			markBadge = markBadge,
			side = u.side,
		}
	end
end

-- Bottom bar portraits with ability dots ------------------------------------------------

local function choose(choice: number)
	if awaitingUnit then
		battleAction:FireServer("choose", choice)
		awaitingUnit = nil
		attackButton.Visible = false
	end
end

local function buildPortraits(state: { [string]: any })
	for _, p in portraits do
		p.frame:Destroy()
	end
	portraits = {}
	local order = 0
	for _, u in state.units do
		if u.side ~= "P" then
			continue
		end
		order += 1
		local def = defFor(u.defId)
		local frame = make("TextButton", {
			Name = u.id,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			Size = UDim2.fromScale(0.17, 0.85),
			BackgroundColor3 = COLORS.panelLight,
		}, {
			corner(0.12),
			make("UIStroke", {
				Name = "Stroke",
				Color = COLORS.active,
				Thickness = 0,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
		})
		local face = make("Frame", {
			Size = UDim2.fromScale(0.5, 0.42),
			Position = UDim2.fromScale(0.25, 0.04),
			BackgroundColor3 = def.color,
		}, { corner(0.5) })
		face.Parent = frame
		local nameLabel = label({ Size = UDim2.fromScale(1, 0.17), Position = UDim2.fromScale(0, 0.47), Text = u.name, MaxText = 15 })
		nameLabel.Parent = frame
		local dotsRow = make("Frame", {
			Size = UDim2.fromScale(0.95, 0.3),
			Position = UDim2.fromScale(0.025, 0.66),
			BackgroundTransparency = 1,
		}, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0.04, 0),
			}),
		})
		dotsRow.Parent = frame
		local dots = {}
		for i, ability in def.abilities do
			local dot = button({
				Name = ability.name,
				LayoutOrder = i,
				Size = UDim2.fromScale(0.3, 1),
				Text = string.sub(ability.name, 1, 1),
				BackgroundColor3 = COLORS.ready,
				TextColor3 = Color3.new(0, 0, 0),
				MaxText = 16,
			})
			make("UIAspectRatioConstraint", { AspectRatio = 1 }).Parent = dot
			dot.Parent = dotsRow
			dot.Activated:Connect(function()
				if awaitingUnit == u.id and table.find(readyList, i) then
					choose(i)
				else
					showCard(u.defId, unitById[u.id])
				end
			end)
			dots[i] = dot
		end
		frame.Parent = bottomBar
		frame.Activated:Connect(function()
			showCard(u.defId, unitById[u.id])
		end)
		portraits[u.id] = { frame = frame, dots = dots }
	end
end

-- Drawing state -----------------------------------------------------------------------

local function render(state: { [string]: any })
	snapshot = state
	for _, u in state.units do
		unitById[u.id] = u
		local card = cards[u.id]
		if card then
			card.frame.Visible = u.alive
			card.hpFill.Size = UDim2.fromScale(math.clamp(u.hp / u.maxHp, 0, 1), 1)
			card.shieldFill.Size = UDim2.fromScale(math.clamp(u.shield / u.maxHp, 0, 1), 0.5)
			card.burnBadge.Visible = u.burnCount > 0
			card.burnBadge.Text = if u.burnCount > 1 then "Burn x" .. u.burnCount else "Burn"
			card.shieldBadge.Visible = u.shield > 0
			card.markBadge.Visible = u.marked
			local stroke = card.body:FindFirstChild("Stroke") :: UIStroke
			stroke.Thickness = if state.current == u.id then 4 else 0
		end
		local portrait = portraits[u.id]
		if portrait then
			portrait.frame.BackgroundTransparency = if u.alive then 0 else 0.7
			local stroke = portrait.frame:FindFirstChild("Stroke") :: UIStroke
			stroke.Thickness = if awaitingUnit == u.id then 4 elseif state.current == u.id then 2 else 0
			for i, dot in portrait.dots do
				local cd = u.cooldowns[i] or 0
				local ability = defFor(u.defId).abilities[i]
				if cd > 0 then
					dot.BackgroundColor3 = COLORS.cooling
					dot.TextColor3 = COLORS.muted
					dot.Text = tostring(cd)
				else
					dot.BackgroundColor3 = COLORS.ready
					dot.TextColor3 = Color3.new(0, 0, 0)
					dot.Text = string.sub(ability.name, 1, 1)
				end
			end
		end
	end

	for _, child in turnStrip:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for i, id in state.upcoming do
		local u = unitById[id]
		if u then
			local chip = label({
				Size = UDim2.fromScale(0.11, 1),
				Text = u.name,
				LayoutOrder = i,
				BackgroundTransparency = 0,
				BackgroundColor3 = if u.side == "P" then Color3.fromRGB(50, 90, 60) else Color3.fromRGB(100, 45, 50),
				MaxText = 14,
			})
			corner(0.3).Parent = chip
			if i == 1 then
				make("UIStroke", { Color = COLORS.active, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }).Parent = chip
			end
			chip.Parent = turnStrip
		end
	end
	stageInfo.Text = string.format("Round %d", math.max(1, state.round))
end

-- Animations --------------------------------------------------------------------------

-- Floating numbers queue up per unit so they never sit on top of each other.
local speed = 1
local floatQueue: { [string]: number } = {} -- time the next float on this unit may start

local function floatText(id: string, text: string, color: Color3)
	local card = cards[id]
	if not card then
		return
	end
	local gap = 0.28 / speed
	local now = os.clock()
	local startAt = math.max(now, floatQueue[id] or 0)
	floatQueue[id] = startAt + gap
	task.delay(startAt - now, function()
		if not card.frame.Parent then
			return
		end
		local pos = card.frame.Position
		local t = label({
			Text = text,
			TextColor3 = color,
			Size = UDim2.fromScale(0.16, 0.07),
			Position = UDim2.new(pos.X.Scale - 0.015, 0, pos.Y.Scale + 0.02, 0),
			ZIndex = 10,
			TextStrokeTransparency = 0.2,
			MaxText = 24,
		})
		t.Parent = battlefield
		local tween = TweenService:Create(t, TweenInfo.new(0.9 / speed, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(pos.X.Scale - 0.015, 0, pos.Y.Scale - 0.12, 0),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		tween:Play()
		tween.Completed:Once(function()
			t:Destroy()
		end)
	end)
end

local function lunge(id: string)
	local card = cards[id]
	if not card then
		return
	end
	local dir = if card.side == "P" then 0.12 else -0.12
	local body = card.body
	local start = UDim2.fromScale(0.15, 0.05)
	local out = TweenService:Create(body, TweenInfo.new(0.12), { Position = UDim2.fromScale(0.15 + dir, 0.05) })
	out:Play()
	out.Completed:Once(function()
		TweenService:Create(body, TweenInfo.new(0.15), { Position = start }):Play()
	end)
end

local function flash(id: string, color: Color3)
	local card = cards[id]
	if not card then
		return
	end
	local body = card.body
	local original = defFor(unitById[id].defId).color
	body.BackgroundColor3 = color
	TweenService:Create(body, TweenInfo.new(0.35), { BackgroundColor3 = original }):Play()
end

-- Turns an event into a plain sentence for the log line.
local function describe(e: { [string]: any }): string?
	if e.type == "ability" then
		return string.format("%s uses %s!", nameOf(e.source), e.name)
	elseif e.type == "attack" then
		return string.format("%s attacks %s.", nameOf(e.source), nameOf(e.target))
	elseif e.type == "combo" then
		return string.format("Combo! %s", e.text)
	elseif e.type == "detonate" then
		return string.format("%s detonates %d Burn damage on %s!", nameOf(e.source), e.total, nameOf(e.target))
	elseif e.type == "shieldBreak" then
		return string.format("%s's Shield broke.", nameOf(e.target))
	elseif e.type == "passive" then
		return e.text
	elseif e.type == "defeat" then
		return string.format("%s is defeated.", nameOf(e.target))
	end
	return nil
end

local function playEvents(events: { any })
	local lines = {}
	for _, e in events do
		if e.type == "attack" or e.type == "ability" then
			lunge(e.source)
		elseif e.type == "damage" then
			if e.amount > 0 then
				local color = if e.kind == "burn" then Effects.Info.Burn.color else COLORS.damage
				floatText(e.target, "-" .. e.amount, color)
				flash(e.target, Color3.fromRGB(255, 80, 80))
			end
			if e.absorbed > 0 then
				floatText(e.target, "Blocked " .. e.absorbed, Effects.Info.Shield.color)
			end
		elseif e.type == "heal" and e.amount > 0 then
			floatText(e.target, "+" .. e.amount, COLORS.heal)
		elseif e.type == "burnApplied" then
			floatText(e.target, "Burn!", Effects.Info.Burn.color)
		elseif e.type == "marked" then
			floatText(e.target, "Marked!", Effects.Info.Mark.color)
		elseif e.type == "shieldGain" then
			floatText(e.target, "Shield!", Effects.Info.Shield.color)
		elseif e.type == "combo" then
			floatText(e.target, "Combo!", COLORS.ready)
		end
		local line = describe(e)
		if line then
			table.insert(lines, line)
		end
	end
	if #lines > 0 then
		logLabel.Text = table.concat(lines, "  ", math.max(1, #lines - 1), #lines)
	end
end

-- Menu ----------------------------------------------------------------------------------

local function showMenu(title: string, subtitle: string)
	overlay.Visible = true
	overlayTitle.Text = title
	overlaySub.Text = subtitle
	for _, child in fightList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for i, fight in FightData do
		local isUnlocked = i <= unlocked
		local b = button({
			Size = UDim2.fromScale(1, 0.2),
			Text = if isUnlocked then fight.name else fight.name .. " (locked)",
			BackgroundColor3 = if isUnlocked then COLORS.panelLight else COLORS.cooling,
			TextColor3 = if isUnlocked then COLORS.text else COLORS.muted,
			ZIndex = 27,
			LayoutOrder = i,
		})
		b.Parent = fightList
		b.Activated:Connect(function()
			if isUnlocked then
				overlay.Visible = false
				battleAction:FireServer("start", i)
			end
		end)
	end
end

-- Input ---------------------------------------------------------------------------------

attackButton.Activated:Connect(function()
	choose(0)
end)

speedButton.Activated:Connect(function()
	speed = if speed == 1 then 2 else 1
	speedButton.Text = string.format("Speed: %dx", speed)
	speedButton.BackgroundColor3 = if speed == 2 then Color3.fromRGB(60, 100, 150) else COLORS.panelLight
	battleAction:FireServer("setSpeed", speed)
end)

autoButton.Activated:Connect(function()
	autoOn = not autoOn
	autoButton.Text = if autoOn then "Auto: ON" else "Auto: OFF"
	autoButton.BackgroundColor3 = if autoOn then Color3.fromRGB(60, 130, 80) else COLORS.panelLight
	battleAction:FireServer("setAuto", autoOn)
	if autoOn then
		awaitingUnit = nil
		attackButton.Visible = false
	end
end)

-- Phone layout: collapse the left column into one Menu button (D-060).
local function applyInputLayout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	menuButton.Visible = touch
	leftColumn.Visible = not touch
	if touch then
		leftColumn.Position = UDim2.fromScale(0.01, 0.26)
	else
		leftColumn.Position = UDim2.fromScale(0.01, 0.16)
	end
end
menuButton.Activated:Connect(function()
	leftColumn.Visible = not leftColumn.Visible
end)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyInputLayout)
applyInputLayout()

-- Server messages ------------------------------------------------------------------------

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	local kind = message.type
	if kind == "menu" then
		unlocked = message.unlocked
		showMenu("Combat Test", "Pick a fight")
	elseif kind == "start" then
		overlay.Visible = false
		cardPopup.Visible = false
		stageName.Text = message.name
		logLabel.Text = ""
		unitById = {}
		for _, u in message.state.units do
			unitById[u.id] = u
		end
		buildCards(message.state)
		buildPortraits(message.state)
		render(message.state)
	elseif kind == "turn" or kind == "action" then
		for _, u in message.state.units do
			unitById[u.id] = u
		end
		playEvents(message.events)
		render(message.state)
	elseif kind == "await" then
		awaitingUnit = message.unit
		readyList = message.ready
		attackButton.Visible = true
		logLabel.Text = string.format("%s's turn: tap a ready ability, or Attack.", nameOf(message.unit))
		if snapshot then
			render(snapshot)
		end
	elseif kind == "end" then
		awaitingUnit = nil
		attackButton.Visible = false
		unlocked = message.unlocked
		local title = if message.result == "win" then "Victory!" else "Defeat"
		local sub = if message.hitLimit
			then "The fight went too long (turn limit). Attackers lose."
			else string.format("Finished in %d rounds.", message.turns)
		showMenu(title, sub)
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
battleAction:FireServer("hello")
