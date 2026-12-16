--!strict
-- Hub screens around the battle screen (D-060: the battle screen is the hub):
-- currencies on top, Campaign / Summon / Rewards on the right, Units on the left.
-- The server owns all data; this script asks it for changes and redraws.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Art = require(script.Parent:WaitForChild("PyreArt"))
local Guard = require(script.Parent:WaitForChild("GuardArt"))
local Stoker = require(script.Parent:WaitForChild("StokerArt"))
local Warden = require(script.Parent:WaitForChild("WardenArt"))
local Tracker = require(script.Parent:WaitForChild("TrackerArt"))
local visuals: {[string]: any} = {Pyre = Art, Tracker = Tracker, Warden = Warden, Stoker = Stoker, Guard = Guard}
local function hasArt(id: string): boolean
	return visuals[id] ~= nil and visuals[id].ready
end
local Keywords = require(script.Parent:WaitForChild("Keywords"))
local showPyre = require(script.Parent:WaitForChild("PyreShowcase"))
local COLORS = UIKit.COLORS
local RARITY_COLORS = UIKit.RARITY_COLORS
local make = UIKit.make
local corner = UIKit.corner
local label = UIKit.label
local button = UIKit.button

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local EnemyData = require(Shared.Combat:WaitForChild("EnemyData"))
local Campaign = require(Shared:WaitForChild("Progression"):WaitForChild("Campaign"))
local Config = require(Shared.Progression:WaitForChild("Config"))

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent
local hubRequest = remotes:WaitForChild("HubRequest") :: RemoteFunction

local NAMES = Config.CurrencyNames
local MAX_FRONT, MAX_BACK = 2, 3

-- State ---------------------------------------------------------------------------

local view: { [string]: any }? = nil
local inBattle = false
local current = "campaign" -- which tab shows when the middle of the screen is on "panel"
local selectedStage = 1
local selectedHero: string? = nil
local lastResult = ""
local summonResults: { any } = {}

-- Helpers -------------------------------------------------------------------------

local function textBlock(props: { [string]: any }): TextLabel
	props.RichText = true
	props.TextWrapped = true
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Top
	props.Font = props.Font or Enum.Font.Gotham
	props.MaxText = props.MaxText or 18
	return label(props)
end

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function hex(c: Color3): string
	return "#" .. c:ToHex()
end

local function stars(n: number): string
	return string.rep("★", n) .. string.rep("☆", Config.MaxStars - n)
end

local function heroView(id: string): { [string]: any }?
	if not view then
		return nil
	end
	for _, h in view.heroes do
		if h.id == id then
			return h
		end
	end
	return nil
end

local function rowOf(id: string): string?
	if not view then
		return nil
	end
	for _, row in { "Front", "Back" } do
		if table.find(view.team[row], id) then
			return row
		end
	end
	return nil
end

-- Screen -------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "RiftfallHub",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 2,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

local currencyBar = textBlock({
	Position = UDim2.fromScale(0.76, 0.015),
	Size = UDim2.fromScale(0.23, 0.07),
	BackgroundTransparency = 0,
	BackgroundColor3 = COLORS.panel,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	Font = Enum.Font.GothamBold,
	MaxText = 16,
	Text = "Loading...",
})
corner(0.25).Parent = currencyBar
currencyBar.Parent = gui

-- The battle screen owns the middle of the screen and the notice line. Its "Center" attribute is
-- "battle", "card" or "panel", and only that one thing is drawn there.
local battleGui = player:WaitForChild("PlayerGui"):WaitForChild("RiftfallGui")
local function showToast(text: string)
	battleGui:SetAttribute("Toast", text)
end
local function setCenter(name: string)
	battleGui:SetAttribute("Center", name)
end
local function panelOpen(): boolean
	return battleGui:GetAttribute("Center") == "panel"
end

-- Keep the currency bar clear of Roblox's own buttons in the top-right corner.
local function applyTopbar()
	local width = gui.AbsoluteSize.X
	local free = GuiService.TopbarInset
	local right = if free.Width > 0 then math.min(width * 0.99, free.Max.X - 4) else width * 0.99
	currencyBar.Size = UDim2.new(0, math.max(0, right - width * 0.76), 0.07, 0)
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applyTopbar)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyTopbar)

-- Right column, under Events
local campaignButton = button({ Position = UDim2.fromScale(0.89, 0.32), Size = UDim2.fromScale(0.1, 0.11), Text = "Campaign" })
campaignButton.Parent = gui
local summonButton = button({ Position = UDim2.fromScale(0.89, 0.45), Size = UDim2.fromScale(0.1, 0.11), Text = "Summon" })
summonButton.Parent = gui
local rewardsButton = button({ Position = UDim2.fromScale(0.89, 0.58), Size = UDim2.fromScale(0.1, 0.11), Text = "Rewards", MaxText = 18 })
rewardsButton.Parent = gui

local function openPreview(id: string)
	if gui:FindFirstChild("PyreShowcase") then
		return
	end
	showPyre(gui, HeroData[id])
end

local function panel(): Frame
	local f = make("Frame", {
		Position = UIKit.CENTER_POSITION,
		Size = UIKit.CENTER_SIZE,
		BackgroundColor3 = COLORS.panel,
		Visible = false,
		ZIndex = 5,
	}, { corner(0.04) })
	f.Parent = gui
	return f
end

local function scroller(parent: Instance, position: UDim2, size: UDim2): ScrollingFrame
	local s = make("ScrollingFrame", {
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 6,
	})
	s.Parent = parent
	return s
end

-- Campaign panel ---------------------------------------------------------------------

local campaignPanel = panel()
label({ Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.3, 0.08), Text = "Campaign", MaxText = 26, ZIndex = 6 }).Parent =
	campaignPanel
local stageList = scroller(campaignPanel, UDim2.fromScale(0.02, 0.12), UDim2.fromScale(0.28, 0.85))
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = stageList

local resultLabel = textBlock({
	Position = UDim2.fromScale(0.33, 0.02),
	Size = UDim2.fromScale(0.65, 0.1),
	TextColor3 = COLORS.ready,
	Font = Enum.Font.GothamBold,
	ZIndex = 6,
	Text = "",
})
resultLabel.Parent = campaignPanel
local stageText = textBlock({ Position = UDim2.fromScale(0.33, 0.13), Size = UDim2.fromScale(0.65, 0.64), ZIndex = 6, Text = "" })
stageText.Parent = campaignPanel
local editTeamButton = button({ Position = UDim2.fromScale(0.33, 0.8), Size = UDim2.fromScale(0.25, 0.15), Text = "Edit team", ZIndex = 6 })
editTeamButton.Parent = campaignPanel
local fightButton = button({
	Position = UDim2.fromScale(0.68, 0.8),
	Size = UDim2.fromScale(0.3, 0.15),
	Text = "Fight!",
	BackgroundColor3 = Color3.fromRGB(150, 60, 50),
	ZIndex = 6,
})
fightButton.Parent = campaignPanel

-- Let artists review the animations in Studio even on a fresh test profile.
if game:GetService("RunService"):IsStudio() then
	editTeamButton.Size = UDim2.fromScale(.15,.15)
	fightButton.Position = UDim2.fromScale(.816,.8)
	fightButton.Size = UDim2.fromScale(.164,.15)
	local colors = {Color3.fromRGB(104,43,51), Color3.fromRGB(62,91,48), Color3.fromRGB(36,84,105), Color3.fromRGB(149,72,34), Color3.fromRGB(87,69,118)}
	for i,id in {"Pyre","Tracker","Warden","Stoker","Guard"} do
		if hasArt(id) then
			local preview = button({
				Name = "Preview"..id, Text = id, ZIndex = 6, MaxText = 17,
				Position = UDim2.fromScale(.482+(i-1)*.066,.8), Size = UDim2.fromScale(.063,.15),
				BackgroundColor3 = colors[i],
			})
			preview.Parent = campaignPanel
			preview.Activated:Connect(function() openPreview(id) end)
		end
	end
end

local function unitList(layout: { [string]: { string } }, scale: number?, hpScale: number?): string
	local parts = {}
	for _, row in { "Front", "Back" } do
		local names = {}
		for _, id in layout[row] do
			local def = EnemyData[id] or HeroData[id]
			if scale then
				table.insert(names, string.format("%s (%d hp, %d atk)", def.name, math.floor(def.hp * (hpScale or scale)), math.floor(def.atk * scale)))
			else
				local h = heroView(id)
				table.insert(names, if h then string.format("%s Lv %d %s", def.name, h.level, string.rep("★", h.stars)) else def.name)
			end
		end
		table.insert(parts, string.format("<b>%s:</b> %s", row, if #names > 0 then table.concat(names, ", ") else "-"))
	end
	return table.concat(parts, "\n")
end

local function drawCampaign()
	if not view then
		return
	end
	clear(stageList)
	for i, stage in Campaign do
		local unlocked = i <= view.stage
		local cleared = i < view.stage or (view.campaignDone == true)
		local b = button({
			Size = UDim2.new(1, -8, 0, 40),
			Text = stage.name .. (if cleared then "  ✓" elseif not unlocked then "  (locked)" else ""),
			BackgroundColor3 = if i == selectedStage then COLORS.active elseif unlocked then COLORS.panelLight else COLORS.cooling,
			TextColor3 = if i == selectedStage then COLORS.bg elseif unlocked then COLORS.text else COLORS.muted,
			LayoutOrder = i,
			ZIndex = 7,
			MaxText = 18,
		})
		b.Parent = stageList
		b.Activated:Connect(function()
			if unlocked then
				selectedStage = i
				drawCampaign()
			else
				showToast("Clear the stage before it first")
			end
		end)
	end

	local stage = Campaign[selectedStage]
	local r = stage.rewards
	local firstTime = selectedStage == view.stage and not view.campaignDone
	local rewardParts = { string.format("%d %s", r.gold, NAMES.gold), string.format("%d XP", r.xp) }
	if r.cores > 0 then
		table.insert(rewardParts, string.format("%d %s", r.cores, NAMES.cores))
	end
	if firstTime then
		table.insert(rewardParts, string.format("%d %s (first clear)", r.gems, NAMES.gems))
	end
	stageText.Text = table.concat({
		string.format('<font size="24"><b>Stage %s</b></font>', stage.name),
		"",
		'<font color="' .. hex(COLORS.hpEnemy) .. '"><b>Enemies</b></font>',
		unitList(stage.enemies, stage.scale, stage.hpScale),
		"",
		'<font color="' .. hex(COLORS.ready) .. '"><b>Rewards</b></font>',
		table.concat(rewardParts, ", "),
		"",
		string.format('<font color="%s"><b>Your team</b></font> (%d of %d slots)', hex(COLORS.hp), #view.team.Front + #view.team.Back, view.slots),
		unitList(view.team),
	}, "\n")
	resultLabel.Text = lastResult
end

-- Units panel (hero growth + team builder) -----------------------------------------------

local unitsPanel = panel()
local teamText = textBlock({ Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.58, 0.09), ZIndex = 6, Text = "" })
teamText.Parent = unitsPanel
local autoFillButton = button({ Position = UDim2.fromScale(0.62, 0.02), Size = UDim2.fromScale(0.17, 0.08), Text = "Auto-fill", ZIndex = 6 })
autoFillButton.Parent = unitsPanel
local unitsBack = button({ Position = UDim2.fromScale(0.81, 0.02), Size = UDim2.fromScale(0.17, 0.08), Text = "Back", ZIndex = 6 })
unitsBack.Parent = unitsPanel
local heroList = scroller(unitsPanel, UDim2.fromScale(0.02, 0.13), UDim2.fromScale(0.42, 0.85))
make("UIGridLayout", { CellSize = UDim2.new(0.31, 0, 0, 96), CellPadding = UDim2.new(0.02, 0, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder }).Parent =
	heroList
local heroText = textBlock({ Position = UDim2.fromScale(0.47, 0.13), Size = UDim2.fromScale(0.51, 0.5), ZIndex = 6, MaxText = 16, Text = "" })
heroText.Parent = unitsPanel
Keywords.attach(heroText)
local artButton = button({
	Name = "PyreDetails", Visible = false, Text = "", ZIndex = 7,
	BackgroundColor3 = COLORS.bg, Position = UDim2.fromScale(0.47, 0.13),
	Size = UDim2.fromScale(0.16, 0.5),
})
artButton.Parent = unitsPanel
local artStage = make("Frame", { Size = UDim2.fromScale(1, 0.81), BackgroundTransparency = 1 })
artStage.Parent = artButton

label({Text = "Preview", MaxText = 15, TextColor3 = COLORS.ready, Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.16)}).Parent = artButton
artButton.Activated:Connect(function() if selectedHero then openPreview(selectedHero) end end)

local function smallButton(text: string, x: number, y: number): TextButton
	local b = button({ Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(0.16, 0.13), Text = text, ZIndex = 6, MaxText = 16 })
	b.Parent = unitsPanel
	return b
end
local levelButton = smallButton("Level up", 0.47, 0.66)
local starButton = smallButton("Star up", 0.645, 0.66)
local resetButton = smallButton("Reset", 0.82, 0.66)
local frontButton = smallButton("Front row", 0.47, 0.83)
local backButton = smallButton("Back row", 0.645, 0.83)
local removeButton = smallButton("Remove", 0.82, 0.83)

local function drawUnits()
	if not view then
		return
	end
	local count = #view.team.Front + #view.team.Back
	teamText.Text = string.format(
		"<b>Team %d/%d</b>  (%s)\n%s",
		count,
		view.slots,
		if inBattle
			then "changes count from your next battle"
			else string.format("more slots at player level %d and %d", Config.SlotUnlocks[4], Config.SlotUnlocks[5]),
		string.gsub(unitList(view.team), "\n", "   ")
	)

	clear(heroList)
	for i, h in view.heroes do
		local def = HeroData[h.id]
		local row = rowOf(h.id)
		local tile = button({
			Text = "",
			BackgroundColor3 = if h.id == selectedHero then COLORS.active else COLORS.panelLight,
			LayoutOrder = i,
			ZIndex = 7,
		})
		make("UIStroke", { Color = RARITY_COLORS[def.rarity] or COLORS.muted, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }).Parent = tile
		local withPortrait = hasArt(h.id)
		if withPortrait then
			local portrait = make("Frame", {
				Size = UDim2.fromScale(1, 0.44), BackgroundTransparency = 1, ZIndex = 8,
			})
			portrait.Parent = tile
			visuals[h.id].icon(portrait, 0)
		end
		textBlock({
			Position = UDim2.fromScale(0, if withPortrait then 0.44 else 0),
			Size = UDim2.fromScale(1, if withPortrait then 0.55 else 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextColor3 = if h.id == selectedHero then COLORS.bg else COLORS.text,
			ZIndex = 8,
			MaxText = 15,
			Text = string.format(
				"<b>%s</b>\nLv %d  %s\n%s",
				def.name,
				h.level,
				string.rep("★", h.stars),
				if row then "In team: " .. row elseif h.dupes > 0 then string.format("+%d dupe", h.dupes) else ""
			),
		}).Parent = tile
		tile.Parent = heroList
		tile.Activated:Connect(function()
			selectedHero = h.id
			drawUnits()
		end)
	end

	local h = if selectedHero then heroView(selectedHero) else nil
	local showArt = h ~= nil and hasArt(h.id)
	artButton.Visible = showArt
	artStage:ClearAllChildren()
	if showArt and h then visuals[h.id].actor(artStage, 1.12) end
	heroText.Position = UDim2.fromScale(if showArt then 0.645 else 0.47, 0.13)
	heroText.Size = UDim2.fromScale(if showArt then 0.335 else 0.51, 0.5)
	for _, b in { levelButton, starButton, resetButton, frontButton, backButton, removeButton } do
		b.Visible = h ~= nil
	end
	if not h then
		heroText.Text = "Tap a hero to level it up, add stars, or put it in your team."
		return
	end
	local def = HeroData[h.id]
	local lines = {
		string.format(
			'<b>%s</b>  <font color="%s">%s</font>  %s',
			def.name,
			hex(RARITY_COLORS[def.rarity] or COLORS.muted),
			def.rarity,
			stars(h.stars)
		),
		string.format(
			"Level %d / %d    Health %d    Attack %d    Speed %d",
			h.level,
			Config.MaxLevel,
			math.floor(def.hp * h.mult),
			math.floor(def.atk * h.mult),
			def.spd
		),
		"<b>Passive:</b> " .. Keywords.mark(def.passive.text),
	}
	for _, a in def.abilities do
		table.insert(lines, string.format("<b>%s</b> (cooldown %d): %s", a.name, a.cooldown, Keywords.mark(a.text)))
	end
	if def.rowBuffText ~= "" then
		table.insert(lines, string.format("<b>Suggested row:</b> %s. %s", def.row, def.rowBuffText))
	end
	heroText.Text = table.concat(lines, "\n")

	levelButton.Text = if h.levelGold
		then string.format("Level up\n%d %s%s", h.levelGold, NAMES.gold, if h.levelCores > 0 then string.format(" + %d core", h.levelCores) else "")
		else "Max level"
	starButton.Text = if h.starCost then string.format("Star up\n%d/%d dupes", h.dupes, h.starCost) else "Max stars"
	resetButton.Text = if h.level > 1 then string.format("Reset\nget %d %s", h.refundGold, NAMES.gold) else "Reset"
	local row = rowOf(h.id)
	frontButton.BackgroundColor3 = if row == "Front" then Color3.fromRGB(60, 130, 80) else COLORS.panelLight
	backButton.BackgroundColor3 = if row == "Back" then Color3.fromRGB(60, 130, 80) else COLORS.panelLight
	removeButton.Visible = row ~= nil
end

-- Summon panel -------------------------------------------------------------------------

local summonPanel = panel()
label({ Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.3, 0.08), Text = "Summon", MaxText = 26, ZIndex = 6 }).Parent =
	summonPanel
local summonBack = button({ Position = UDim2.fromScale(0.81, 0.02), Size = UDim2.fromScale(0.17, 0.08), Text = "Back", ZIndex = 6 })
summonBack.Parent = summonPanel
local oddsText = textBlock({ Position = UDim2.fromScale(0.02, 0.13), Size = UDim2.fromScale(0.4, 0.62), ZIndex = 6, Text = "" })
oddsText.Parent = summonPanel
local summonOne = button({ Position = UDim2.fromScale(0.02, 0.8), Size = UDim2.fromScale(0.19, 0.15), Text = "", ZIndex = 6, MaxText = 18 })
summonOne.Parent = summonPanel
local summonTen = button({
	Position = UDim2.fromScale(0.23, 0.8),
	Size = UDim2.fromScale(0.19, 0.15),
	Text = "",
	ZIndex = 6,
	MaxText = 18,
	BackgroundColor3 = Color3.fromRGB(90, 60, 140),
})
summonTen.Parent = summonPanel
local resultGrid = make("Frame", { Position = UDim2.fromScale(0.45, 0.13), Size = UDim2.fromScale(0.53, 0.84), BackgroundTransparency = 1, ZIndex = 6 })
make("UIGridLayout", { CellSize = UDim2.fromScale(0.18, 0.45), CellPadding = UDim2.fromScale(0.02, 0.04), SortOrder = Enum.SortOrder.LayoutOrder }).Parent =
	resultGrid
resultGrid.Parent = summonPanel

local function drawSummon()
	if not view then
		return
	end
	local lines = { "<b>Odds per summon</b> (shown before you spend)" }
	for _, entry in Config.RarityOdds do
		table.insert(
			lines,
			string.format('<font color="%s">%s</font>: %s%%', hex(RARITY_COLORS[entry.rarity]), entry.rarity, tostring(entry.chance))
		)
	end
	table.insert(lines, "")
	table.insert(lines, "<b>Guarantees</b>")
	table.insert(lines, string.format("Epic or better within %d summons (%d so far)", Config.Pity.Epic, view.pity.Epic))
	table.insert(lines, string.format("Legendary within %d summons (%d so far)", Config.Pity.Legendary, view.pity.Legendary))
	table.insert(lines, string.format("Mythic within %d summons (%d so far)", Config.Pity.Mythic, view.pity.Mythic))
	if not view.firstTenDone then
		table.insert(lines, '<font color="' .. hex(COLORS.ready) .. '">Your first 10-summon includes at least one Epic.</font>')
	end
	table.insert(lines, "")
	table.insert(lines, "A hero you already own becomes a duplicate, used to add stars.")
	oddsText.Text = table.concat(lines, "\n")
	summonOne.Text = string.format("Summon 1\n%d %s", Config.SummonCost, NAMES.gems)
	summonTen.Text = string.format("Summon 10\n%d %s", Config.SummonTenCost, NAMES.gems)

	clear(resultGrid)
	for i, r in summonResults do
		local def = HeroData[r.id]
		local tile = make("Frame", { BackgroundColor3 = COLORS.panelLight, LayoutOrder = i, ZIndex = 7 }, { corner(0.12) })
		make("UIStroke", { Color = RARITY_COLORS[r.rarity] or COLORS.muted, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }).Parent = tile
		local withPortrait = hasArt(r.id)
		if withPortrait then
			local portrait = make("Frame", {
				Size = UDim2.fromScale(1, 0.44), BackgroundTransparency = 1, ZIndex = 8,
			})
			portrait.Parent = tile
			visuals[r.id].icon(portrait, 0)
		end
		textBlock({
			Position = UDim2.fromScale(0, if withPortrait then 0.44 else 0),
			Size = UDim2.fromScale(1, if withPortrait then 0.55 else 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 8,
			MaxText = 15,
			Text = string.format(
				'<b>%s</b>\n<font color="%s">%s</font>\n%s',
				def.name,
				hex(RARITY_COLORS[r.rarity]),
				r.rarity,
				if r.new then '<font color="' .. hex(COLORS.ready) .. '">NEW!</font>' else "+1 dupe"
			),
		}).Parent = tile
		tile.Parent = resultGrid
	end
end

-- Drawing and requests ------------------------------------------------------------------

local panels = { campaign = campaignPanel, units = unitsPanel, summon = summonPanel }

local function redraw()
	if view then
		currencyBar.Text = string.format(
			"Lv %d (%d/%d XP)   %s %d   %s %d   %s %d",
			view.level,
			view.xpInLevel,
			view.xpPerLevel,
			NAMES.gold,
			view.gold,
			NAMES.gems,
			view.gems,
			"Cores",
			view.cores
		)
		local off = view.offline
		rewardsButton.Text = if off.minutes >= 1 then string.format("Rewards\n+%d %s", off.gold, NAMES.gold) else "Rewards"
	end
	local isOpen = panelOpen()
	for name, p in panels do
		p.Visible = isOpen and name == current
	end
	fightButton.Text = if inBattle then "Back to battle" else "Fight!"
	unitsBack.Text = if inBattle then "Back to battle" else "Back"
	summonBack.Text = unitsBack.Text
	if not isOpen then
		return
	end
	if current == "campaign" then
		drawCampaign()
	elseif current == "units" then
		drawUnits()
	elseif current == "summon" then
		drawSummon()
	end
end

battleGui:GetAttributeChangedSignal("Center"):Connect(redraw)

local busy = false
local function request(action: string, arg: any?): { [string]: any }?
	if busy then
		return nil
	end
	busy = true
	local ok, res = pcall(function()
		return hubRequest:InvokeServer(action, arg)
	end)
	busy = false
	if not ok or typeof(res) ~= "table" then
		showToast("Couldn't reach the server")
		return nil
	end
	if res.view then
		view = res.view
	end
	if not res.ok and res.message then
		showToast(res.message)
	end
	redraw()
	return res
end

-- Tabs open any time. The fight keeps going; tapping the open tab again goes back to it.
local function open(name: string)
	if panelOpen() then
		if inBattle and current == name then
			setCenter("battle")
		else
			current = name
			redraw()
		end
	else
		current = name
		setCenter("panel")
	end
end
local function goBack()
	if inBattle then
		setCenter("battle")
	else
		open("campaign")
	end
end

-- Team editing (D-064 saved team, D-065 auto-fill for the campaign)
local function placeSelected(row: string?)
	if not view or not selectedHero then
		return
	end
	local team = { Front = table.clone(view.team.Front), Back = table.clone(view.team.Back) }
	for _, r in { "Front", "Back" } do
		local i = table.find(team[r], selectedHero)
		if i then
			table.remove(team[r], i)
		end
	end
	if row then
		local limit = if row == "Front" then MAX_FRONT else MAX_BACK
		if #team[row] >= limit then
			showToast(string.format("The %s row holds %d heroes", string.lower(row), limit))
			return
		end
		if #team.Front + #team.Back >= view.slots then
			showToast(string.format("All %d team slots are full. Remove a hero first.", view.slots))
			return
		end
		table.insert(team[row], selectedHero)
	elseif #team.Front + #team.Back == 0 then
		showToast("Your team needs at least one hero")
		return
	end
	request("setTeam", team)
end

-- Buttons ------------------------------------------------------------------------------

campaignButton.Activated:Connect(function()
	open("campaign")
end)
summonButton.Activated:Connect(function()
	open("summon")
end)
editTeamButton.Activated:Connect(function()
	open("units")
end)
unitsBack.Activated:Connect(goBack)
summonBack.Activated:Connect(goBack)
fightButton.Activated:Connect(function()
	if inBattle then
		goBack()
	elseif view and #view.team.Front + #view.team.Back > 0 then
		lastResult = ""
		battleAction:FireServer("start", selectedStage)
	end
end)
autoFillButton.Activated:Connect(function()
	request("autoFill")
end)
levelButton.Activated:Connect(function()
	request("levelUp", selectedHero)
end)
starButton.Activated:Connect(function()
	request("starUp", selectedHero)
end)
resetButton.Activated:Connect(function()
	local res = request("reset", selectedHero)
	if res and res.ok and res.result then
		showToast(string.format("Got back %d %s", res.result.gold, NAMES.gold))
	end
end)
frontButton.Activated:Connect(function()
	placeSelected("Front")
end)
backButton.Activated:Connect(function()
	placeSelected("Back")
end)
removeButton.Activated:Connect(function()
	placeSelected(nil)
end)
summonOne.Activated:Connect(function()
	local res = request("summon", 1)
	if res and res.ok then
		summonResults = res.result
		redraw()
	end
end)
summonTen.Activated:Connect(function()
	local res = request("summon", 10)
	if res and res.ok then
		summonResults = res.result
		redraw()
	end
end)
rewardsButton.Activated:Connect(function()
	local res = request("claimOffline")
	if res and res.ok and res.result then
		showToast(string.format("Collected %d %s and %d XP (%d min away)", res.result.gold, NAMES.gold, res.result.xp, res.result.minutes))
	end
end)

-- The Units button lives in the battle screen's left column.
task.spawn(function()
	local unitsNav = battleGui:FindFirstChild("NavUnits", true)
	while not unitsNav do
		task.wait(0.5)
		unitsNav = battleGui:FindFirstChild("NavUnits", true)
	end
	(unitsNav :: TextButton).Activated:Connect(function()
		open("units")
	end)
end)

-- Battles ----------------------------------------------------------------------------

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "start" then
		inBattle = true
		local preview = gui:FindFirstChild("PyreShowcase")
		if preview then preview:Destroy() end
		setCenter("battle")
		redraw()
	elseif message.type == "end" then
		local r = message.rewards
		if message.result == "win" and r then
			local parts = { string.format("+%d %s", r.gold, NAMES.gold), string.format("+%d XP", r.xp) }
			if r.gems > 0 then
				table.insert(parts, string.format("+%d %s", r.gems, NAMES.gems))
			end
			if r.cores > 0 then
				table.insert(parts, string.format("+%d %s", r.cores, NAMES.cores))
			end
			lastResult = string.format("Victory on %s!  %s", Campaign[message.fight].name, table.concat(parts, "  "))
		elseif message.result == "quit" then
			lastResult = "You left the battle. No rewards this time."
		else
			lastResult = if message.hitLimit
				then "Defeat: the fight went too long. Try leveling up or changing your team."
				else "Defeat. Try leveling up, adding stars, or changing your team."
		end
		if panelOpen() then
			showToast(lastResult) -- the player is in a tab, so tell them there
		else
			task.wait(if message.result == "quit" then 0.4 else 1.6)
		end
		inBattle = false
		if not panelOpen() then
			current = "campaign"
			setCenter("panel")
		end
		while busy do
			task.wait()
		end
		local res = request("get")
		if res and view and message.firstClear then
			selectedStage = math.min(view.stage, #Campaign)
		end
		redraw()
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
applyTopbar()

-- First load, then a light refresh so offline rewards keep counting up.
task.spawn(function()
	while not view do
		request("get")
		if not view then
			task.wait(1)
		end
	end
	selectedStage = math.min(view.stage, #Campaign)
	redraw()
	while true do
		task.wait(60)
		if not inBattle then
			request("get")
		end
	end
end)
