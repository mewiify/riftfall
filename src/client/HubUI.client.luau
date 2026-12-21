--!strict
-- Hub screens around the battle screen (D-060: the battle screen is the hub):
-- currencies on top, Campaign / Summon / Rewards on the right, Modes / Units on the left.
-- The server owns all data; this script asks it for changes and redraws.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local visuals = require(script.Parent:WaitForChild("HeroArt"))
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
local Tower = require(Shared.Progression:WaitForChild("Tower"))
local DuoTower = require(Shared.Progression:WaitForChild("DuoTower"))
local BossChallenge = require(Shared.Progression:WaitForChild("BossChallenge"))
local Expeditions = require(Shared.Progression:WaitForChild("Expeditions"))
local Exp: { [string]: any } = {} -- the Expeditions tab's parts, kept in one table (this script is near Luau's 200-local limit)
Exp.joinedText = require(Shared.Progression:WaitForChild("Rules")).joinedText
local Featured = require(Shared.Progression:WaitForChild("Featured"))
Exp.seasonText = require(Shared.Progression:WaitForChild("SeasonClock")).text -- Update 1: tower season countdown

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
local selectedIndex: string? = nil -- the hero open in the Index
local lastResult = ""
local summonResults: { any } = {}
local selectedFloor = 1
local towerResult = ""
local editing = "team" -- which saved team the Units tab changes: "team" (campaign), "towerTeam", "bossTeam" or "duoTeam"
local TEAM_NAMES = { team = "Campaign", towerTeam = "Tower", bossTeam = "Boss", duoTeam = "Duo", winterTeam = "Event", weeklyTeam = "Weekly" }
local SET_TEAM = { team = "setTeam", towerTeam = "setTowerTeam", bossTeam = "setBossTeam", duoTeam = "setDuoTeam", winterTeam = "setWinterTeam", weeklyTeam = "setWeeklyTeam" }
-- Duo Tower: what the server last said about our pair, and the season leaderboard.
local duoState: { [string]: any } = { invites = {} }
local duoBoard: { [string]: any }? = nil
local duoResult = ""
local showBoard = false
local bossResult = ""
local replayOn = false

-- Helpers -------------------------------------------------------------------------

local function textBlock(props: { [string]: any }): TextLabel
	props.RichText = true
	props.TextWrapped = true
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Top
	props.Font = props.Font or Enum.Font.BuilderSans
	props.MaxText = props.MaxText or 18
	props.Outline = props.Outline == true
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
		if table.find(view[editing][row], id) then
			return row
		end
	end
	return nil
end

local function compact(n: number): string
	if n >= 1000000 then
		return string.format("%.1fM", math.floor(n / 100000) / 10)
	elseif n >= 10000 then
		return string.format("%.1fK", math.floor(n / 100) / 10)
	end
	return tostring(n)
end

local function rarityColor(id: string): Color3
	local def = HeroData[id]
	return if def then RARITY_COLORS[def.rarity] or COLORS.panelLight else COLORS.red
end

-- One card for a hero or enemy, used on every screen: portrait on a rarity color, name, one line below.
local function unitCard(id: string, footer: string, props: { [string]: any }): TextButton
	local def = (HeroData[id] or EnemyData[id]) :: any
	local selected = props.Selected == true
	props.Selected = nil
	local z = props.ZIndex or 7
	local card = make("TextButton", {
		Name = id,
		Text = "",
		AutoButtonColor = true,
		BackgroundColor3 = rarityColor(id):Lerp(COLORS.panel, 0.25),
	}, { corner(0.1), UIKit.outline(if selected then 5 else 3, if selected then COLORS.active else nil), UIKit.shade(0.5) })
	for k, v in props do
		card[k] = v
	end
	local portrait = make("Frame", {
		Position = UDim2.fromScale(0.06, 0.05),
		Size = UDim2.fromScale(0.88, 0.56),
		BackgroundTransparency = 1,
		ZIndex = z,
	})
	portrait.Parent = card
	if hasArt(id) then
		visuals[id].icon(portrait, 0, 1.06)
	else
		UIKit.token(def, { Size = UDim2.fromScale(0.86, 0.86) }).Parent = portrait
	end
	label({ Position = UDim2.fromScale(0.04, 0.6), Size = UDim2.fromScale(0.92, 0.19), Text = def.name, MaxText = 19, ZIndex = z + 1 }).Parent = card
	label({
		Position = UDim2.fromScale(0.04, 0.79),
		Size = UDim2.fromScale(0.92, 0.17),
		Text = footer,
		RichText = true,
		TextColor3 = COLORS.active,
		MaxText = 16,
		ZIndex = z + 1,
	}).Parent = card
	return card
end

local function heading(parent: Instance, text: string, position: UDim2, size: UDim2, color: Color3?): TextLabel
	local l = label({ Position = position, Size = size, Text = text, TextColor3 = color or COLORS.text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24, ZIndex = 6 })
	l.Parent = parent
	return l
end

-- Screen -------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "RiftfallHub",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 2,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

local hubArea = UIKit.stage(gui)

-- Currencies, with the player level and XP underneath
local currencyBar = make("Frame", { Position = UDim2.fromScale(0.76, 0.015), Size = UDim2.fromScale(0.23, 0.1), BackgroundTransparency = 1 })
currencyBar.Parent = hubArea
local amounts: { [string]: TextLabel } = {}
for i, name in { "Gold", "Gems", "Cores" } do
	local pill = make("Frame", {
		Position = UDim2.fromScale((i - 1) * 0.345 + 0.03, 0.02),
		Size = UDim2.fromScale(0.28, 0.46),
		BackgroundColor3 = COLORS.inset,
	}, { corner(0.4), UIKit.outline(2.5) })
	pill.Parent = currencyBar
	UIKit.icon(name, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.08, 0.5), Size = UDim2.fromScale(0.5, 1.3), ZIndex = 2 }).Parent = pill
	local amount = label({ Position = UDim2.fromScale(0.3, 0.08), Size = UDim2.fromScale(0.66, 0.84), Text = "...", MaxText = 22 })
	amount.Parent = pill
	amounts[name] = amount
end
local xpBack = make("Frame", { Position = UDim2.fromScale(0.03, 0.66), Size = UDim2.fromScale(0.97, 0.3), BackgroundColor3 = COLORS.inset }, { corner(0.4), UIKit.outline(2.5) })
xpBack.Parent = currencyBar
local xpFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.blue }, { corner(0.4), UIKit.shade(0.75) })
xpFill.Parent = xpBack
local levelLabel = label({ Position = UDim2.fromScale(0, -0.1), Size = UDim2.fromScale(1, 1.2), Text = "", MaxText = 18, ZIndex = 2 })
levelLabel.Parent = xpBack
UIKit.icon("XP", {Position = UDim2.fromScale(0.01,-0.08),Size = UDim2.fromScale(0.075,1.16),ZIndex = 3}).Parent = xpBack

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
	local width = hubArea.AbsoluteSize.X
	local edge = hubArea.AbsolutePosition.X - gui.AbsolutePosition.X -- Roblox measures from the screen's edge
	local free = GuiService.TopbarInset
	local right = if free.Width > 0 then math.min(width * 0.99, free.Max.X - 4 - edge) else width * 0.99
	currencyBar.Size = UDim2.new(0, math.max(0, right - width * 0.76), 0.1, 0)
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applyTopbar)
hubArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyTopbar)

-- Right column, under Events
local campaignButton = button({ Position = UDim2.fromScale(0.89, 0.32), Size = UDim2.fromScale(0.1, 0.11), Text = "Campaign", Icon = "Campaign" })
campaignButton.Parent = hubArea
local summonButton = button({ Position = UDim2.fromScale(0.89, 0.45), Size = UDim2.fromScale(0.1, 0.11), Text = "Summon", Icon = "Summon", BackgroundColor3 = COLORS.purple })
summonButton.Parent = hubArea
local rewardsButton = button({ Position = UDim2.fromScale(0.89, 0.58), Size = UDim2.fromScale(0.1, 0.11), Text = "Rewards", Icon = "Rewards", BackgroundColor3 = COLORS.pink, MaxText = 20 })
rewardsButton.Parent = hubArea
battleGui:GetAttributeChangedSignal("Tutorial"):Connect(function()
	for _, side in { campaignButton, summonButton, rewardsButton } do
		side.Visible = battleGui:GetAttribute("Tutorial") ~= true
	end
end)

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
	}, { corner(0.04), UIKit.outline(4), UIKit.shade(0.72) })
	f.Parent = hubArea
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
heading(campaignPanel, "Campaign", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.28, 0.09), COLORS.active)
local stageList = scroller(campaignPanel, UDim2.fromScale(0.02, 0.12), UDim2.fromScale(0.28, 0.85))
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = stageList
make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }).Parent = stageList

local resultLabel = textBlock({
	Position = UDim2.fromScale(0.6, 0.02),
	Size = UDim2.fromScale(0.38, 0.09),
	TextColor3 = COLORS.ready,
	Font = Enum.Font.BuilderSansExtraBold,
	TextXAlignment = Enum.TextXAlignment.Right,
	Outline = true,
	ZIndex = 6,
	Text = "",
})
resultLabel.Parent = campaignPanel
-- Reserve a narrow column for the outcome, leaving the original right edge intact.
local function displayResult(target: TextLabel, text: string)
	target.TextXAlignment = Enum.TextXAlignment.Left
	target.TextYAlignment = Enum.TextYAlignment.Center
	local badge = target:FindFirstChild("Outcome")
	if badge then badge:Destroy() end
	local tap = target:FindFirstChild("Stats")
	if tap then tap:Destroy() end
	target.Text = text
	if text == "" then return end
	local Results = require(script.Parent:WaitForChild("Results"))
	if Results.last and Results.last.text == text then -- the fight this line is about: tap for its stats
		target.Text = text .. "  (Tap for stats)"
		local stats = make("TextButton", { Name = "Stats", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 8 })
		stats.Activated:Connect(Results.reopen)
		stats.Parent = target
	end
	local key = target:GetAttribute("OutcomeIcon")
	if typeof(key) == "string" and UIKit.hasIcon(key) then
		local w = 0.04 / target.Size.X.Scale
		UIKit.icon(key, { Name = "Outcome", Position = UDim2.fromScale(-w, 0),
			Size = UDim2.fromScale(w * 0.94, 1), ZIndex = 7 }).Parent = target
	end
end
local stageTitle = heading(campaignPanel, "", UDim2.fromScale(0.33, 0.015), UDim2.fromScale(0.22, 0.085))
local function cardRow(y: number, parent: Instance?): Frame
	local row = make("Frame", { Position = UDim2.fromScale(0.33, y), Size = UDim2.fromScale(0.65, 0.235), BackgroundTransparency = 1, ZIndex = 6 }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0.015, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	row.Parent = parent or campaignPanel
	return row
end
heading(campaignPanel, "Enemies", UDim2.fromScale(0.33, 0.1), UDim2.fromScale(0.3, 0.065), Color3.fromRGB(255, 132, 132))
local enemyRow = cardRow(0.17)
local teamTitle = heading(campaignPanel, "Your team", UDim2.fromScale(0.33, 0.4), UDim2.fromScale(0.4, 0.07), Color3.fromRGB(150, 232, 120))
local teamRow = cardRow(0.47)
local rewardRow = make("Frame", { Position = UDim2.fromScale(0.33, 0.72), Size = UDim2.fromScale(0.65, 0.065), BackgroundTransparency = 1, ZIndex = 6 }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0.015, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
})
rewardRow.Parent = campaignPanel
local function rewardChip(order: number, icon: string?, text: string, row: Frame?)
	local chip = make("Frame", { Size = UDim2.fromScale(if icon then 0.17 else 0.15, 1), BackgroundColor3 = COLORS.inset, LayoutOrder = order, ZIndex = 6 }, { corner(0.35), UIKit.outline(2) })
	if icon then
		UIKit.icon(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.16, 0.5), Size = UDim2.fromScale(0.3, 0.95), ZIndex = 7 }).Parent = chip
	end
	label({ Position = UDim2.fromScale(if icon then 0.32 else 0.06, 0.08), Size = UDim2.fromScale(if icon then 0.62 else 0.88, 0.84), Text = text, MaxText = 17, ZIndex = 7 }).Parent = chip
	chip.Parent = row or rewardRow
end
local editTeamButton = button({ Position = UDim2.fromScale(0.33, 0.8), Size = UDim2.fromScale(0.25, 0.15), Text = "Edit team", Icon = "EditTeam", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
editTeamButton.Parent = campaignPanel
local fightButton = button({
	Position = UDim2.fromScale(0.68, 0.8),
	Size = UDim2.fromScale(0.3, 0.15),
	Text = "Fight!",
	Icon = "Attack",
	BackgroundColor3 = COLORS.yellow,
	MaxText = 28,
	ZIndex = 6,
})
fightButton.Parent = campaignPanel

-- Let artists review the animations in Studio even on a fresh test profile.
if game:GetService("RunService"):IsStudio() then
	editTeamButton.Size = UDim2.fromScale(.125,.15)
	fightButton.Position = UDim2.fromScale(.852,.8)
	fightButton.Size = UDim2.fromScale(.128,.15)
	local colors = {Color3.fromRGB(104,43,51), Color3.fromRGB(62,91,48), Color3.fromRGB(36,84,105), Color3.fromRGB(149,72,34), Color3.fromRGB(87,69,118), Color3.fromRGB(61,101,68), Color3.fromRGB(126,57,42), Color3.fromRGB(49,81,130), Color3.fromRGB(69,67,112), Color3.fromRGB(106,58,119), Color3.fromRGB(51,91,151), Color3.fromRGB(141,54,76), Color3.fromRGB(148,88,25), Color3.fromRGB(151,60,55), Color3.fromRGB(63,65,159), Color3.fromRGB(105,52,127), Color3.fromRGB(128,33,77)}
	for i,id in {"Pyre","Tracker","Warden","Stoker","Guard","Herbalist","Brawler","Skater","Sniper","Alchemist","FrostKnight","Acrobat","Beekeeper","Drummer","StormCaller","Riftwalker","Duelist","Brewer","Falconer","Lancer","Bellringer","Lamplighter","Puppeteer","Timekeeper"} do
		if hasArt(id) then
			local preview = button({
				Name = "Preview"..id, Text = if id=="FrostKnight" then "Frost Knight" elseif id=="StormCaller" then "Storm Caller" else id, ZIndex = 6, MaxText = 17,
				Position = UDim2.fromScale(.46+((i-1)%6)*.065,.788+math.floor((i-1)/6)*.05), Size = UDim2.fromScale(.062,.047),
				BackgroundColor3 = colors[i] or colors[i-17],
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

local redraw: () -> ()

local function drawEnemies(row: Frame, stage: any)
	clear(row)
	local count = 0
	for _, side in { "Front", "Mid", "Back" } do
		count += #(stage.enemies[side] or {})
	end
	-- Five fit at full size. Duo Tower's bigger groups wrap into two rows of five, so names stay
	-- readable on phones.
	local twoRows = count > 5
	local layout = row:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.Wraps = twoRows
	end
	local width = 0.185
	local order = 0
	for _, side in { "Front", "Mid", "Back" } do
		for _, id in stage.enemies[side] or {} do
			order += 1
			-- Duo Tower's higher floors also field rival heroes, scaled by heroMult.
			local def = EnemyData[id] or HeroData[id]
			local hero = EnemyData[id] == nil
			local hpScale = if hero then stage.heroMult or 1 else stage.hpScale or stage.scale
			local atkScale = if hero then stage.heroMult or 1 else stage.scale
			local footer = string.format("%d HP  %d ATK", math.floor(def.hp * hpScale), math.floor(def.atk * atkScale))
			unitCard(id, footer, { Size = UDim2.fromScale(width, if twoRows then 0.48 else 1), LayoutOrder = order, AutoButtonColor = false, ZIndex = 7 }).Parent = row
		end
	end
end

-- which = "team", "towerTeam" or "bossTeam". Tapping a card opens that hero in the Units tab.
local function drawTeam(row: Frame, title: TextLabel, which: string)
	clear(row)
	local data = view :: { [string]: any }
	local team = data[which]
	title.Text = string.format("Your team  %d/%d", #team.Front + #team.Back, data.slots)
	local order = 0
	for _, side in { "Front", "Back" } do
		for _, id in team[side] do
			order += 1
			local h = heroView(id)
			local card = unitCard(id, string.format("Lv %d  %s", if h then h.level else 1, side), { Size = UDim2.fromScale(0.185, 1), LayoutOrder = order, ZIndex = 7 })
			card.Parent = row
			card.Activated:Connect(function()
				selectedHero = id
				editing = which
				current = "units"
				redraw()
			end)
		end
	end
end

-- Picks the newest stage and brings it into view in the list.
local function selectNewestStage()
	selectedStage = math.min((view :: any).stage, #Campaign)
	task.delay(0.1, function()
		stageList.CanvasPosition = Vector2.new(0, math.max(0, selectedStage - 2) * 50)
	end)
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
			Size = UDim2.new(1, -14, 0, 42),
			Text = stage.name,
			Icon = if cleared then "Confirm" elseif unlocked then "Stage" else "Lock",
			IconSide = "Left",
			BackgroundColor3 = if i == selectedStage then COLORS.yellow elseif cleared then COLORS.green elseif unlocked then COLORS.blue else COLORS.cooling,
			TextColor3 = if unlocked then COLORS.text else COLORS.muted,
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

	if view.campaignDone then
		label({ Size = UDim2.new(1, -14, 0, 42), Text = "More chapters coming soon", TextColor3 = COLORS.muted, LayoutOrder = #Campaign + 1, ZIndex = 7, MaxText = 16 }).Parent = stageList
	end

	local stage = Campaign[selectedStage]
	local r = stage.rewards
	local firstTime = selectedStage == view.stage and not view.campaignDone
	stageTitle.Text = require(Shared.Progression:WaitForChild("Story")).stageTitle(selectedStage)
	clear(rewardRow)
	drawEnemies(enemyRow, stage)
	drawTeam(teamRow, teamTitle, "team")
	rewardChip(1, "Gold", tostring(r.gold + (if firstTime then r.firstGold or 0 else 0)))
	rewardChip(2, "XP", string.format("%d XP", r.xp))
	if r.cores > 0 then
		rewardChip(3, "Cores", tostring(r.cores))
	end
	if firstTime then
		rewardChip(4, "Gems", string.format("%d first", r.gems))
	else
		rewardChip(4, "Gems", tostring(Config.ReplayGems))
	end
	displayResult(resultLabel, lastResult)
end

-- Modes panel --------------------------------------------------------------------------

local modesPanel = panel()
heading(modesPanel, "Modes", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.4, 0.09), COLORS.active)
local modesBack = button({ Position = UDim2.fromScale(0.81, 0.02), Size = UDim2.fromScale(0.17, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
modesBack.Parent = modesPanel
local function modeCard(slot: number, name: string, about: string, color: Color3, icon: string): (TextButton, TextLabel)
	local card = make("TextButton", {
		Name = "Mode" .. slot,
		Text = "",
		Position = UDim2.fromScale(0.02 + (slot - 1) * 0.245, 0.14),
		Size = UDim2.fromScale(0.235, 0.82),
		BackgroundColor3 = color,
		ZIndex = 6,
	}, { corner(0.06), UIKit.outline(3), UIKit.shade(0.5) })
	UIKit.icon(icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.6, 0.36), ZIndex = 7 }).Parent = card
	label({ Position = UDim2.fromScale(0.05, 0.44), Size = UDim2.fromScale(0.9, 0.13), Text = name, MaxText = 32, ZIndex = 7 }).Parent = card
	label({ Position = UDim2.fromScale(0.07, 0.58), Size = UDim2.fromScale(0.86, 0.2), Text = about, TextWrapped = true, MaxText = 19, ZIndex = 7 }).Parent = card
	local status = label({ Position = UDim2.fromScale(0.1, 0.82), Size = UDim2.fromScale(0.8, 0.12), BackgroundTransparency = 0, BackgroundColor3 = COLORS.inset, Text = "", TextColor3 = COLORS.active, MaxText = 20, ZIndex = 7 })
	corner(0.3).Parent = status
	UIKit.outline(2).Parent = status
	status.Parent = card
	card.Parent = modesPanel
	return card, status
end
local towerCard, towerStatus = modeCard(1, "Tower", "Climb as high as you can. Every floor gets harder.", COLORS.blue, "Tower")
local bossCard, bossStatus = modeCard(3, "Boss Challenge", "A very hard boss that can drop Timekeeper shards.", COLORS.red, "BossChallenge")
local duoCard, duoStatus = modeCard(2, "Duo Tower", "Climb with a friend, ten heroes together.", COLORS.cooling, "DuoTower")
Exp.card, Exp.status = modeCard(4, "Expeditions", "Send heroes on timed missions for rewards.", COLORS.green, "Rewards")
Exp.lockText = string.format("Clear stage %s", Campaign[Expeditions.UNLOCK_STAGE].name)
local towerLockText = string.format("Clear stage %s", Campaign[Tower.UNLOCK_STAGE].name)
local bossLockText = "Clear stage 2-10"

local function drawModes()
	if not view then
		return
	end
	towerCard.BackgroundColor3 = if view.towerOpen then COLORS.blue else COLORS.cooling
	towerStatus.Text = if view.towerOpen then string.format("Best floor: %d", view.towerBest) else towerLockText
	bossCard.BackgroundColor3 = if view.bossOpen then COLORS.red else COLORS.cooling
	bossStatus.Text = if view.bossOpen then string.format("Shards: %d/%d", view.shards, BossChallenge.SHARDS_NEEDED) else bossLockText
	duoCard.BackgroundColor3 = if view.duoOpen then COLORS.purple else COLORS.cooling
	duoStatus.Text = if view.duoOpen then string.format("Season floor: %d", view.duoSeasonBest or 0) else towerLockText
	Exp.card.BackgroundColor3 = if view.expeditionsOpen then COLORS.green else COLORS.cooling
	Exp.status.Text = if view.expeditionsOpen then string.format("Away: %d", #view.expeditions.away) else Exp.lockText
end

-- Tower panel --------------------------------------------------------------------------

local towerPanel = panel()
heading(towerPanel, "Tower", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.13, 0.09), COLORS.active)
local bestLabel = label({ Position = UDim2.fromScale(0.15, 0.03), Size = UDim2.fromScale(0.15, 0.07), Text = "", TextXAlignment = Enum.TextXAlignment.Right, MaxText = 20, ZIndex = 6 })
bestLabel.Parent = towerPanel
local floorList = scroller(towerPanel, UDim2.fromScale(0.02, 0.12), UDim2.fromScale(0.28, 0.85))
-- Update 1: when the season resets. Hidden in preseason, when the floor list takes the space back. Mint, like the Modes cards.
Exp.towerClock = label({ Position = UDim2.fromScale(0.02, 0.11), Size = UDim2.fromScale(0.28, 0.055), Text = "", TextColor3 = Color3.fromHex("92FFF1"), TextXAlignment = Enum.TextXAlignment.Left, MaxText = 17, Visible = false, ZIndex = 6 })
Exp.towerClock.Name = "SeasonClock"
Exp.towerClock.Parent = towerPanel
function Exp.tickTowerClock()
	local text = Exp.seasonText(workspace:GetServerTimeNow())
	Exp.towerClock.Visible = text ~= nil
	Exp.towerClock.Text = text or ""
	floorList.Position = UDim2.fromScale(0.02, if text then 0.175 else 0.12)
	floorList.Size = UDim2.fromScale(0.28, if text then 0.795 else 0.85)
end
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = floorList
make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }).Parent = floorList
local floorTitle = heading(towerPanel, "", UDim2.fromScale(0.33, 0.015), UDim2.fromScale(0.18, 0.085))
local towerBack = button({ Position = UDim2.fromScale(0.85, 0.02), Size = UDim2.fromScale(0.13, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
towerBack.Parent = towerPanel
local towerResultLabel = label({ Position = UDim2.fromScale(0.55, 0.02), Size = UDim2.fromScale(0.29, 0.08), Text = "", TextColor3 = COLORS.ready, TextWrapped = true, MaxText = 17, ZIndex = 6 })
towerResultLabel.Parent = towerPanel
heading(towerPanel, "Enemies", UDim2.fromScale(0.33, 0.1), UDim2.fromScale(0.13, 0.065), Color3.fromRGB(255, 132, 132))
-- The floor's rule sits beside the enemies so it is read before the fight.
local ruleLabel = textBlock({
	Position = UDim2.fromScale(0.47, 0.108),
	Size = UDim2.fromScale(0.51, 0.055),
	BackgroundTransparency = 0,
	BackgroundColor3 = COLORS.purple:Lerp(COLORS.inset, 0.35),
	Font = Enum.Font.BuilderSansMedium,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	MaxText = 17,
	ZIndex = 7,
	Text = "",
})
corner(0.3).Parent = ruleLabel
ruleLabel.Parent = towerPanel
Keywords.attach(ruleLabel)
local floorEnemyRow = cardRow(0.17, towerPanel)
local towerTeamTitle = heading(towerPanel, "Your team", UDim2.fromScale(0.33, 0.4), UDim2.fromScale(0.22, 0.07), Color3.fromRGB(150, 232, 120))
-- Says why the team cannot fight on this floor.
local teamProblemLabel = label({ Position = UDim2.fromScale(0.56, 0.41), Size = UDim2.fromScale(0.42, 0.055), Text = "", TextColor3 = Color3.fromRGB(255, 132, 132), TextXAlignment = Enum.TextXAlignment.Right, MaxText = 17, ZIndex = 7 })
teamProblemLabel.Parent = towerPanel
local towerTeamRow = cardRow(0.47, towerPanel)
local floorRewardRow = rewardRow:Clone()
floorRewardRow.Parent = towerPanel
local towerTeamButton = button({ Position = UDim2.fromScale(0.33, 0.8), Size = UDim2.fromScale(0.25, 0.15), Text = "Edit team", Icon = "EditTeam", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
towerTeamButton.Parent = towerPanel
local climbButton = button({ Position = UDim2.fromScale(0.62, 0.8), Size = UDim2.fromScale(0.36, 0.15), Text = "Climb!", Icon = "Attack", BackgroundColor3 = COLORS.yellow, MaxText = 28, ZIndex = 6 })
climbButton.Parent = towerPanel

local FLOORS_BELOW, FLOORS_AHEAD = 2, 10
local function drawTower()
	if not view then
		return
	end
	local nextFloor = view.towerBest + 1
	bestLabel.Text = "Best: " .. view.towerBest
	Exp.tickTowerClock()
	clear(floorList)
	for n = math.max(1, nextFloor - FLOORS_BELOW), nextFloor + FLOORS_AHEAD do
		local f = Tower.floor(n)
		local cleared = n < nextFloor
		local b = button({
			Size = UDim2.new(1, -14, 0, 42),
			Text = f.name .. (if cleared then "" elseif f.boss then "  Boss" elseif f.rules[1] then "  " .. f.rules[1].name else ""),
			Icon = if n > nextFloor then "Lock" elseif cleared then "Confirm" elseif f.boss then "BossChallenge" else "Floor",
			IconSide = "Left",
			BackgroundColor3 = if n == selectedFloor then COLORS.yellow elseif cleared then COLORS.green elseif n == nextFloor then COLORS.blue elseif f.boss then COLORS.red:Lerp(COLORS.cooling, 0.55) elseif f.rules[1] then COLORS.purple:Lerp(COLORS.cooling, 0.55) else COLORS.cooling,
			TextColor3 = if n <= nextFloor or n == selectedFloor then COLORS.text else COLORS.muted,
			LayoutOrder = n,
			ZIndex = 7,
			MaxText = 18,
		})
		b.Parent = floorList
		b.Activated:Connect(function()
			selectedFloor = n
			drawTower()
		end)
	end

	local f = Tower.floor(selectedFloor)
	floorTitle.Text = f.name
	displayResult(towerResultLabel, towerResult)
	for _, child in ruleLabel:GetChildren() do
		if child.Name == "RuleIcon" then child:Destroy() end
	end
	local ruleLines = {}
	-- A one-line counter hint under the rules (Earl, 2026-12-18), e.g. "Burn won't work here."
	local hint = Tower.hint(f)
	local lineCount = #f.rules + (if hint then 1 else 0)
	for ruleIndex, rule in f.rules do
		UIKit.icon(rule.id, { Name = "RuleIcon", Position = UDim2.fromScale(-0.082, (ruleIndex-1)/lineCount),
			Size = UDim2.fromScale(0.076, 1/lineCount), ZIndex = 8 }).Parent = ruleLabel
		table.insert(ruleLines, string.format("<b>%s:</b> %s", rule.name, Keywords.mark(rule.text)))
	end
	if hint then
		table.insert(ruleLines, string.format('<font color="#FFE08A"><i>Tip: %s</i></font>', hint))
	end
	ruleLabel.Visible = #ruleLines > 0
	ruleLabel.Text = table.concat(ruleLines, "\n")
	-- Each extra line (a second rule, the tip) needs room, so the enemy cards make room.
	local extra = 0.05 * math.max(0, #ruleLines - 1)
	ruleLabel.Size = UDim2.fromScale(0.51, 0.055 + extra)
	floorEnemyRow.Position = UDim2.fromScale(0.33, 0.17 + extra)
	floorEnemyRow.Size = UDim2.fromScale(0.65, 0.235 - extra)
	drawEnemies(floorEnemyRow, f)
	drawTeam(towerTeamRow, towerTeamTitle, "towerTeam")
	clear(floorRewardRow)
	if selectedFloor < nextFloor then
		rewardChip(1, "Confirm", "Collected", floorRewardRow)
	else
		rewardChip(1, "Gold", compact(f.rewards.gold), floorRewardRow)
		if f.rewards.gems > 0 then
			rewardChip(2, "Gems", tostring(f.rewards.gems), floorRewardRow)
		end
		if f.rewards.cores > 0 then
			rewardChip(3, "Cores", tostring(f.rewards.cores), floorRewardRow)
		end
	end
	local problem = if selectedFloor == nextFloor then Tower.teamProblem(f, view.towerTeam) else nil
	teamProblemLabel.Text = problem or ""
	local ready = inBattle or (selectedFloor == nextFloor and not problem)
	climbButton.Text = if inBattle then "Back to battle" elseif problem then "Change your team" elseif ready then "Climb!" else "Go to floor " .. nextFloor
	climbButton.BackgroundColor3 = if ready then COLORS.yellow else COLORS.panelLight
end

-- Boss panel ---------------------------------------------------------------------------

local bossPanel = panel()
heading(bossPanel, "Boss Challenge", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.28, 0.09), COLORS.active)
local bossBack = button({ Position = UDim2.fromScale(0.85, 0.02), Size = UDim2.fromScale(0.13, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
bossBack.Parent = bossPanel
local bossResultLabel = label({ Position = UDim2.fromScale(0.37, 0.02), Size = UDim2.fromScale(0.46, 0.08), Text = "", TextColor3 = COLORS.ready, TextWrapped = true, MaxText = 17, ZIndex = 6 })
bossResultLabel.Parent = bossPanel
local clockBoss = EnemyData[BossChallenge.ENEMY]
unitCard(BossChallenge.ENEMY, string.format("%d HP  %d ATK", clockBoss.hp, clockBoss.atk), {
	Position = UDim2.fromScale(0.06, 0.13),
	Size = UDim2.fromScale(0.2, 0.4),
	AutoButtonColor = false,
	ZIndex = 7,
}).Parent = bossPanel
local bossText = textBlock({
	Position = UDim2.fromScale(0.02, 0.56),
	Size = UDim2.fromScale(0.28, 0.41),
	MaxText = 17,
	ZIndex = 6,
	Text = string.format(
		"<b>Passive:</b> %s\n\n<b>%s:</b> %s",
		Keywords.mark(clockBoss.passive.text),
		clockBoss.abilities[1].name,
		Keywords.mark(clockBoss.abilities[1].text)
	),
})
bossText.Parent = bossPanel
Keywords.attach(bossText)
-- Shard progress
local shardHero = HeroData[BossChallenge.SHARD_HERO]
local shardBox = make("Frame", { Position = UDim2.fromScale(0.33, 0.13), Size = UDim2.fromScale(0.65, 0.25), BackgroundColor3 = rarityColor(BossChallenge.SHARD_HERO):Lerp(COLORS.panel, 0.4), ZIndex = 6 }, { corner(0.1), UIKit.outline(3), UIKit.shade(0.6) })
shardBox.Parent = bossPanel
local shardIcon = make("Frame", { Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.16, 0.8), BackgroundTransparency = 1, ZIndex = 7 })
shardIcon.Parent = shardBox
if UIKit.hasIcon("TimekeeperShard") then
	UIKit.icon("TimekeeperShard", {Size = UDim2.fromScale(1,1), ZIndex = 8}).Parent = shardIcon
elseif hasArt(BossChallenge.SHARD_HERO) then
	visuals[BossChallenge.SHARD_HERO].icon(shardIcon, 0, 1.06)
else
	UIKit.token(shardHero, { Size = UDim2.fromScale(0.95, 0.95) }).Parent = shardIcon
end
local shardTitle = label({ Position = UDim2.fromScale(0.2, 0.08), Size = UDim2.fromScale(0.77, 0.26), Text = "", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24, ZIndex = 7 })
shardTitle.Parent = shardBox
local shardPips = {}
for i = 1, BossChallenge.SHARDS_NEEDED do
	local pip = make("Frame", {
		Position = UDim2.fromScale(0.2 + (i - 1) * 0.77 / BossChallenge.SHARDS_NEEDED, 0.4),
		Size = UDim2.fromScale(0.77 / BossChallenge.SHARDS_NEEDED - 0.015, 0.2),
		BackgroundColor3 = COLORS.inset,
		ZIndex = 7,
	}, { corner(0.4), UIKit.outline(2) })
	pip.Parent = shardBox
	shardPips[i] = pip
end
label({
	Position = UDim2.fromScale(0.2, 0.67),
	Size = UDim2.fromScale(0.77, 0.24),
	Text = string.format("%s%% chance of 1 shard per win. No daily limit.", tostring(BossChallenge.SHARD_CHANCE)),
	TextXAlignment = Enum.TextXAlignment.Left,
	MaxText = 18,
	ZIndex = 7,
}).Parent = shardBox
local bossTeamTitle = heading(bossPanel, "Your team", UDim2.fromScale(0.33, 0.4), UDim2.fromScale(0.4, 0.07), Color3.fromRGB(150, 232, 120))
local bossTeamRow = cardRow(0.47, bossPanel)
local bossRewardRow = rewardRow:Clone()
bossRewardRow.Parent = bossPanel
local bossTeamButton = button({ Position = UDim2.fromScale(0.33, 0.8), Size = UDim2.fromScale(0.17, 0.15), Text = "Edit team", Icon = "EditTeam", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
bossTeamButton.Parent = bossPanel
local replayButton = button({ Position = UDim2.fromScale(0.515, 0.8), Size = UDim2.fromScale(0.2, 0.15), Text = "", Icon = "Replay", ZIndex = 6 })
replayButton.Parent = bossPanel
local bossFight = button({ Position = UDim2.fromScale(0.73, 0.8), Size = UDim2.fromScale(0.25, 0.15), Text = "Fight!", Icon = "Attack", BackgroundColor3 = COLORS.yellow, MaxText = 28, ZIndex = 6 })
bossFight.Parent = bossPanel

local function drawBoss()
	if not view then
		return
	end
	displayResult(bossResultLabel, bossResult)
	shardTitle.Text = string.format("%s shards  %d/%d", shardHero.name, view.shards, BossChallenge.SHARDS_NEEDED)
	for i, pip in shardPips do
		pip.BackgroundColor3 = if i <= view.shards then COLORS.active else COLORS.inset
	end
	drawTeam(bossTeamRow, bossTeamTitle, "bossTeam")
	clear(bossRewardRow)
	local first = view.bossWins == 0
	local pay = if first then BossChallenge.FIRST_WIN else BossChallenge.REWARDS
	rewardChip(1, "Gold", tostring(pay.gold), bossRewardRow)
	rewardChip(2, "XP", pay.xp .. " XP", bossRewardRow)
	if first then
		rewardChip(3, "Cores", pay.cores .. " first", bossRewardRow)
		rewardChip(4, "Gems", pay.gems .. " first", bossRewardRow)
	end
	replayButton.Text = if replayOn then "Replay: ON" else "Replay: OFF"
	replayButton.BackgroundColor3 = if replayOn then COLORS.green else COLORS.panelLight
	bossFight.Text = if inBattle then "Back to battle" else "Fight!"
end

-- Duo Tower panel ----------------------------------------------------------------------
-- Left: invites and the players in this server (D-070). Right: the pair's next floor and our own
-- half of the team. The one who sent the invite starts each fight.

local duoPanel = panel()
heading(duoPanel, "Duo Tower", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.15, 0.09), COLORS.active)
local duoBest = label({ Position = UDim2.fromScale(0.19, 0.03), Size = UDim2.fromScale(0.11, 0.07), Text = "", TextXAlignment = Enum.TextXAlignment.Right, MaxText = 20, ZIndex = 6 })
duoBest.Parent = duoPanel
local duoBack = button({ Position = UDim2.fromScale(0.85, 0.02), Size = UDim2.fromScale(0.13, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
duoBack.Parent = duoPanel
local duoResultLabel = label({ Position = UDim2.fromScale(0.56, 0.02), Size = UDim2.fromScale(0.28, 0.08), Text = "", TextColor3 = COLORS.ready, TextWrapped = true, MaxText = 17, ZIndex = 6 })
duoResultLabel.Parent = duoPanel
local partnerLabel = label({ Position = UDim2.fromScale(0.02, 0.12), Size = UDim2.fromScale(0.28, 0.07), Text = "", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 20, ZIndex = 6 })
partnerLabel.Parent = duoPanel
local playerList = scroller(duoPanel, UDim2.fromScale(0.02, 0.2), UDim2.fromScale(0.28, 0.62))
-- Update 1: when the season resets, as on the Tower page. In preseason it hides and the partner line and
-- player list move back up.
Exp.duoClock = label({ Position = UDim2.fromScale(0.02, 0.11), Size = UDim2.fromScale(0.28, 0.055), Text = "", TextColor3 = Color3.fromHex("92FFF1"), TextXAlignment = Enum.TextXAlignment.Left, MaxText = 17, Visible = false, ZIndex = 6 })
Exp.duoClock.Name = "SeasonClock"
Exp.duoClock.Parent = duoPanel
function Exp.tickDuoClock()
	local text = Exp.seasonText(workspace:GetServerTimeNow())
	Exp.duoClock.Visible = text ~= nil
	Exp.duoClock.Text = text or ""
	partnerLabel.Position = UDim2.fromScale(0.02, if text then 0.165 else 0.12)
	partnerLabel.Size = UDim2.fromScale(0.28, if text then 0.06 else 0.07)
	playerList.Position = UDim2.fromScale(0.02, if text then 0.23 else 0.2)
	playerList.Size = UDim2.fromScale(0.28, if text then 0.59 else 0.62)
end
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = playerList
make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }).Parent = playerList
local leaveButton = button({ Position = UDim2.fromScale(0.02, 0.84), Size = UDim2.fromScale(0.13, 0.12), Text = "Leave Duo", Icon = "Back", BackgroundColor3 = COLORS.red, ZIndex = 6 })
leaveButton.Parent = duoPanel
local boardButton = button({ Position = UDim2.fromScale(0.165, 0.84), Size = UDim2.fromScale(0.135, 0.12), Text = "Leaderboard", Icon = "Index", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
boardButton.Parent = duoPanel
local duoFloorTitle = heading(duoPanel, "", UDim2.fromScale(0.33, 0.015), UDim2.fromScale(0.18, 0.085))
heading(duoPanel, "Enemies", UDim2.fromScale(0.33, 0.1), UDim2.fromScale(0.13, 0.065), Color3.fromRGB(255, 132, 132))
local duoRuleLabel = textBlock({
	Position = UDim2.fromScale(0.47, 0.108),
	Size = UDim2.fromScale(0.51, 0.055),
	BackgroundTransparency = 0,
	BackgroundColor3 = COLORS.purple:Lerp(COLORS.inset, 0.35),
	Font = Enum.Font.BuilderSansMedium,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	MaxText = 17,
	ZIndex = 7,
	Text = "",
})
corner(0.3).Parent = duoRuleLabel
duoRuleLabel.Parent = duoPanel
Keywords.attach(duoRuleLabel)
local duoEnemyRow = cardRow(0.17, duoPanel)
local duoTeamTitle = heading(duoPanel, "Your team", UDim2.fromScale(0.33, 0.4), UDim2.fromScale(0.22, 0.07), Color3.fromRGB(150, 232, 120))
local duoProblemLabel = label({ Position = UDim2.fromScale(0.56, 0.41), Size = UDim2.fromScale(0.42, 0.055), Text = "", TextColor3 = Color3.fromRGB(255, 132, 132), TextXAlignment = Enum.TextXAlignment.Right, MaxText = 17, ZIndex = 7 })
duoProblemLabel.Parent = duoPanel
local duoTeamRow = cardRow(0.47, duoPanel)
local duoRewardRow = rewardRow:Clone()
duoRewardRow.Parent = duoPanel
local duoTeamButton = button({ Position = UDim2.fromScale(0.33, 0.8), Size = UDim2.fromScale(0.25, 0.15), Text = "Edit team", Icon = "EditTeam", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
duoTeamButton.Parent = duoPanel
local duoClimb = button({ Position = UDim2.fromScale(0.62, 0.8), Size = UDim2.fromScale(0.36, 0.15), Text = "Climb together!", Icon = "Attack", BackgroundColor3 = COLORS.yellow, MaxText = 28, ZIndex = 6 })
duoClimb.Parent = duoPanel

-- The season leaderboard covers the right side when open.
local boardFrame = make("Frame", { Position = UDim2.fromScale(0.32, 0.175), Size = UDim2.fromScale(0.66, 0.795), BackgroundColor3 = COLORS.inset, Visible = false, ZIndex = 9 }, { corner(0.04), UIKit.outline(3) })
boardFrame.Parent = duoPanel
local boardTitle = label({ Position = UDim2.fromScale(0.03, 0.02), Size = UDim2.fromScale(0.7, 0.1), Text = "", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24, ZIndex = 10 })
boardTitle.Parent = boardFrame
-- One row per player (Earl, 2026-12-17): their best floor and the partner they climbed it with.
local boardList = scroller(boardFrame, UDim2.fromScale(0.03, 0.14), UDim2.fromScale(0.94, 0.72))
boardList.ZIndex = 10
make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = boardList
local capsuleNote = label({ Position = UDim2.fromScale(0.03, 0.88), Size = UDim2.fromScale(0.94, 0.09), Text = "", TextColor3 = COLORS.active, MaxText = 18, ZIndex = 10 })
capsuleNote.Parent = boardFrame

local friends: { [number]: boolean } = {} -- answers so far; asking Roblox takes a moment
local DUO_ROW = 84 -- the hub is drawn at about a third of this on a phone, so rows must stay tappable
local function duoNextFloor(): number
	return duoState.floor or (((view :: any).duoSeasonBest or 0) + 1)
end

local drawDuo: () -> ()

-- Drawing must not wait halfway, or two draws mix and players show up twice. So this answers with
-- what is known now, and draws again once Roblox says they are a friend.
local function isFriend(userId: number): boolean
	if friends[userId] == nil then
		friends[userId] = false
		task.spawn(function()
			local ok, friend = pcall(function()
				return player:IsFriendsWithAsync(userId)
			end)
			if not ok then
				friends[userId] = nil -- ask again on the next draw
			elseif friend then
				friends[userId] = true
				if current == "duo" and panelOpen() then
					drawDuo()
				end
			end
		end)
	end
	return friends[userId] == true
end

function drawDuo()
	if not view then
		return
	end
	local partner = duoState.partner
	duoBest.Text = "Season: " .. (view.duoSeasonBest or 0)
	Exp.tickDuoClock()
	displayResult(duoResultLabel, duoResult)
	local locked = duoState.locked -- confirmed partners stay together for the season
	partnerLabel.Text = if partner then "Partner: " .. partner
		elseif locked then "Locked with " .. locked
		else "Invite a partner"
	partnerLabel.TextColor3 = if partner then COLORS.ready else COLORS.text
	leaveButton.Visible = partner ~= nil
	clear(playerList)
	local order = 0
	-- Invites waiting for an answer come first.
	for _, invite in duoState.invites or {} do
		order += 1
		local row = make("Frame", { Size = UDim2.new(1, -14, 0, DUO_ROW), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 7 })
		row.Parent = playerList
		label({ Size = UDim2.fromScale(0.5, 1), Text = invite.name .. " invites you" .. (if locked then "" else "\n(partners for the whole season)"), TextXAlignment = Enum.TextXAlignment.Left, MaxText = 28, ZIndex = 7 }).Parent = row
		local yes = button({ Position = UDim2.fromScale(0.52, 0), Size = UDim2.fromScale(0.23, 1), Text = "Join", BackgroundColor3 = COLORS.green, ZIndex = 7, MaxText = 28 })
		yes.Parent = row
		local no = button({ Position = UDim2.fromScale(0.77, 0), Size = UDim2.fromScale(0.23, 1), Text = "No", BackgroundColor3 = COLORS.red, ZIndex = 7, MaxText = 28 })
		no.Parent = row
		yes.Activated:Connect(function()
			battleAction:FireServer("duoAnswer", { userId = invite.userId, accept = true })
		end)
		no.Activated:Connect(function()
			battleAction:FireServer("duoAnswer", { userId = invite.userId, accept = false })
		end)
	end
	-- Find a partner from any server (Earl, 2026-12-18). Not while paired or locked with someone.
	if not partner and not duoState.lockedId then
		local queued = duoState.queued == true
		local find = button({
			Size = UDim2.new(1, -14, 0, DUO_ROW),
			Text = if queued then "Searching...  tap to stop" else "Find a partner (any server)",
			Icon = if queued then "Back" else "Index",
			BackgroundColor3 = if queued then COLORS.cooling else COLORS.yellow,
			LayoutOrder = -1000,
			ZIndex = 7,
			MaxText = 28,
		})
		find.Parent = playerList
		find.Activated:Connect(function()
			battleAction:FireServer("duoQueue")
		end)
	end
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		order += 1
		local isPartner = duoState.partnerId == other.UserId
		-- Friends and guildmates (from SocialServer) come first, with a tag.
		local tag = duoState.tags and duoState.tags[tostring(other.UserId)] or (if isFriend(other.UserId) then "Friend" else nil)
		local b = button({
			Size = UDim2.new(1, -14, 0, DUO_ROW),
			Text = other.DisplayName .. (if isPartner then "  (partner)" elseif tag == "Friend" then "  (friend)" elseif tag == "Guild" then "  (guild)" else ""),
			BackgroundColor3 = if isPartner then COLORS.green elseif partner then COLORS.cooling else COLORS.blue,
			LayoutOrder = if tag then order - 100 else order,
			ZIndex = 7,
			MaxText = 28,
		})
		b.Parent = playerList
		b.Activated:Connect(function()
			if partner then
				showToast(if isPartner then "You're already a pair." else "Leave your Duo first to invite someone else.")
			elseif duoState.lockedId and duoState.lockedId ~= other.UserId then
				showToast("You're locked with " .. tostring(locked) .. " until the season ends.")
			else
				battleAction:FireServer("duoInvite", other.UserId)
			end
		end)
	end
	-- Friends and guildmates in other servers: pairing stays in one server (D-070), so offer a Join.
	for _, contact in duoState.contacts or {} do
		order += 1
		local row = make("Frame", { Size = UDim2.new(1, -14, 0, DUO_ROW), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 7 })
		row.Parent = playerList
		label({ Size = UDim2.fromScale(0.72, 1), Text = contact.name .. (if contact.tag == "Guild" then "  (guild)" else "  (friend)") .. "  •  other server", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.muted, MaxText = 28, ZIndex = 7 }).Parent = row
		if contact.canJoin then
			local join = button({ Position = UDim2.fromScale(0.75, 0), Size = UDim2.fromScale(0.25, 1), Text = "Join", BackgroundColor3 = COLORS.blue, ZIndex = 7, MaxText = 28 })
			join.Parent = row
			join.Activated:Connect(function()
				local socialRequest = remotes:FindFirstChild("SocialRequest") :: RemoteFunction?
				if socialRequest then
					local ok, reply = pcall(socialRequest.InvokeServer, socialRequest, "join", contact.userId)
					showToast(if ok and reply and reply.message then reply.message else "Couldn't join right now.")
				end
			end)
		end
	end
	if order == 0 then
		label({ Size = UDim2.new(1, -14, 0, DUO_ROW), Text = "Nobody else is in this server yet.", TextColor3 = COLORS.muted, ZIndex = 7, MaxText = 28 }).Parent = playerList
	end

	local n = duoNextFloor()
	local f = DuoTower.floor(n)
	duoFloorTitle.Text = f.name
	local ruleLines = {}
	for _, rule in f.rules do
		table.insert(ruleLines, string.format("<b>%s:</b> %s", rule.name, Keywords.mark(rule.text)))
	end
	duoRuleLabel.Visible = #ruleLines > 0
	duoRuleLabel.Text = table.concat(ruleLines, "\n")
	local extra = if #ruleLines > 1 then 0.05 else 0
	duoRuleLabel.Size = UDim2.fromScale(0.51, 0.055 + extra)
	duoEnemyRow.Position = UDim2.fromScale(0.33, 0.17 + extra)
	duoEnemyRow.Size = UDim2.fromScale(0.65, 0.235 - extra)
	drawEnemies(duoEnemyRow, f)
	drawTeam(duoTeamRow, duoTeamTitle, "duoTeam")
	clear(duoRewardRow)
	local first = n > (view.duoSeasonBest or 0) -- each floor pays its gems once a season
	rewardChip(1, "Gold", compact(f.rewards.gold), duoRewardRow)
	if first and f.rewards.gems > 0 then
		rewardChip(2, "Gems", tostring(f.rewards.gems), duoRewardRow)
	end
	if first and f.rewards.cores > 0 then
		rewardChip(3, "Cores", tostring(f.rewards.cores), duoRewardRow)
	end
	local problem = DuoTower.teamProblem(f, view.duoTeam)
	duoProblemLabel.Text = problem or ""
	local ready = inBattle or (partner ~= nil and duoState.host and not problem)
	duoClimb.Text = if inBattle then "Back to battle"
		elseif problem then "Change your team"
		elseif not partner and locked then "Invite " .. locked
		elseif not partner then "Find a partner"
		elseif not duoState.host then partner .. " starts"
		else "Climb together!"
	duoClimb.BackgroundColor3 = if ready then COLORS.yellow else COLORS.panelLight

	boardFrame.Visible = showBoard
	if showBoard then
		clear(boardList)
		local lines = {}
		local board = duoBoard
		local mine = view.duoCapsules or 0
		if board then
			boardTitle.Text = if board.season == 0 then "Preseason  -  seasons start at launch"
				else string.format("Season %d  -  ends in %d days", board.season, math.max(0, math.ceil((board.endsIn or 0) / 86400)))
			for _, e in board.entries do
				table.insert(lines, string.format("%d.  %s  (with %s)   Floor %d, %d rounds", e.rank, e.name, e.partner, e.floor, e.rounds))
			end
			if #lines == 0 then
				table.insert(lines, "No pair has cleared a Duo floor this season yet.")
			end
			capsuleNote.Text = string.format("Top %d get rewards when the season ends. Capsules: %d", board.capsules or 50, mine)
		else
			boardTitle.Text = "Leaderboard"
			table.insert(lines, "Loading...")
			capsuleNote.Text = ""
		end
		for i, line in lines do
			label({ Size = UDim2.new(1, -10, 0, DUO_ROW * 0.75), Text = line, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i, MaxText = 28, ZIndex = 11 }).Parent = boardList
		end
	end
end
Players.PlayerAdded:Connect(function()
	if current == "duo" and panelOpen() then
		drawDuo()
	end
end)
Players.PlayerRemoving:Connect(function()
	task.defer(function()
		if current == "duo" and panelOpen() then
			drawDuo()
		end
	end)
end)

-- Units panel (hero growth + team builder) -----------------------------------------------
-- The Index is the same screen in view-only form, listing every hero in the game.

local indexHeroes: { string } = {}
for _, entry in Config.RarityOdds do -- Common first, Mythic last
	local ids = {}
	for id, def in HeroData do
		if def.rarity == entry.rarity then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return HeroData[a].name < HeroData[b].name
	end)
	table.move(ids, 1, #ids, #indexHeroes + 1, indexHeroes)
end
selectedIndex = indexHeroes[1]

local unitsPanel = panel()
local teamText = textBlock({ Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.57, 0.09), ZIndex = 6, Text = "" })
teamText.Parent = unitsPanel
local indexButton = button({ Position = UDim2.fromScale(0.6, 0.02), Size = UDim2.fromScale(0.115, 0.08), Text = "Index", Icon = "Index", IconSide = "Left", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
indexButton.Parent = unitsPanel
local autoFillButton = button({ Position = UDim2.fromScale(0.725, 0.02), Size = UDim2.fromScale(0.125, 0.08), Text = "Auto-fill", Icon = "AutoFill", IconSide = "Left", BackgroundColor3 = COLORS.green, ZIndex = 6 })
autoFillButton.Parent = unitsPanel
local unitsBack = button({ Position = UDim2.fromScale(0.86, 0.02), Size = UDim2.fromScale(0.12, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
unitsBack.Parent = unitsPanel
local heroList = scroller(unitsPanel, UDim2.fromScale(0.02, 0.13), UDim2.fromScale(0.42, 0.85))
make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 8) }).Parent = heroList
local heroGrid = make("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder })
heroGrid.Parent = heroList
-- Cards keep their shape: four across on a wide screen, three on a phone.
local function sizeGrid()
	local width = heroList.AbsoluteSize.X - 16
	local across = if width >= 380 then 4 else 3
	local cell = math.max(20, math.floor((width - (across - 1) * 10) / across))
	heroGrid.CellPadding = UDim2.fromOffset(10, 10)
	heroGrid.CellSize = UDim2.fromOffset(cell, math.floor(cell * 1.22))
end
heroList:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeGrid)
sizeGrid()
-- Name bar: rarity tag, name and stars
local heroBar = make("Frame", { Position = UDim2.fromScale(0.645, 0.13), Size = UDim2.fromScale(0.335, 0.1), BackgroundColor3 = COLORS.inset, Visible = false, ZIndex = 6 }, { corner(0.25), UIKit.outline(2.5) })
heroBar.Parent = unitsPanel
local rarityTag = label({ Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.3, 1), BackgroundTransparency = 0, Text = "", MaxText = 18, ZIndex = 7 })
corner(0.25).Parent = rarityTag
UIKit.shade(0.75).Parent = rarityTag
rarityTag.Parent = heroBar
local heroName = label({ Position = UDim2.fromScale(0.32, 0.04), Size = UDim2.fromScale(0.66, 0.56), Text = "", MaxText = 26, ZIndex = 7 })
heroName.Parent = heroBar
local heroStars = label({ Position = UDim2.fromScale(0.32, 0.58), Size = UDim2.fromScale(0.66, 0.38), Text = "", TextColor3 = COLORS.active, MaxText = 18, ZIndex = 7 })
heroStars.Parent = heroBar
local statRow = make("Frame", { Position = UDim2.fromScale(0.645, 0.25), Size = UDim2.fromScale(0.335, 0.075), BackgroundTransparency = 1, Visible = false, ZIndex = 6 })
statRow.Parent = unitsPanel
local statLabels = {}
for i, color in { COLORS.green, COLORS.red, COLORS.blue } do
	local chip = make("Frame", { Position = UDim2.fromScale((i - 1) * 0.34, 0), Size = UDim2.fromScale(0.32, 1), BorderSizePixel = 0, BackgroundColor3 = color:Lerp(COLORS.inset, 0.35), ZIndex = 7 })
	corner(0.3).Parent = chip
	UIKit.outline(2).Parent = chip
	chip.Parent = statRow
	local key = ({"HP","ATK","SPD"})[i]
	UIKit.icon(key, {Position = UDim2.fromScale(0.02,0.05), Size = UDim2.fromScale(0.265,0.9), ZIndex=8}).Parent = chip
	statLabels[i] = label({Position = UDim2.fromScale(0.29,0.02), Size = UDim2.fromScale(0.68,0.96), Text = "", MaxText = 17, ZIndex = 8})
	statLabels[i].Parent = chip
end
local heroText = textBlock({ Position = UDim2.fromScale(0.47, 0.13), Size = UDim2.fromScale(0.51, 0.5), ZIndex = 6, MaxText = 16, Text = "" })

heroText.Parent = unitsPanel
Keywords.attach(heroText)
local artButton = button({
	Name = "PyreDetails", Visible = false, Text = "", ZIndex = 7,
	BackgroundColor3 = COLORS.panelLight, Position = UDim2.fromScale(0.47, 0.13),
	Size = UDim2.fromScale(0.16, 0.5),
})
artButton.Parent = unitsPanel
local artStage = make("Frame", { Size = UDim2.fromScale(1, 0.81), BackgroundTransparency = 1 })
artStage.Parent = artButton

local previewLabel = label({Text = "Preview", MaxText = 18, TextColor3 = COLORS.ready, Position = UDim2.fromScale(0, 0.84), Size = UDim2.fromScale(1, 0.12)})
previewLabel.Parent = artButton
artButton.Activated:Connect(function()
	local id = if current == "index" then selectedIndex else selectedHero
	if id and hasArt(id) then
		openPreview(id)
	end
end)

local function smallButton(text: string, x: number, y: number, icon: string): TextButton
	local b = button({ Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(0.16, 0.13), Text = text, Icon = icon, IconSide = "Left", ZIndex = 6, MaxText = 16 })
	b.Parent = unitsPanel
	return b
end
local levelButton = smallButton("Level up", 0.47, 0.66, "LevelUp")
levelButton.BackgroundColor3 = COLORS.green
local starButton = smallButton("Star up", 0.645, 0.66, "StarUp")
starButton.BackgroundColor3 = COLORS.blue
local resetButton = smallButton("Reset", 0.82, 0.66, "Reset")
local frontButton = smallButton("Front row", 0.47, 0.83, "FrontRow")
local backButton = smallButton("Back row", 0.645, 0.83, "BackRow")
local removeButton = smallButton("Remove", 0.82, 0.83, "Remove")
removeButton.BackgroundColor3 = COLORS.red

local function drawUnits()
	if not view then
		return
	end
	local index = current == "index"
	if index and not heroView(selectedIndex :: string) then
		for _, id in indexHeroes do
			if heroView(id) then
				selectedIndex = id
				break
			end
		end
	end
	local shown = if index then selectedIndex else selectedHero
	local team = view[editing]
	local count = #team.Front + #team.Back
	indexButton.Visible = not index
	autoFillButton.Visible = not index and editing == "team" -- D-065: auto-fill is campaign only
	teamText.Text = string.format(
		"<b>%s team %d/%d</b>  (%s)\n%s",
		TEAM_NAMES[editing],
		count,
		view.slots,
		if inBattle
			then "changes count from your next battle"
			else string.format("more slots at player level %d and %d", Config.SlotUnlocks[4], Config.SlotUnlocks[5]),
		string.gsub(unitList(team), "\n", "   ")
	)
	if index then
		teamText.Text = string.format("<b>Index</b>  You own %d of %d heroes\nTap a hero you own to see its card.", #view.heroes, #indexHeroes)
	end

	clear(heroList)
	if index then
		for i, id in indexHeroes do
			local owned = heroView(id) ~= nil
			local footer = if owned then "Owned" else '<font color="' .. hex(COLORS.muted) .. '">Not owned</font>'
			local tile = unitCard(id, footer, { LayoutOrder = i, ZIndex = 7, Selected = id == shown })
			tile.Parent = heroList
			if owned then
				tile.Activated:Connect(function()
					selectedIndex = id
					drawUnits()
				end)
			else
				tile.AutoButtonColor = false
				make("Frame", { Name = "Unknown", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.08, ZIndex = 12 }, { corner(0.1) }).Parent = tile
			end
		end
	end
	for i, h in if index then {} else view.heroes do
		local def = HeroData[h.id]
		local row = rowOf(h.id)
		local tile = unitCard(
			h.id,
			string.format("Lv %d %s", h.level, string.rep("★", h.stars)),
			{ LayoutOrder = i, ZIndex = 7, Selected = h.id == selectedHero }
		)
		if row or h.dupes > 0 then
			-- Top corner: the row the hero stands in, or spare copies.
			local tag = label({
				Position = UDim2.fromScale(0.04, 0.03),
				Size = UDim2.fromScale(if row then 0.42 else 0.34, 0.15),
				BackgroundTransparency = 0,
				BackgroundColor3 = if row then COLORS.green else COLORS.inset,
				Text = row or ("+" .. h.dupes),
				MaxText = 14,
				ZIndex = 10,
			})
			corner(0.35).Parent = tag
			tag.Parent = tile
		end
		tile.Parent = heroList
		tile.Activated:Connect(function()
			selectedHero = h.id
			drawUnits()
		end)
	end

	local h = if index then { id = shown, mult = 1 } :: any elseif selectedHero then heroView(selectedHero) else nil
	local showArt = h ~= nil and hasArt(h.id)
	artButton.Visible = h ~= nil
	heroBar.Visible = h ~= nil
	statRow.Visible = h ~= nil
	artButton.BackgroundColor3 = if h then rarityColor(h.id):Lerp(COLORS.panel, 0.4) else COLORS.panelLight
	artStage:ClearAllChildren()
	-- On a phone the hero shrinks to a portrait, so the ability text gets the full width.
	local small = gui.AbsoluteSize.Y < 600
	artButton.Size = if small then UDim2.fromScale(0.1, 0.2) else UDim2.fromScale(0.16, 0.5)
	heroBar.Position = UDim2.fromScale(if small then 0.585 else 0.645, 0.13)
	heroBar.Size = UDim2.fromScale(if small then 0.395 else 0.335, 0.1)
	statRow.Position = UDim2.fromScale(if small then 0.585 else 0.645, 0.25)
	statRow.Size = UDim2.fromScale(if small then 0.395 else 0.335, 0.075)
	artStage.Size = UDim2.fromScale(1, if small then 0.69 else 0.75)
	previewLabel.Visible = showArt and not small
	UIKit.skillStrip(artButton, if h then HeroData[h.id] else nil,
		UDim2.fromScale(0.02, if small then 0.69 else 0.70), UDim2.fromScale(0.96, if small then 0.28 else 0.14), 10)
	if showArt and h and (visuals[h.id].shortlist or h.id=="StormCaller" or h.id=="Riftwalker" or h.id=="Duelist") then
		local strip=artButton:FindFirstChild("SkillStrip")
		if strip then
			strip:ClearAllChildren()
			local ids=visuals[h.id].iconKeys or (if h.id=="Riftwalker" then {4,1,2,3} else {3,1,2})
			for i,key in ids do
				local glyph = visuals[h.id].icon(strip,key)
				glyph.Position=UDim2.fromScale(.5+(i-(#ids+1)/2)*.25,.5)
				glyph.Size=UDim2.fromScale(.24,1)
				glyph.ZIndex=10
			end
		end
	end
	if showArt and h then
		if small then visuals[h.id].icon(artStage, 0, 1.15) else visuals[h.id].actor(artStage, 1.12) end
	end
	if h and not showArt then
		UIKit.token(HeroData[h.id], { Size = UDim2.fromScale(0.72, 0.72), Position = UDim2.fromScale(0.5, 0.6) }).Parent = artStage
	end
	heroText.Position = if h then UDim2.fromScale(if small then 0.47 else 0.645, 0.345) else UDim2.fromScale(0.47, 0.13)
	-- The Index has no buttons underneath, so the text can use that space.
	heroText.Size = if h then UDim2.fromScale(if small then 0.51 else 0.335, if index then 0.62 else 0.3) else UDim2.fromScale(0.51, 0.5)
	for _, b in { levelButton, starButton, resetButton, frontButton, backButton, removeButton } do
		b.Visible = h ~= nil and not index
	end
	if not h then
		heroText.Text = "Tap a hero to level it up, add stars, or put it in your team."
		return
	end
	local def = HeroData[h.id]
	rarityTag.Text = def.rarity .. "  " .. def.class
	local oldBadge = heroBar:FindFirstChild("RarityBadge")
	if oldBadge then oldBadge:Destroy() end
	UIKit.icon(def.rarity, {Name="RarityBadge",Position=UDim2.fromScale(0.005,0.04),Size=UDim2.fromScale(0.085,0.92),ZIndex=8}).Parent = heroBar
	rarityTag.Position = UDim2.fromScale(0.095,0)
	rarityTag.Size = UDim2.fromScale(0.205,1)
	rarityTag.BackgroundColor3 = rarityColor(h.id):Lerp(COLORS.outline, 0.2)
	heroName.Text = def.name
	heroStars.Text = if index then "Level 1 stats" else string.format("Lv %d/%d  %s", h.level, Config.MaxLevel, stars(h.stars))
	statLabels[1].Text = string.format("%d HP", math.floor(def.hp * h.mult))
	statLabels[2].Text = string.format("%d ATK", math.floor(def.atk * h.mult))
	statLabels[3].Text = string.format("%d SPD", def.spd)
	local lines = {
		"<b>Attack:</b> Hit an enemy for 100% of my attack.",
		"<b>Passive:</b> " .. Keywords.mark(def.passive.text),
	}
	for _, a in def.abilities do
		table.insert(lines, string.format("<b>%s</b> (cooldown %d): %s", a.name, a.cooldown, Keywords.mark(a.text)))
	end
	if def.rowBuffText ~= "" then
		table.insert(lines, string.format("<b>Suggested row:</b> %s. %s", def.row, def.rowBuffText))
	end
	heroText.Text = table.concat(lines, if index then "\n\n" else "\n")
	if index then
		return
	end

	levelButton.Text = if h.levelGold
		then string.format("Level %d → %d\n%d %s%s", h.level, h.level + 1, h.levelGold, NAMES.gold, if h.levelCores > 0 then string.format(" + %d core", h.levelCores) else "")
		else "Max level"
	starButton.Text = if h.starCost then string.format("Star up\n%d/%d dupes", h.dupes, h.starCost) else "Max stars"
	resetButton.Text = if h.level > 1 then string.format("Reset\nget %d %s", h.refundGold, NAMES.gold) else "Reset"
	local placed = rowOf(h.id)
	frontButton.BackgroundColor3 = if placed == "Front" then COLORS.green else COLORS.panelLight
	backButton.BackgroundColor3 = if placed == "Back" then COLORS.green else COLORS.panelLight
	removeButton.Visible = placed ~= nil
end

-- Summon panel -------------------------------------------------------------------------

local summonPanel = panel()
heading(summonPanel, "Summon", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.4, 0.09), COLORS.active)
local summonBack = button({ Position = UDim2.fromScale(0.81, 0.02), Size = UDim2.fromScale(0.17, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
summonBack.Parent = summonPanel
-- The banner: odds first, then how close each guarantee is.
local summonBanner = make("Frame", { Position = UDim2.fromScale(0.02, 0.13), Size = UDim2.fromScale(0.4, 0.63), BackgroundColor3 = COLORS.purple, ZIndex = 6 }, { corner(0.05), UIKit.outline(3), UIKit.shade(0.5) })
summonBanner.Parent = summonPanel
UIKit.icon("Summon", { Position = UDim2.fromScale(0.02, 0.03), Size = UDim2.fromScale(0.27, 0.36), ZIndex = 7 }).Parent = summonBanner
local bannerTitle = label({ Position = UDim2.fromScale(0.3, 0.04), Size = UDim2.fromScale(0.67, 0.15), Text = "Rift Summon", MaxText = 34, ZIndex = 7 })
bannerTitle.Parent = summonBanner
local bannerNote = label({ Position = UDim2.fromScale(0.3, 0.2), Size = UDim2.fromScale(0.67, 0.17), Text = "", TextColor3 = Color3.fromRGB(238, 216, 255), TextWrapped = true, MaxText = 17, ZIndex = 7 })
bannerNote.Parent = summonBanner
UIKit.icon("Odds", {Position=UDim2.fromScale(0.04,0.39), Size=UDim2.fromScale(0.09,0.09), ZIndex=8}).Parent = summonBanner
label({ Position = UDim2.fromScale(0.14, 0.4), Size = UDim2.fromScale(0.82, 0.07), Text = "Odds per summon", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 17, ZIndex = 7 }).Parent = summonBanner
Exp.oddsLabels = {}
for i, entry in Config.RarityOdds do
	local chip = make("Frame", { Position = UDim2.fromScale(0.04 + (i - 1) * 0.186, 0.485), Size = UDim2.fromScale(0.174, 0.16), BackgroundColor3 = RARITY_COLORS[entry.rarity]:Lerp(COLORS.outline, 0.3), ZIndex = 7 }, { corner(0.2), UIKit.outline(2) })
	label({ Position = UDim2.fromScale(0.04, 0.06), Size = UDim2.fromScale(0.92, 0.4), Text = entry.rarity, MaxText = 15, ZIndex = 8 }).Parent = chip
	Exp.oddsLabels[i] = label({ Position = UDim2.fromScale(0.04, 0.46), Size = UDim2.fromScale(0.92, 0.48), Text = "", TextColor3 = COLORS.active, MaxText = 20, ZIndex = 8 })
	Exp.oddsLabels[i].Parent = chip
	chip.Parent = summonBanner
end
local pityBars = {}
for i, rarity in { "Epic", "Legendary", "Mythic" } do
	local back = make("Frame", { Position = UDim2.fromScale(0.04, 0.685 + (i - 1) * 0.1), Size = UDim2.fromScale(0.92, 0.078), BackgroundColor3 = COLORS.inset, ZIndex = 7 }, { corner(0.4), UIKit.outline(2) })
	back.Parent = summonBanner
	UIKit.icon(rarity, {Position=UDim2.fromScale(0.012,0),Size=UDim2.fromScale(0.09,1),ZIndex=10}).Parent = back
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RARITY_COLORS[rarity], ZIndex = 8 }, { corner(0.4), UIKit.shade(0.7) })
	fill.Parent = back
	local text = label({ Position = UDim2.fromScale(0.11, 0.04), Size = UDim2.fromScale(0.86, 0.92), Text = "", MaxText = 15, ZIndex = 9 })
	text.Parent = back
	pityBars[rarity] = { fill = fill, text = text }
end
local summonOne = button({
	Position = UDim2.fromScale(0.02, 0.8),
	Size = UDim2.fromScale(0.19, 0.15),
	Text = "",
	Icon = "Gems",
	IconSide = "Left",
	ZIndex = 6,
	MaxText = 20,
	BackgroundColor3 = COLORS.blue,
})
summonOne.Parent = summonPanel
local summonTen = button({
	Name = "SummonTen",
	Position = UDim2.fromScale(0.23, 0.8),
	Size = UDim2.fromScale(0.19, 0.15),
	Text = "",
	Icon = "SummonTen",
	IconSide = "Left",
	ZIndex = 6,
	MaxText = 20,
	BackgroundColor3 = COLORS.yellow,
})
summonTen.Parent = summonPanel
local resultGrid = make("Frame", { Position = UDim2.fromScale(0.45, 0.13), Size = UDim2.fromScale(0.53, 0.84), BackgroundTransparency = 1, ZIndex = 6 })
make("UIGridLayout", { CellSize = UDim2.fromScale(0.18, 0.45), CellPadding = UDim2.fromScale(0.02, 0.04), SortOrder = Enum.SortOrder.LayoutOrder }).Parent =
	resultGrid
resultGrid.Parent = summonPanel

-- The featured heroes of this hour (Featured.luau), and the odds of every hero.
do
	local clock = label({ Position = UDim2.fromScale(0.43, 0.02), Size = UDim2.fromScale(0.18, 0.08), Text = "", TextColor3 = COLORS.active, MaxText = 20, ZIndex = 6 })
	clock.Parent = summonPanel
	local oddsButton = button({ Position = UDim2.fromScale(0.62, 0.02), Size = UDim2.fromScale(0.18, 0.08), Text = "Odds for each hero", MaxText = 18, ZIndex = 6 })
	oddsButton.Parent = summonPanel
	local cards = make("Frame", { Position = UDim2.fromScale(0.45, 0.13), Size = UDim2.fromScale(0.53, 0.84), BackgroundTransparency = 1, ZIndex = 6 })
	cards.Parent = summonPanel
	local list = make("Frame", { Position = UDim2.fromScale(0.45, 0.13), Size = UDim2.fromScale(0.53, 0.84), BackgroundColor3 = COLORS.inset, Visible = false, ZIndex = 20 }, { corner(0.03), UIKit.outline(3) })
	list.Parent = summonPanel
	oddsButton.Activated:Connect(function()
		list.Visible = not list.Visible
		oddsButton.Text = if list.Visible then "Close odds" else "Odds for each hero"
	end)
	function Exp.tickFeatured()
		clock.Text = "Changes in " .. Featured.clock(workspace:GetServerTimeNow())
	end
	function Exp.drawFeatured()
		local now = workspace:GetServerTimeNow()
		local stars, coming = Featured.current(now), Featured.upNext(now)
		Exp.featured = stars -- what the panel shows is what the summon asks for
		Exp.featuredUntil = now + Featured.secondsLeft(now)
		Exp.tickFeatured()
		clear(cards)
		cards.Visible = #summonResults == 0
		local rarities = Config.Featured.rarities
		for i, rarity in rarities do
			local x = 0.5 - #rarities * 0.16 + (i - 1) * 0.32
			unitCard(stars[rarity], "Featured", { Position = UDim2.fromScale(x + 0.02, 0.1), Size = UDim2.fromScale(0.28, 0.6), AutoButtonColor = false, ZIndex = 7 }).Parent = cards
			label({ Position = UDim2.fromScale(x, 0.72), Size = UDim2.fromScale(0.32, 0.07), Text = "Up next: " .. HeroData[coming[rarity]].name, TextColor3 = COLORS.active, MaxText = 20, ZIndex = 7 }).Parent = cards
		end
		clear(list)
		local odds = Featured.heroOdds(now)
		local rows = math.ceil(#odds / 2)
		for i, hero in odds do
			label({
				Position = UDim2.fromScale(0.03 + (i - 1) // rows * 0.49, 0.02 + (i - 1) % rows * 0.88 / rows), Size = UDim2.fromScale(0.46, 0.84 / rows), MaxText = 18, ZIndex = 21,
				Text = string.format("%s%s  %.3f%%", HeroData[hero.id].name, if hero.featured then " (featured)" else "", hero.chance), TextColor3 = RARITY_COLORS[hero.rarity], TextXAlignment = Enum.TextXAlignment.Left,
			}).Parent = list
		end
		label({ Position = UDim2.fromScale(0.03, 0.92), Size = UDim2.fromScale(0.94, 0.06), Text = "Chance per summon, rounded. Together exactly 100%. Guarantees come on top.", TextColor3 = COLORS.muted, MaxText = 16, ZIndex = 21 }).Parent = list
	end
end

local function drawSummon()
	if not view then
		return
	end
	Exp.drawFeatured()
	for i, entry in Config.RarityOdds do
		Exp.oddsLabels[i].Text = tostring(entry.chance) .. "%"
	end
	bannerNote.Text = if view.firstTenDone
		then "A hero you already own becomes a duplicate, used to add stars."
		else "Your first 10-summon includes at least one Epic!"
	for rarity, bar in pityBars do
		local limit, count = Config.Pity[rarity], view.pity[rarity]
		bar.fill.Size = UDim2.fromScale(math.clamp(count / limit, 0, 1), 1)
		bar.text.Text = string.format("%s%s guaranteed  %d/%d", if Exp.featured[rarity] then "Featured " else "", if rarity == "Mythic" then rarity else rarity .. " or better", count, limit)
	end
	summonOne.Text = string.format("Summon 1\n%d %s", Config.SummonCost, NAMES.gems)
	summonTen.Text = string.format("Summon 10\n%d %s", Config.SummonTenCost, NAMES.gems)

	clear(resultGrid)
	for i, r in summonResults do
		local tile = unitCard(r.id, if r.new then "NEW!" else "+1 copy", { LayoutOrder = i, ZIndex = 7, AutoButtonColor = false })
		UIKit.icon(if r.new then "NewHero" else "Duplicate", {
			Position = UDim2.fromScale(0.01, 0.01), Size = UDim2.fromScale(0.28, 0.25), ZIndex = 10,
		}).Parent = tile
		tile.Parent = resultGrid
	end
end

-- Expeditions panel ----------------------------------------------------------------------
-- A daily board of timed missions (Expeditions.luau). Pick a mission, pick up to 3 heroes,
-- send them. Heroes away can still fight everywhere else.
-- Built inside a function: the main chunk is at Luau's 200-local limit.
local function buildExpeditions()

	local expeditionsPanel = panel()
	heading(expeditionsPanel, "Expeditions", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.3, 0.09), COLORS.active)
	local expeditionsBack = button({ Position = UDim2.fromScale(0.85, 0.02), Size = UDim2.fromScale(0.13, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
	expeditionsBack.Parent = expeditionsPanel
	local boardClock = label({ Position = UDim2.fromScale(0.55, 0.03), Size = UDim2.fromScale(0.29, 0.07), Text = "", TextColor3 = COLORS.muted, TextXAlignment = Enum.TextXAlignment.Right, MaxText = 17, ZIndex = 6 })
	boardClock.Parent = expeditionsPanel
	local missionList = scroller(expeditionsPanel, UDim2.fromScale(0.02, 0.12), UDim2.fromScale(0.36, 0.85))
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = missionList
	make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }).Parent = missionList
	local missionTitle = heading(expeditionsPanel, "", UDim2.fromScale(0.41, 0.1), UDim2.fromScale(0.57, 0.07))
	local askText = textBlock({ Position = UDim2.fromScale(0.41, 0.18), Size = UDim2.fromScale(0.57, 0.17), Text = "", MaxText = 18, ZIndex = 6 })
	askText.Parent = expeditionsPanel
	local expeditionRewards = make("Frame", { Position = UDim2.fromScale(0.41, 0.36), Size = UDim2.fromScale(0.57, 0.065), BackgroundTransparency = 1, ZIndex = 6 }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0.015, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	expeditionRewards.Parent = expeditionsPanel
	local pickHint = label({ Position = UDim2.fromScale(0.41, 0.43), Size = UDim2.fromScale(0.57, 0.05), Text = "", TextColor3 = COLORS.muted, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 16, ZIndex = 6 })
	pickHint.Parent = expeditionsPanel
	local pickGrid = scroller(expeditionsPanel, UDim2.fromScale(0.41, 0.49), UDim2.fromScale(0.57, 0.34))
	make("UIGridLayout", { CellSize = UDim2.new(0.18, 0, 0, 120), CellPadding = UDim2.new(0.02, 0, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = pickGrid
	make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }).Parent = pickGrid
	local sendButton = button({ Position = UDim2.fromScale(0.41, 0.85), Size = UDim2.fromScale(0.25, 0.12), Text = "Send", Icon = "Campaign", IconSide = "Left", BackgroundColor3 = COLORS.green, ZIndex = 6 })
	sendButton.Parent = expeditionsPanel
	local expeditionNote = label({ Position = UDim2.fromScale(0.68, 0.85), Size = UDim2.fromScale(0.3, 0.12), Text = "", TextColor3 = COLORS.ready, TextWrapped = true, MaxText = 16, ZIndex = 6 })
	expeditionNote.Parent = expeditionsPanel

	local selectedMission = 1
	local picked: { string } = {}
	Exp.result = ""
	local awayClocks: { [TextLabel]: number } = {} -- labels that count down, and when their mission ends
	local function expeditionRequest(action: string, arg: any) -- uses `request`, set below as Exp.request
		Exp.request(action, arg)
	end

	local function serverNow(): number
		return workspace:GetServerTimeNow()
	end

	local function timeLeft(seconds: number): string
		seconds = math.max(0, math.floor(seconds))
		local h, m = seconds // 3600, (seconds % 3600) // 60
		return if h > 0 then string.format("%dh %dm", h, m) else string.format("%dm %ds", m, seconds % 60)
	end

	local function heroAway(id: string): boolean
		if not view then
			return false
		end
		for _, away in view.expeditions.away do
			if table.find(away.heroes, id) then
				return true
			end
		end
		return false
	end

	function Exp.payParts(pay: { [string]: number }): string
		local parts = {}
		if pay.gold > 0 then table.insert(parts, string.format("%d %s", pay.gold, NAMES.gold)) end
		if pay.gems > 0 then table.insert(parts, string.format("%d %s", pay.gems, NAMES.gems)) end
		if pay.cores > 0 then table.insert(parts, string.format("%d %s", pay.cores, NAMES.cores)) end
		return table.concat(parts, "  ")
	end

	local function updateExpeditionClocks()
		local now = serverNow()
		for l, ends in awayClocks do
			if l.Parent then
				l.Text = if now >= ends then "Back! Tap to collect" else timeLeft(ends - now) .. " left"
			else
				awayClocks[l] = nil
			end
		end
		if view and view.expeditions then
			boardClock.Text = "New missions in " .. timeLeft(view.expeditions.nextDay - now)
			-- A new day: ask once for the new board.
			if now >= view.expeditions.nextDay and Exp.request and not Exp.asked then
				Exp.asked = true
				task.spawn(function()
					Exp.request("get")
					task.wait(5) -- the server's clock may be a moment behind
					Exp.asked = false
				end)
			end
		end
	end

	local function drawExpeditions()
		if not view or not view.expeditions then
			return
		end
		local ex = view.expeditions
		clear(missionList)
		clear(pickGrid)
		clear(expeditionRewards)
		table.clear(awayClocks)
		local order = 0
		local function entry(text: string, sub: string, color: Color3, selected: boolean, onTap: () -> ()): TextLabel
			order += 1
			local b = make("TextButton", { Text = "", Size = UDim2.new(1, -14, 0, 86), BackgroundColor3 = color, LayoutOrder = order, ZIndex = 7 },
				{ corner(0.15), UIKit.outline(if selected then 5 else 3, if selected then COLORS.active else nil), UIKit.shade(0.6) })
			label({ Position = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.9, 0.46), Text = text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 20, ZIndex = 8 }).Parent = b
			local s = label({ Position = UDim2.fromScale(0.05, 0.56), Size = UDim2.fromScale(0.9, 0.36), Text = sub, TextColor3 = COLORS.active, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 16, ZIndex = 8 })
			s.Parent = b
			b.Activated:Connect(onTap)
			b.Parent = missionList
			return s
		end
		for i, m in ex.board do
			local sent = table.find(ex.sent, i) ~= nil
			entry(m.name, string.format("%dh  ·  %s", m.hours, if sent then "Sent today" else #m.asks .. " asks"),
				if sent then COLORS.cooling else COLORS.panelLight, i == selectedMission, function()
					selectedMission = i
					drawExpeditions()
				end)
		end
		if #ex.away > 0 then
			order += 1
			label({ Size = UDim2.new(1, -14, 0, 40), Text = "Away", TextColor3 = COLORS.active, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, MaxText = 20, ZIndex = 7 }).Parent = missionList
		end
		for slot, away in ex.away do
			local done = serverNow() >= away.ends
			local s = entry(away.mission.name, "", if done then COLORS.green else COLORS.blue, false, function()
				if serverNow() >= away.ends then
					expeditionRequest("expeditionCollect", slot)
				else
					local names = {}
					for _, id in away.heroes do table.insert(names, HeroData[id] and HeroData[id].name or id) end
					showToast(table.concat(names, ", ") .. " will bring back " .. Exp.payParts(away.pay))
				end
			end)
			awayClocks[s] = away.ends
		end

		local mission = ex.board[selectedMission]
		local sent = table.find(ex.sent, selectedMission) ~= nil
		-- Heroes already away can't be picked again.
		for i = #picked, 1, -1 do
			if heroAway(picked[i]) or not heroView(picked[i]) then
				table.remove(picked, i)
			end
		end
		missionTitle.Text = string.format("%s  (%d hours)", mission.name, mission.hours)
		local met = Expeditions.met(mission, picked)
		local lines = {}
		for i, ask in mission.asks do
			local tick = if met[i] then string.format('<font color="%s">✓</font>', hex(COLORS.heal)) else '<font color="#8C84B4">○</font>'
			table.insert(lines, tick .. "  " .. Keywords.mark(Expeditions.askText(ask)))
		end
		askText.Text = table.concat(lines, "\n")
		local pay = Expeditions.pay(mission, picked, view.team)
		rewardChip(1, "Gold", tostring(pay.gold), expeditionRewards)
		rewardChip(2, "Gems", tostring(pay.gems), expeditionRewards)
		if mission.cores > 0 then
			rewardChip(3, "Cores", if pay.cores > 0 then tostring(pay.cores) else "all asks", expeditionRewards)
		end
		if pay.bench then
			rewardChip(4, nil, "Bench +25%", expeditionRewards)
		end
		pickHint.Text = string.format("Pick up to %d heroes (%d/%d). Heroes not in your campaign team earn more gold.", Expeditions.TEAM_SIZE, #picked, Expeditions.TEAM_SIZE)

		-- Heroes that meet an ask come first, then by power.
		local heroes = table.clone(view.heroes)
		local function helps(id: string): number
			local n = 0
			for _, ask in mission.asks do
				if Expeditions.meets(id, ask) then n += 1 end
			end
			return n
		end
		table.sort(heroes, function(a, b)
			local ha, hb = helps(a.id), helps(b.id)
			if ha ~= hb then return ha > hb end
			return a.power > b.power
		end)
		for i, h in heroes do
			local away = heroAway(h.id)
			local tags = {}
			for _, effect in Expeditions.EFFECTS do
				if Expeditions.effectsOf(h.id)[effect] then table.insert(tags, effect) end
			end
			local footer = if away then "Away" elseif #tags > 0 then table.concat(tags, " ") else HeroData[h.id].row
			local card = unitCard(h.id, footer, { LayoutOrder = i, ZIndex = 7, Selected = table.find(picked, h.id) ~= nil })
			if away then
				card.BackgroundColor3 = COLORS.cooling
			end
			card.Activated:Connect(function()
				local at = table.find(picked, h.id)
				if at then
					table.remove(picked, at)
				elseif away then
					showToast(HeroData[h.id].name .. " is already away")
					return
				elseif #picked >= Expeditions.TEAM_SIZE then
					showToast(string.format("Up to %d heroes per mission", Expeditions.TEAM_SIZE))
					return
				else
					table.insert(picked, h.id)
				end
				drawExpeditions()
			end)
			card.Parent = pickGrid
		end
		sendButton.Text = if sent then "Sent today" else "Send"
		sendButton.BackgroundColor3 = if sent or #picked == 0 then COLORS.cooling else COLORS.green
		expeditionNote.Text = Exp.result
		updateExpeditionClocks()
	end
	Exp.panel = expeditionsPanel
	Exp.back = expeditionsBack
	Exp.draw = drawExpeditions
	Exp.clocks = updateExpeditionClocks
	Exp.send = function()
		if not view then
			return
		elseif table.find(view.expeditions.sent, selectedMission) then
			showToast("That mission already went out today. New missions come when daily tasks reset.")
		elseif #picked == 0 then
			showToast("Tap heroes below to pick them first")
		else
			local res = Exp.request("expeditionSend", { mission = selectedMission, heroes = picked })
			if res and res.ok then
				Exp.result = string.format("Sent! Back in %d hours.", (view :: any).expeditions.board[selectedMission].hours)
				picked = {}
				drawExpeditions()
			end
		end
	end
	sendButton.Activated:Connect(function()
		Exp.send()
	end)

end
buildExpeditions()

-- Events panels ---------------------------------------------------------------------------
-- The seasonal event's tower and banner (EventTower.luau, named after winter, the first one; all its words come
-- from Shared/Events), and the weekly rule challenge (WeeklyChallenge.luau). Built inside a function: the main chunk is at Luau's 200-local limit.
Exp.ev = { run = nil, result = "", weeklyResult = "", board = nil, showBoard = false, pulls = {} }
Exp.buildEvents = function()
	local Ev = Exp.ev
	local EventTower = require(Shared.Progression:WaitForChild("EventTower"))
	local Events = require(Shared:WaitForChild("Events"))
	local WeeklyChallenge = require(Shared.Progression:WaitForChild("WeeklyChallenge"))
	Ev.EventTower = EventTower
	Ev.WeeklyChallenge = WeeklyChallenge
	local function back(parent: Frame): TextButton
		local b = button({ Position = UDim2.fromScale(0.85, 0.02), Size = UDim2.fromScale(0.13, 0.08), Text = "Back", Icon = "Back", IconSide = "Left", ZIndex = 6 })
		b.Parent = parent
		return b
	end
	local function timeLeft(seconds: number): string
		seconds = math.max(0, math.floor(seconds))
		local d, h, m = seconds // 86400, (seconds % 86400) // 3600, (seconds % 3600) // 60
		return if d > 0 then string.format("%dd %dh", d, h) elseif h > 0 then string.format("%dh %dm", h, m) else string.format("%dm", m)
	end
	local function ruleText(rules: { any }): string
		local lines = {}
		for _, rule in rules do
			table.insert(lines, string.format("<b>%s:</b> %s", rule.name, Keywords.mark(rule.text)))
		end
		return table.concat(lines, "\n")
	end

	-- Events hub: three cards.
	local eventsPanel = panel()
	heading(eventsPanel, "Events", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.4, 0.09), COLORS.active)
	local eventsBack = back(eventsPanel)
	local cards = {}
	local first = Events.shown(os.time()) -- until the server says which event it is
	for slot, info in {
		{ first.tower.name, first.tower.text, first.tower.color, first.tower.icon },
		{ first.banner.name, first.banner.text, first.banner.color, first.banner.icon },
		{ "Weekly Challenge", "One fight, two rules, new every Monday. Win in the fewest rounds.", COLORS.red, "BossChallenge" },
	} do
		local card = make("TextButton", {
			Text = "",
			Position = UDim2.fromScale(0.02 + (slot - 1) * 0.325, 0.14),
			Size = UDim2.fromScale(0.31, 0.82),
			BackgroundColor3 = info[3],
			ZIndex = 6,
		}, { corner(0.06), UIKit.outline(3), UIKit.shade(0.5) })
		local icon = UIKit.icon(info[4], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.5, 0.34), ZIndex = 7 })
		icon.Parent = card
		local name = label({ Position = UDim2.fromScale(0.05, 0.44), Size = UDim2.fromScale(0.9, 0.13), Text = info[1], MaxText = 32, ZIndex = 7 })
		name.Parent = card
		local text = label({ Position = UDim2.fromScale(0.07, 0.58), Size = UDim2.fromScale(0.86, 0.2), Text = info[2], TextWrapped = true, MaxText = 19, ZIndex = 7 })
		text.Parent = card
		local status = label({ Position = UDim2.fromScale(0.1, 0.82), Size = UDim2.fromScale(0.8, 0.12), BackgroundTransparency = 0, BackgroundColor3 = COLORS.inset, Text = "", TextColor3 = COLORS.active, MaxText = 20, ZIndex = 7 })
		corner(0.3).Parent = status
		status.Parent = card
		card.Parent = eventsPanel
		cards[slot] = { card = card, status = status, color = info[3], name = name, text = text, icon = icon }
	end
	-- The Weekly Challenge lives in Modes now (Gabr): its card stays built but hidden, and the two event cards share the row.
	cards[3].card.Visible = false
	cards[1].card.Position, cards[2].card.Position = UDim2.fromScale(0.18, 0.14), UDim2.fromScale(0.51, 0.14)

	-- Event tower
	local winterPanel = panel()
	local winterHeading = heading(winterPanel, first.tower.name, UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.3, 0.09), COLORS.active)
	local winterBack = back(winterPanel)
	local winterInfo = textBlock({ Position = UDim2.fromScale(0.02, 0.13), Size = UDim2.fromScale(0.28, 0.6), Text = "", MaxText = 18, ZIndex = 6 })
	winterInfo.Parent = winterPanel
	Keywords.attach(winterInfo)
	local winterResult = label({ Position = UDim2.fromScale(0.33, 0.02), Size = UDim2.fromScale(0.5, 0.08), Text = "", TextColor3 = COLORS.ready, TextWrapped = true, MaxText = 17, ZIndex = 6 })
	winterResult.Parent = winterPanel
	local winterTitle = heading(winterPanel, "", UDim2.fromScale(0.33, 0.1), UDim2.fromScale(0.65, 0.065), Color3.fromRGB(255, 132, 132))
	local winterEnemies = cardRow(0.17, winterPanel)
	local winterTeamTitle = heading(winterPanel, "Your team", UDim2.fromScale(0.33, 0.4), UDim2.fromScale(0.22, 0.07), Color3.fromRGB(150, 232, 120))
	local winterProblem = label({ Position = UDim2.fromScale(0.56, 0.41), Size = UDim2.fromScale(0.42, 0.055), Text = "", TextColor3 = Color3.fromRGB(255, 132, 132), TextXAlignment = Enum.TextXAlignment.Right, MaxText = 17, ZIndex = 7 })
	winterProblem.Parent = winterPanel
	local winterTeamRow = cardRow(0.47, winterPanel)
	local winterTeamButton = button({ Position = UDim2.fromScale(0.02, 0.8), Size = UDim2.fromScale(0.28, 0.15), Text = "Edit team", Icon = "EditTeam", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
	winterTeamButton.Parent = winterPanel
	local startOne = button({ Position = UDim2.fromScale(0.33, 0.8), Size = UDim2.fromScale(0.31, 0.15), Text = "Start at floor 1", Icon = "Attack", BackgroundColor3 = COLORS.yellow, MaxText = 24, ZIndex = 6 })
	startOne.Parent = winterPanel
	local startSkip = button({ Position = UDim2.fromScale(0.67, 0.8), Size = UDim2.fromScale(0.31, 0.15), Text = "", Icon = "Floor", BackgroundColor3 = COLORS.blue, MaxText = 24, ZIndex = 6 })
	startSkip.Parent = winterPanel

	local function winterNext(): (number, boolean)
		-- The floor the next fight would be, and whether a run is going on.
		if Ev.run then
			return Ev.run, true
		end
		return 1, false
	end
	-- The next floor reward this event still has to pay (event.tower.milestones), for the Winter Tower panel.
	local function nextRewardText(best: number): string
		local m = EventTower.nextMilestone(Ev.event, best)
		if m then
			return string.format("<b>Next reward:</b> %s %d pays %s", Ev.event.tower.floorName, m.floor, EventTower.milestoneText(m))
		end
		return if Ev.event.tower.milestones then "<b>Floor rewards:</b> all earned" else ""
	end

	local function drawWinter()
		if not view then
			return
		end
		local w = view.winter
		local floorN, running = winterNext()
		local skipTo = EventTower.startFloor(w.best, true)
		local f = EventTower.floor(Ev.event, floorN)
		local money = Ev.event.currency
		winterInfo.Text = string.format(
			"<b>%s:</b> %d\n<b>Best floor:</b> %d\n%s\n%s\n\nEvery floor gets harder. Heroes heal fully between floors. If you lose, the run ends but you keep every %s.\n\nStart at half your best floor to skip ahead (skipped floors pay no %s).%s",
			money.label,
			w.bells,
			w.best,
			nextRewardText(w.best),
			if running then string.format("<b>Run:</b> floor %d next", floorN) else "No run going",
			money.one,
			money.many,
			if w.ends then "\n\nEnds in " .. timeLeft(w.ends - os.time()) else ""
		)
		winterResult.Text = Ev.result
		winterTitle.Text = string.format("%s%s   +%d %s", f.name, if f.boss then "  Boss" else "", f.bells, money.many)
		for _, rule in f.rules do
			winterTitle.Text ..= "   " .. rule.name
		end
		drawEnemies(winterEnemies, f)
		drawTeam(winterTeamRow, winterTeamTitle, "winterTeam")
		local problem = EventTower.teamProblem(f, view.winterTeam)
		winterProblem.Text = problem or ""
		if inBattle then
			startOne.Text = "Back to battle"
			startSkip.Visible = false
		elseif running then
			startOne.Text = "Next floor " .. floorN
			startSkip.Text = "Start over"
			startSkip.Visible = true
		else
			startOne.Text = "Start at floor 1"
			startSkip.Text = "Start at floor " .. skipTo
			startSkip.Visible = skipTo > 1
		end
		cards[1].status.Text = string.format("%s %d  ·  Best %d", money.label, w.bells, w.best)
	end

	-- Event banner
	local bannerPanel = panel()
	local bannerHeading = heading(bannerPanel, first.banner.name, UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.4, 0.09), COLORS.active)
	local bannerBack = back(bannerPanel)
	-- The same layout as the Summon page (banner card, odds chips, guarantee bars, two pull buttons, cards on the
	-- right), in the winter colors of WinterTheme.
	local WinterTheme = require(script.Parent:WaitForChild("WinterTheme")) :: any
	local theme = WinterTheme.colors
	local bannerCard = make("Frame", { Position = UDim2.fromScale(0.02, 0.13), Size = UDim2.fromScale(0.4, 0.63), BackgroundColor3 = theme.banner, ZIndex = 6 }, { corner(0.05) :: Instance, UIKit.outline(3, theme.frame) :: Instance, UIKit.shade(0.5) :: Instance })
	bannerCard.Parent = bannerPanel
	WinterTheme.decorate(bannerCard, 6)
	UIKit.icon(first.banner.icon, { Position = UDim2.fromScale(0.02, 0.05), Size = UDim2.fromScale(0.27, 0.34), ZIndex = 7 }).Parent = bannerCard
	local bannerTitle = label({ Position = UDim2.fromScale(0.3, 0.06), Size = UDim2.fromScale(0.67, 0.13), Text = first.banner.name, MaxText = 34, ZIndex = 7 })
	bannerTitle.Parent = bannerCard
	local bannerNote = label({ Position = UDim2.fromScale(0.3, 0.2), Size = UDim2.fromScale(0.67, 0.17), Text = "", TextColor3 = theme.note, TextWrapped = true, MaxText = 17, ZIndex = 7 })
	bannerNote.Parent = bannerCard
	UIKit.icon("Odds", { Position = UDim2.fromScale(0.04, 0.39), Size = UDim2.fromScale(0.09, 0.09), ZIndex = 8 }).Parent = bannerCard
	label({ Position = UDim2.fromScale(0.14, 0.4), Size = UDim2.fromScale(0.82, 0.07), Text = "Odds per pull", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 17, ZIndex = 7 }).Parent = bannerCard
	local chipOdds = {}
	local chips = EventTower.rarityOdds(first)
	for i, chip in chips do
		local w = 0.92 / #chips
		local color = if chip.rarity == "Event" then first.banner.color else RARITY_COLORS[chip.rarity]
		local box = make("Frame", { Position = UDim2.fromScale(0.04 + (i - 1) * w, 0.485), Size = UDim2.fromScale(w - 0.01, 0.16), BackgroundColor3 = color:Lerp(COLORS.outline, 0.3), ZIndex = 7 }, { corner(0.2) :: Instance, UIKit.outline(2) :: Instance })
		label({ Position = UDim2.fromScale(0.04, 0.06), Size = UDim2.fromScale(0.92, 0.4), Text = chip.rarity, MaxText = 15, ZIndex = 8 }).Parent = box
		chipOdds[i] = label({ Position = UDim2.fromScale(0.04, 0.46), Size = UDim2.fromScale(0.92, 0.48), Text = "", TextColor3 = COLORS.active, MaxText = 20, ZIndex = 8 })
		chipOdds[i].Parent = box
		box.Parent = bannerCard
	end
	-- Normal pulls (everything but the event hero) count toward the normal guarantees, as on the Summon page.
	local pityBars = {}
	for i, rarity in { "Epic", "Legendary", "Mythic" } do
		local track = make("Frame", { Position = UDim2.fromScale(0.04, 0.685 + (i - 1) * 0.1), Size = UDim2.fromScale(0.92, 0.078), BackgroundColor3 = COLORS.inset, ZIndex = 7 }, { corner(0.4) :: Instance, UIKit.outline(2) :: Instance })
		track.Parent = bannerCard
		UIKit.icon(rarity, { Position = UDim2.fromScale(0.012, 0), Size = UDim2.fromScale(0.09, 1), ZIndex = 10 }).Parent = track
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RARITY_COLORS[rarity], ZIndex = 8 }, { corner(0.4) :: Instance, UIKit.shade(0.7) :: Instance })
		fill.Parent = track
		local text = label({ Position = UDim2.fromScale(0.11, 0.04), Size = UDim2.fromScale(0.86, 0.92), Text = "", MaxText = 15, ZIndex = 9 })
		text.Parent = track
		pityBars[rarity] = { fill = fill, text = text }
	end
	local pullOne = button({ Position = UDim2.fromScale(0.02, 0.8), Size = UDim2.fromScale(0.19, 0.15), Text = "", Icon = "Summon", IconSide = "Left", BackgroundColor3 = COLORS.blue, MaxText = 20, ZIndex = 6 })
	pullOne.Parent = bannerPanel
	local pullTen = button({ Position = UDim2.fromScale(0.23, 0.8), Size = UDim2.fromScale(0.19, 0.15), Text = "", Icon = "SummonTen", IconSide = "Left", BackgroundColor3 = COLORS.yellow, MaxText = 20, ZIndex = 6 })
	pullTen.Parent = bannerPanel
	local endsLabel = label({ Position = UDim2.fromScale(0.43, 0.02), Size = UDim2.fromScale(0.18, 0.08), Text = "", TextColor3 = COLORS.active, MaxText = 20, ZIndex = 6 })
	endsLabel.Parent = bannerPanel
	local featured = make("Frame", { Position = UDim2.fromScale(0.45, 0.13), Size = UDim2.fromScale(0.53, 0.84), BackgroundTransparency = 1, ZIndex = 6 })
	featured.Parent = bannerPanel
	local pullGrid = make("Frame", { Position = UDim2.fromScale(0.45, 0.13), Size = UDim2.fromScale(0.53, 0.84), BackgroundTransparency = 1, ZIndex = 6 }, {
		make("UIGridLayout", { CellSize = UDim2.fromScale(0.18, 0.45), CellPadding = UDim2.fromScale(0.02, 0.04), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	pullGrid.Parent = bannerPanel
	-- The chance of every hero on one pull, shown before players spend (like "Odds for each hero" on Summon).
	Ev.oddsButton = button({ Position = UDim2.fromScale(0.62, 0.02), Size = UDim2.fromScale(0.18, 0.08), Text = "Odds for each hero", MaxText = 18, ZIndex = 6 })
	Ev.oddsButton.Parent = bannerPanel
	Ev.oddsList = make("Frame", { Position = UDim2.fromScale(0.45, 0.13), Size = UDim2.fromScale(0.53, 0.84), BackgroundColor3 = COLORS.inset, Visible = false, ZIndex = 20 }, { corner(0.03) :: Instance, UIKit.outline(3) :: Instance })
	Ev.oddsList.Parent = bannerPanel
	Ev.oddsButton.Activated:Connect(function()
		Ev.oddsList.Visible = not Ev.oddsList.Visible
		Ev.oddsButton.Text = if Ev.oddsList.Visible then "Close odds" else "Odds for each hero"
	end)
	-- Pulls ask first, like the main Summon page: the cost, what the player has, and Cancel or Pull.
	do
		local box = make("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromScale(0.25, 0.22), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = COLORS.panel, Visible = false, ZIndex = 30 }, { corner(0.06) :: Instance, UIKit.outline(3, COLORS.active) :: Instance })
		box.Parent = bannerPanel
		local text = label({ Position = UDim2.fromScale(0.06, 0.08), Size = UDim2.fromScale(0.88, 0.5), Text = "", TextWrapped = true, MaxText = 22, ZIndex = 31 })
		text.Parent = box
		local cancel = button({ Name = "Cancel", Position = UDim2.fromScale(0.06, 0.66), Size = UDim2.fromScale(0.41, 0.26), Text = "Cancel", BackgroundColor3 = COLORS.panelLight, MaxText = 22, ZIndex = 31 })
		cancel.Parent = box
		local yes = button({ Name = "ConfirmPull", Position = UDim2.fromScale(0.53, 0.66), Size = UDim2.fromScale(0.41, 0.26), Text = "Pull", BackgroundColor3 = COLORS.purple, MaxText = 22, ZIndex = 31 })
		yes.Parent = box
		local go: (() -> ())? = nil
		cancel.Activated:Connect(function()
			box.Visible, go = false, nil
		end)
		yes.Activated:Connect(function()
			local run = go
			box.Visible, go = false, nil
			if run then
				run()
			end
		end)
		-- count pulls for cost of the event's currency; have is what the player holds. Not enough: says so instead.
		function Ev.ask(count: number, cost: number, have: number, run: () -> ())
			local money = Ev.event.currency
			if have < cost then
				text.Text = string.format("You need %d more %s for this pull.", cost - have, money.many)
				yes.Visible, go = false, nil
			else
				text.Text = string.format("Pull x%d for %d %s?\nYou have %d.", count, cost, money.many, have)
				yes.Visible, go = true, run
			end
			cancel.Text = if yes.Visible then "Cancel" else "OK"
			box.Visible = true
		end
	end

	local function drawBanner()
		if not view then
			return
		end
		local w = view.winter
		local money, banner = Ev.event.currency, Ev.event.banner
		bannerNote.Text = if #w.heroes == 0
			then banner.noHero .. ", so pulls are normal summons for now."
			else string.format("%s: %d. No guarantee on %s.", money.label, w.bells, banner.heroKind)
		for i, chip in EventTower.rarityOdds(Ev.event) do
			chipOdds[i].Text = string.format("%.4g%%", chip.chance)
		end
		for rarity, bar in pityBars do
			local limit, count = Config.Pity[rarity], view.pity[rarity]
			bar.fill.Size = UDim2.fromScale(math.clamp(count / limit, 0, 1), 1)
			bar.text.Text = string.format("%s guaranteed  %d/%d", if rarity == "Mythic" then rarity else rarity .. " or better", count, limit)
		end
		endsLabel.Text = if w.ends then "Ends in " .. timeLeft(w.ends - workspace:GetServerTimeNow()) else ""
		clear(featured)
		featured.Visible = #Ev.pulls == 0
		for i, id in w.heroes do
			local x = 0.5 - #w.heroes * 0.16 + (i - 1) * 0.32
			unitCard(id, banner.heroCaption, { Position = UDim2.fromScale(x + 0.02, 0.1), Size = UDim2.fromScale(0.28, 0.6), AutoButtonColor = false, ZIndex = 7 }).Parent = featured
		end
		clear(pullGrid)
		for i, pull in Ev.pulls do
			if HeroData[pull.id] then
				unitCard(pull.id, if pull.event then "EVENT!" elseif pull.new then "NEW!" else "+1 copy", { LayoutOrder = i, AutoButtonColor = false, ZIndex = 7 }).Parent = pullGrid
			end
		end
		pullOne.Text = string.format("Pull 1\n%d %s", w.pullCost, money.many)
		pullTen.Text = string.format("Pull 10\n%d %s", w.tenCost, money.many)
		pullOne.BackgroundColor3 = if w.bells >= w.pullCost then COLORS.blue else COLORS.cooling
		pullTen.BackgroundColor3 = if w.bells >= w.tenCost then COLORS.yellow else COLORS.cooling
		cards[2].status.Text = string.format("%s %d", money.label, w.bells)
		clear(Ev.oddsList)
		local odds = EventTower.heroOdds(Ev.event)
		local rows = math.ceil(#odds / 2)
		for i, hero in odds do
			label({
				Position = UDim2.fromScale(0.03 + (i - 1) // rows * 0.49, 0.02 + (i - 1) % rows * 0.88 / rows), Size = UDim2.fromScale(0.46, 0.84 / rows), MaxText = 18, ZIndex = 21,
				Text = string.format("%s%s  %.3f%%", HeroData[hero.id].name, if hero.event then " (event)" else "", hero.chance), TextColor3 = RARITY_COLORS[hero.rarity], TextXAlignment = Enum.TextXAlignment.Left,
			}).Parent = Ev.oddsList
		end
		label({ Position = UDim2.fromScale(0.03, 0.92), Size = UDim2.fromScale(0.94, 0.06), Text = "Chance per pull, rounded. Together exactly 100%. No guarantee on event heroes.", TextColor3 = COLORS.muted, MaxText = 16, ZIndex = 21 }).Parent = Ev.oddsList
	end

	-- Weekly challenge
	local weeklyPanel = panel()
	local weeklyHeading = heading(weeklyPanel, "Weekly Challenge", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.4, 0.09), COLORS.active)
	local weeklyBack = back(weeklyPanel)
	local weeklyInfo = textBlock({ Position = UDim2.fromScale(0.02, 0.13), Size = UDim2.fromScale(0.28, 0.62), Text = "", MaxText = 18, ZIndex = 6 })
	weeklyInfo.Parent = weeklyPanel
	Keywords.attach(weeklyInfo)
	local weeklyResult = label({ Position = UDim2.fromScale(0.43, 0.02), Size = UDim2.fromScale(0.4, 0.08), Text = "", TextColor3 = COLORS.ready, TextWrapped = true, MaxText = 17, ZIndex = 6 })
	weeklyResult.Parent = weeklyPanel
	heading(weeklyPanel, "Enemies", UDim2.fromScale(0.33, 0.1), UDim2.fromScale(0.3, 0.065), Color3.fromRGB(255, 132, 132))
	local weeklyEnemies = cardRow(0.17, weeklyPanel)
	local weeklyTeamTitle = heading(weeklyPanel, "Your team", UDim2.fromScale(0.33, 0.4), UDim2.fromScale(0.22, 0.07), Color3.fromRGB(150, 232, 120))
	local weeklyProblem = label({ Position = UDim2.fromScale(0.56, 0.41), Size = UDim2.fromScale(0.42, 0.055), Text = "", TextColor3 = Color3.fromRGB(255, 132, 132), TextXAlignment = Enum.TextXAlignment.Right, MaxText = 17, ZIndex = 7 })
	weeklyProblem.Parent = weeklyPanel
	local weeklyTeamRow = cardRow(0.47, weeklyPanel)
	local weeklyTeamButton = button({ Position = UDim2.fromScale(0.02, 0.8), Size = UDim2.fromScale(0.28, 0.15), Text = "Edit team", Icon = "EditTeam", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
	weeklyTeamButton.Parent = weeklyPanel
	local boardToggle = button({ Position = UDim2.fromScale(0.33, 0.8), Size = UDim2.fromScale(0.31, 0.15), Text = "Leaderboard", Icon = "Rewards", BackgroundColor3 = COLORS.blue, ZIndex = 6 })
	boardToggle.Parent = weeklyPanel
	local weeklyFight = button({ Position = UDim2.fromScale(0.67, 0.8), Size = UDim2.fromScale(0.31, 0.15), Text = "Fight!", Icon = "Attack", BackgroundColor3 = COLORS.yellow, MaxText = 28, ZIndex = 6 })
	weeklyFight.Parent = weeklyPanel
	-- Leaderboard covers the fight preview while open.
	local boardBox = make("Frame", { Position = UDim2.fromScale(0.33, 0.1), Size = UDim2.fromScale(0.65, 0.68), BackgroundColor3 = COLORS.inset, Visible = false, ZIndex = 9 }, { corner(0.04), UIKit.outline(3) })
	boardBox.Parent = weeklyPanel
	local boardList = scroller(boardBox, UDim2.fromScale(0.02, 0.03), UDim2.fromScale(0.96, 0.94))
	boardList.ZIndex = 10
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = boardList

	local function drawWeekly()
		if not view then
			return
		end
		local wk = view.weekly
		local fight = WeeklyChallenge.week(wk.week)
		weeklyHeading.Text = "Weekly Challenge " .. wk.week
		weeklyInfo.Text = string.format(
			"%s\n\nWin in as few rounds as you can. Only your best win counts.\n\n<b>Rewards when the week ends:</b> %d gems for winning, +%d for the top half, +%d for the top 10%%.\n\nNew fight in %s",
			ruleText(wk.rules),
			WeeklyChallenge.CLEAR_GEMS,
			WeeklyChallenge.TOP_HALF_GEMS,
			WeeklyChallenge.TOP_TENTH_GEMS,
			timeLeft(wk.endsIn)
		)
		weeklyResult.Text = Ev.weeklyResult
		drawEnemies(weeklyEnemies, fight)
		drawTeam(weeklyTeamRow, weeklyTeamTitle, "weeklyTeam")
		local problem = WeeklyChallenge.teamProblem(fight, view.weeklyTeam)
		weeklyProblem.Text = problem or ""
		weeklyFight.Text = if inBattle then "Back to battle" elseif problem then "Change your team" else "Fight!"
		boardBox.Visible = Ev.showBoard
		boardToggle.Text = if Ev.showBoard then "Close board" else "Leaderboard"
		clear(boardList)
		if Ev.showBoard then
			local board = Ev.board
			local rows = if board then board.entries else {}
			local function line(order: number, text: string, color: Color3?)
				label({ Size = UDim2.new(1, -10, 0, 34), Text = text, TextColor3 = color or COLORS.text, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, MaxText = 18, ZIndex = 11 }).Parent = boardList
			end
			line(0, if board then "Top players this week" else "Loading...", COLORS.active)
			for i, e in rows do
				line(i, string.format("#%d  %s  ·  %d rounds", e.rank, e.name, e.rounds), if e.userId == player.UserId then COLORS.ready else nil)
			end
			if board and #board.friends > 0 then
				line(1000, "Friends in this server", COLORS.active)
				for i, e in board.friends do
					line(1000 + i, string.format("#%d  %s  ·  %d rounds", e.rank, e.name, e.rounds))
				end
			end
		end
		cards[3].status.Text = "Ends in " .. timeLeft(wk.endsIn)
	end

	local function drawEvents()
		if not view then
			return
		end
		local money = Ev.event.currency.label
		cards[1].card.BackgroundColor3 = if view.winterOpen then cards[1].color else COLORS.cooling
		cards[2].card.BackgroundColor3 = if view.winterOpen then cards[2].color else COLORS.cooling
		cards[3].card.BackgroundColor3 = if view.weeklyOpen then cards[3].color else COLORS.cooling
		local shut = if EventTower.unlocked(Ev.event, view.stage, view.campaignDone) then "Not running now" else EventTower.lockText(Ev.event)
		cards[1].status.Text = if view.winterOpen then string.format("%s %d  ·  Best %d", money, view.winter.bells, view.winter.best) else shut
		cards[2].status.Text = if view.winterOpen then string.format("%s %d", money, view.winter.bells) else shut
		cards[3].status.Text = if view.weeklyOpen then "Ends in " .. timeLeft(view.weekly.endsIn) else "Clear stage " .. Campaign[WeeklyChallenge.UNLOCK_STAGE].name
	end

	-- Puts an event's names, colors and icons on the screens. A different event also forgets the old one's run and pulls.
	Ev.show = function(id: string)
		if Ev.event and Ev.event.id == id then
			return
		end
		local event = Events.get(id)
		Ev.event, Ev.run, Ev.result, Ev.pulls = event, nil, "", {}
		TEAM_NAMES.winterTeam = event.tower.name
		winterHeading.Text = event.tower.name
		bannerHeading.Text = event.banner.name
		bannerTitle.Text = event.banner.name
		for slot, info in { event.tower, event.banner } :: { any } do
			local card = cards[slot]
			card.name.Text, card.text.Text, card.color = info.name, info.text, info.color
			local icon = UIKit.icon(info.icon, { AnchorPoint = card.icon.AnchorPoint, Position = card.icon.Position, Size = card.icon.Size, ZIndex = card.icon.ZIndex })
			icon.Parent = card.card
			card.icon:Destroy()
			card.icon = icon
		end
	end
	Ev.show(first.id)

	Ev.panels = { events = eventsPanel, winter = winterPanel, banner = bannerPanel, weekly = weeklyPanel }
	Ev.backs = { eventsBack, winterBack, bannerBack, weeklyBack }
	Ev.draw = { events = drawEvents, winter = drawWinter, banner = drawBanner, weekly = drawWeekly }
	Ev.cards = cards
	Ev.buttons = {
		winterTeam = winterTeamButton,
		startOne = startOne,
		startSkip = startSkip,
		pullOne = pullOne,
		pullTen = pullTen,
		weeklyTeam = weeklyTeamButton,
		boardToggle = boardToggle,
		weeklyFight = weeklyFight,
	}
	Ev.resultLabels = { winter = winterResult, weekly = weeklyResult }
end
Exp.buildEvents()

-- Drawing and requests ------------------------------------------------------------------

local panels = { modes = modesPanel, tower = towerPanel, boss = bossPanel, duo = duoPanel, expeditions = Exp.panel, campaign = campaignPanel, units = unitsPanel, summon = summonPanel }
for name, p in Exp.ev.panels do
	panels[name] = p
end

local styled: any = nil
local lastHubError: any = nil
local summonFromHub: any = nil
function redraw()
	if view then
		Exp.ev.show(view.winter.id)
		amounts.Gold.Text = compact(view.gold)
		amounts.Gems.Text = compact(view.gems)
		amounts.Cores.Text = compact(view.cores)
		xpFill.Size = UDim2.fromScale(math.clamp(view.xpInLevel / view.xpPerLevel, 0, 1), 1)
		levelLabel.Text = string.format("Level %d   %d/%d XP", view.level, view.xpInLevel, view.xpPerLevel)
		local off = view.offline
		rewardsButton.Text = if off.minutes >= 1 then string.format("Rewards +%d", off.gold) else "Rewards"
	end
	local isOpen = panelOpen()
	battleGui:SetAttribute("Panel", if isOpen then current else nil) -- TipsWatcher: first-time tips per screen
	if styled then
		local frame = not isOpen and inBattle and battleGui:GetAttribute("Tutorial") ~= true
		local ok, reason = pcall(styled.render, isOpen or frame, view, if frame then "battle" else current, editing, selectedStage, lastResult, inBattle)
		if not ok then
			-- Plain panels for now only: the next redraw tries the styled hub again, so one error can't
			-- leave the player on the old-looking hub for the rest of the session.
			styled.hide()
			if reason ~= lastHubError then
				lastHubError = reason
				warn("Using standard hub panels", reason)
			end
			if current == "events" then current = "campaign" end
		else
			lastHubError = nil
		end
	end
	for name, p in panels do
		p.Visible = isOpen and name == (if current == "index" then "units" else current)
	end
	fightButton.Text = if inBattle then "Back to battle" else "Fight!"
	unitsBack.Text = if inBattle then "Back to battle" else "Back"
	summonBack.Text = unitsBack.Text
	modesBack.Text = unitsBack.Text
	towerBack.Text = unitsBack.Text
	bossBack.Text = unitsBack.Text
	duoBack.Text = unitsBack.Text
	Exp.back.Text = unitsBack.Text
	for _, b in Exp.ev.backs do
		b.Text = unitsBack.Text
	end
	if not isOpen then
		return
	end
	if current == "campaign" then
		drawCampaign()
	elseif current == "units" or current == "index" then
		drawUnits()
	elseif current == "summon" then
		drawSummon()
	elseif current == "modes" then
		drawModes()
	elseif current == "tower" then
		drawTower()
	elseif current == "boss" then
		drawBoss()
	elseif current == "duo" then
		drawDuo()
	elseif current == "expeditions" then
		Exp.draw()
	elseif Exp.ev.draw[current] then
		Exp.ev.draw[current]()
	end
end

battleGui:GetAttributeChangedSignal("Center"):Connect(redraw)
battleGui:GetAttributeChangedSignal("Tutorial"):Connect(redraw)
-- With the styled frame over a fight, the old currency bar and side buttons step aside.
battleGui:GetAttributeChangedSignal("HubChrome"):Connect(function()
	local old = battleGui:GetAttribute("HubChrome") ~= true
	currencyBar.Visible = old
	for _, side in { campaignButton, summonButton, rewardsButton } do
		side.Visible = old and battleGui:GetAttribute("Tutorial") ~= true
	end
end)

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
	elseif current == "index" then
		heroList.CanvasPosition = Vector2.zero
		open("units")
	elseif current == "units" and editing == "towerTeam" then
		open("tower")
	elseif current == "units" and editing == "bossTeam" then
		open("boss")
	elseif current == "units" and editing == "duoTeam" then
		open("duo")
	elseif current == "units" and editing == "winterTeam" then
		open("winter")
	elseif current == "units" and editing == "weeklyTeam" then
		open("weekly")
	elseif current == "winter" or current == "banner" then
		open("events")
	elseif current == "tower" or current == "boss" or current == "duo" or current == "expeditions" or current == "weekly" then
		open("modes")
	else
		open("campaign")
	end
end

-- Team editing (D-064 saved team per mode, D-065 auto-fill for the campaign)
local function placeSelected(row: string?)
	if not view or not selectedHero then
		return
	end
	local team = { Front = table.clone(view[editing].Front), Back = table.clone(view[editing].Back) }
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
	end
	request(SET_TEAM[editing], team)
end

-- Buttons ------------------------------------------------------------------------------

campaignButton.Activated:Connect(function()
	open("campaign")
end)
summonButton.Activated:Connect(function()
	open("summon")
end)
editTeamButton.Activated:Connect(function()
	editing = "team"
	open("units")
end)
towerTeamButton.Activated:Connect(function()
	editing = "towerTeam"
	open("units")
end)
indexButton.Activated:Connect(function()
	heroList.CanvasPosition = Vector2.zero
	open("index")
end)
modesBack.Activated:Connect(goBack)
towerBack.Activated:Connect(goBack)
towerCard.Activated:Connect(function()
	if not view then
		return
	elseif not view.towerOpen then
		showToast(towerLockText .. " to open the Tower")
		return
	end
	selectedFloor = view.towerBest + 1
	open("tower")
end)
local function openDuo()
	if not view then
		return
	elseif not view.duoOpen then
		showToast(towerLockText .. " to open Duo Tower")
		return
	end
	showBoard = false
	open("duo")
	battleAction:FireServer("duoState")
end
duoCard.Activated:Connect(openDuo)
duoBack.Activated:Connect(goBack)
duoTeamButton.Activated:Connect(function()
	editing = "duoTeam"
	open("units")
end)
leaveButton.Activated:Connect(function()
	battleAction:FireServer("duoLeave")
end)
boardButton.Activated:Connect(function()
	showBoard = true
	duoBoard = nil
	drawDuo()
	battleAction:FireServer("duoBoard")
end)
UIKit.closeButton(boardFrame, function()
	showBoard = false
	drawDuo()
end).Size = UDim2.fromScale(0.1, 0.1) -- the hub shrinks this page on phones, so the X starts bigger
duoClimb.Activated:Connect(function()
	if not view then
		return
	elseif inBattle then
		goBack()
	elseif DuoTower.teamProblem(DuoTower.floor(duoNextFloor()), view.duoTeam) then
		editing = "duoTeam"
		open("units")
	elseif not duoState.partner and duoState.lockedId then
		-- Locked partners: the button invites the partner if they are in this server.
		if Players:GetPlayerByUserId(duoState.lockedId) then
			battleAction:FireServer("duoInvite", duoState.lockedId)
		else
			showToast(tostring(duoState.locked) .. " isn't in this server. Join them from Friends, or wait for them here.")
		end
	elseif not duoState.partner then
		showToast("Tap a player on the left to invite them.")
	elseif not duoState.host then
		showToast(duoState.partner .. " starts the climb.")
	else
		duoResult = ""
		battleAction:FireServer("startDuo")
	end
end)
bossCard.Activated:Connect(function()
	if not view then
		return
	elseif not view.bossOpen then
		showToast(bossLockText .. " to open the Boss Challenge")
		return
	end
	open("boss")
end)
bossBack.Activated:Connect(goBack)
function Exp.open()
	if not view then
		return
	elseif not view.expeditionsOpen then
		showToast(Exp.lockText .. " to open Expeditions")
		return
	end
	Exp.result = ""
	open("expeditions")
	request("get") -- fresh board, in case the day changed while the hub was open
end
Exp.card.Activated:Connect(Exp.open)
Exp.back.Activated:Connect(goBack)
Exp.request = function(action: string, arg: any): { [string]: any }?
	local res = request(action, arg)
	if res and res.ok and action == "expeditionCollect" and res.result then
		Exp.result = "Collected " .. Exp.payParts(res.result)
		showToast(Exp.result)
		Exp.draw()
	end
	return res
end
task.spawn(function()
	while true do
		task.wait(1)
		if current == "expeditions" and panelOpen() then
			Exp.clocks()
		elseif current == "tower" and panelOpen() then
			Exp.tickTowerClock()
		elseif current == "duo" and panelOpen() then
			Exp.tickDuoClock()
		elseif current == "summon" and panelOpen() and Exp.featuredUntil then
			if workspace:GetServerTimeNow() >= Exp.featuredUntil then
				redraw() -- the hour turned: show the new featured heroes
			else
				Exp.tickFeatured()
				if styled then
					styled.tickFeatured()
				end
			end
		end
	end
end)
bossTeamButton.Activated:Connect(function()
	editing = "bossTeam"
	open("units")
end)
-- Replay fights the boss again after every win until it is switched off or the team loses.
replayButton.Activated:Connect(function()
	replayOn = not replayOn
	battleAction:FireServer("setReplay", replayOn)
	showToast(if replayOn then "Replay is on. Auto is on too, so it plays by itself." else "Replay is off. The current fight will be the last one.")
	drawBoss()
end)
bossFight.Activated:Connect(function()
	if inBattle then
		goBack()
	elseif view and #view.bossTeam.Front + #view.bossTeam.Back == 0 then
		editing = "bossTeam"
		open("units")
	else
		bossResult = ""
		battleAction:FireServer("startBoss")
	end
end)
climbButton.Activated:Connect(function()
	if not view then
		return
	elseif inBattle then
		goBack()
	elseif selectedFloor ~= view.towerBest + 1 then
		selectedFloor = view.towerBest + 1
		drawTower()
	elseif Tower.teamProblem(Tower.floor(selectedFloor), view.towerTeam) then
		editing = "towerTeam"
		open("units")
	else
		towerResult = ""
		battleAction:FireServer("startTower")
	end
end)
unitsBack.Activated:Connect(goBack)
summonBack.Activated:Connect(goBack)
fightButton.Activated:Connect(function()
	if inBattle then
		goBack()
	elseif view and #view.team.Front + #view.team.Back > 0 then
		require(script.Parent:WaitForChild("StoryScene")).start(view, selectedStage, function(index: number)
			lastResult = ""
			battleAction:FireServer("start", index)
		end)
	else
		editing = "team"
		open("units")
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
do
	-- Both entry points use the original server request. Keep the inline history
	-- available after dismissal and on clients without editable image memory.
	-- featured = the featured heroes the player was shown; the server refuses if they have changed since.
	local function pull(count: number, featured: { [string]: string }?)
		local res = request("summon", { count = count, featured = featured or Featured.current(workspace:GetServerTimeNow()) })
		if res and res.ok then
			summonResults = res.result
			redraw()
		end
		return res
	end
	local function reveal(count: number, featured: { [string]: string }?): any
		local res = pull(count, featured)
		if res and res.ok then
			local ok, reason = pcall(function()
				local screen = require(script.Parent:WaitForChild("SummonResults")) :: any
				screen.show(res.result, pull)
			end)
			if not ok then warn("Using the standard summon grid", reason) end
		end
		return res
	end
	summonFromHub = reveal
	summonOne.Activated:Connect(function() reveal(1, Exp.featured) end)
	summonTen.Activated:Connect(function() reveal(10, Exp.featured) end)
end
-- The Rewards page (RewardsUI.client.luau) holds daily tasks, the login calendar and offline rewards.
rewardsButton.Activated:Connect(function()
	local rewardsGui = gui.Parent and gui.Parent:FindFirstChild("RewardsGui")
	local openRewards = rewardsGui and rewardsGui:FindFirstChild("OpenRewards")
	if openRewards and openRewards:IsA("BindableFunction") then
		task.spawn(function()
			openRewards:Invoke("daily")
		end)
		return
	end
	local res = request("claimOffline")
	if res and res.ok and res.result then
		showToast(string.format("Collected %d %s and %d XP (%d min away)", res.result.gold, NAMES.gold, res.result.xp, res.result.minutes) .. (if res.result.joined then "  " .. Exp.joinedText(res.result.joined) else ""))
	end
end)

-- The Modes and Units buttons live in the battle screen's left column.
task.spawn(function()
	local unitsNav = battleGui:FindFirstChild("NavUnits", true)
	while not unitsNav do
		task.wait(0.5)
		unitsNav = battleGui:FindFirstChild("NavUnits", true)
	end
	(unitsNav :: TextButton).Activated:Connect(function()
		if current ~= "units" then
			editing = if current == "tower" then "towerTeam"
				elseif current == "boss" then "bossTeam"
				elseif current == "winter" then "winterTeam"
				elseif current == "weekly" then "weeklyTeam"
				else "team"
		end
		open("units")
	end)
	local eventsNav = battleGui:FindFirstChild("NavEvents", true)
	if eventsNav and eventsNav:IsA("TextButton") then
		eventsNav.Activated:Connect(function()
			open("events")
		end)
	end
	local modesNav = battleGui:FindFirstChild("NavModes", true);
	(modesNav :: TextButton).Activated:Connect(function()
		open("modes")
	end)
end)

-- Events buttons (a function, so no new locals in the main chunk)
Exp.wireEvents = function()
	local ev = Exp.ev
	local b = ev.buttons
	local EventTower, WeeklyChallenge = ev.EventTower, ev.WeeklyChallenge
	local function openEvent(name: string)
		if not view then
			return
		elseif (name == "winter" or name == "banner") and not EventTower.unlocked(ev.event, view.stage, view.campaignDone) then
			showToast(EventTower.lockText(ev.event) .. " to open the " .. ev.event.tower.name .. ".")
			return
		elseif (name == "winter" or name == "banner") and not view.winterOpen then
			showToast("The " .. ev.event.tower.name .. " event is not running right now.")
			return
		elseif name == "weekly" and not view.weeklyOpen then
			showToast("Clear stage " .. Campaign[WeeklyChallenge.UNLOCK_STAGE].name .. " to open the Weekly Challenge.")
			return
		end
		if name == "weekly" then
			ev.showBoard = false
		end
		open(name)
	end
	ev.cards[1].card.Activated:Connect(function() openEvent("winter") end)
	ev.cards[2].card.Activated:Connect(function() openEvent("banner") end)
	ev.open = openEvent -- the Modes page opens the Weekly Challenge here
	for _, back in ev.backs do
		back.Activated:Connect(goBack)
	end
	b.winterTeam.Activated:Connect(function()
		editing = "winterTeam"
		open("units")
	end)
	b.weeklyTeam.Activated:Connect(function()
		editing = "weeklyTeam"
		open("units")
	end)
	local function startWinter(how: string)
		if not view then
			return
		elseif inBattle then
			goBack()
			return
		end
		local floorN = if how == "continue" then ev.run or 1 elseif how == "skip" then EventTower.startFloor(view.winter.best, true) else 1
		if EventTower.teamProblem(EventTower.floor(ev.event, floorN), view.winterTeam) then
			editing = "winterTeam"
			open("units")
			return
		end
		ev.result = ""
		if how ~= "continue" then
			ev.run = nil
		end
		battleAction:FireServer("startWinter", how)
	end
	b.startOne.Activated:Connect(function()
		startWinter(if ev.run then "continue" else "one")
	end)
	b.startSkip.Activated:Connect(function()
		startWinter(if ev.run then "one" else "skip")
	end)
	-- Like the main Summon page: confirm first, then the same reveal screen (SummonResults), with no Repeat
	-- there because its Repeat is priced in gems. The banner keeps the pulls in its row as before.
	local function pull(count: number)
		local res = request("winterSummon", count)
		if res and res.ok then
			ev.pulls = res.result
			redraw()
			local shown = pcall(function()
				local screen = require(script.Parent:WaitForChild("SummonResults")) :: any
				assert(screen.show(res.result, nil))
			end)
			if not shown then
				for _, p in res.result do
					if p.event then
						showToast("You got " .. HeroData[p.id].name .. "!")
					end
				end
			end
		end
	end
	local function ask(count: number)
		if not view then
			return
		end
		local w = view.winter
		ev.ask(count, if count == 10 then w.tenCost else w.pullCost, w.bells, function()
			pull(count)
		end)
	end
	b.pullOne.Activated:Connect(function() ask(1) end)
	b.pullTen.Activated:Connect(function() ask(10) end)
	b.boardToggle.Activated:Connect(function()
		ev.showBoard = not ev.showBoard
		if ev.showBoard then
			ev.board = nil
			battleAction:FireServer("weeklyBoard")
		end
		ev.draw.weekly()
	end)
	b.weeklyFight.Activated:Connect(function()
		if not view then
			return
		elseif inBattle then
			goBack()
		elseif WeeklyChallenge.teamProblem(WeeklyChallenge.week(view.weekly.week), view.weeklyTeam) then
			editing = "weeklyTeam"
			open("units")
		else
			ev.weeklyResult = ""
			battleAction:FireServer("startWeekly")
		end
	end)
	-- An event tower or weekly fight ended.
	Exp.onEventEnd = function(message: { [string]: any })
		local winter = message.mode == "winter"
		local floorName, money = ev.event.tower.floorName, ev.event.currency.many
		local text: string
		if message.result == "win" and winter then
			ev.run = message.nextFloor
			text = string.format("Cleared %s %d!  +%d %s", floorName, message.fight, message.rewards.bells, money)
			if message.rewards.milestone then
				text ..= "\nFloor reward: " .. EventTower.milestoneText(message.rewards.milestone)
			end
		elseif message.result == "win" then
			text = string.format("Won in %d rounds! Check the leaderboard.", message.turns)
		elseif message.result == "quit" then
			ev.run = if winter then nil else ev.run
			text = "You left the battle." .. (if winter then " The run is over; your " .. money .. " are kept." else "")
		else
			ev.run = if winter then nil else ev.run
			text = if winter then string.format("Lost on %s %d. The run is over; your %s are kept.", floorName, message.fight, money) else "Defeat. Try another team for this week's rules."
		end
		if winter then
			ev.result = text
		else
			ev.weeklyResult = text
		end
		if panelOpen() then
			showToast(text)
		else
			task.wait(if message.result == "quit" then 0.4 else 1.6)
		end
		inBattle = false
		if not panelOpen() then
			current = if winter then "winter" else "weekly"
			setCenter("panel")
		end
		while busy do
			task.wait()
		end
		request("get")
		redraw()
	end
end
Exp.wireEvents()

-- Battles ----------------------------------------------------------------------------

-- Roblox disconnects after 20 minutes without input. Well before that, tell the server, which
-- moves the player to a fresh server: a farming player between two fights, anyone else from the hub.
local IDLE_REJOIN = 13 * 60
local idleSent = false
player.Idled:Connect(function(seconds)
	if seconds >= IDLE_REJOIN then
		idleSent = true
		battleAction:FireServer("idle", true)
	end
end)
-- Any input means the player is back, so a rejoin that has not happened yet is called off.
game:GetService("UserInputService").InputBegan:Connect(function()
	if idleSent then
		idleSent = false
		battleAction:FireServer("idle", false)
	end
end)

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	require(Shared.Combat.FightTally).track(message) -- combos and big moments, for the results screen
	if message.type == "duo" then
		local hadInvites = #(duoState.invites or {})
		duoState = message
		if #(message.invites or {}) > hadInvites and not (current == "duo" and panelOpen()) then
			local newest = message.invites[#message.invites]
			showToast(newest.name .. " invited you to Duo Tower. Open Modes to answer.")
		end
		if current == "duo" then
			drawDuo()
		end
		return
	elseif message.type == "duoNote" then
		showToast(message.text)
		return
	elseif message.type == "weeklyBoard" then
		Exp.ev.board = message
		if current == "weekly" then
			Exp.ev.draw.weekly()
		end
		return
	elseif message.type == "duoBoard" then
		duoBoard = message
		if current == "duo" then
			drawDuo()
		end
		return
	end
	if message.type == "start" and message.mode == "boss" then
		replayOn = message.replay
	end
	if message.type == "start" and message.again then
		inBattle = true -- auto replay: leave the player on whatever tab they are using
		if message.mode == "campaign" and typeof(message.fight) == "number" and message.fight ~= selectedStage then
			selectedStage = message.fight -- auto next stage moved on: the stage card follows
			redraw()
		end
	elseif message.type == "replayStopped" then
		inBattle = false
		if not panelOpen() then
			current = if message.mode == "campaign" then "campaign" else "boss"
			setCenter("panel")
		end
		redraw()
	elseif message.type == "start" then
		require(script.Parent:WaitForChild("Results")).close()
		inBattle = true
		local preview = gui:FindFirstChild("PyreShowcase")
		if preview then preview:Destroy() end
		setCenter("battle")
		redraw()
	elseif message.type == "end" and message.mode == "tutorial" then
		local won = message.result == "win"
		task.wait(if won then 1.6 else 0.2)
		inBattle = false
		current = if won then "summon" else "campaign" -- Guard points at the first 10-summon
		setCenter("panel")
		redraw()
	elseif message.type == "end" and (message.mode == "winter" or message.mode == "weekly") then
		Exp.onEventEnd(message)
	elseif message.type == "end" and message.mode == "dailyChallenge" then
		-- The Daily Challenge pays once a day, so the result is a short note, then back to the Modes page.
		local r = message.rewards
		task.wait(1.6)
		inBattle = false
		showToast(if message.result == "win" and r and r.gems
			then string.format("Challenge beaten! +%d %s, +%d %s", r.gems, NAMES.gems, r.gold, NAMES.gold)
			elseif message.result == "win" then "Done for today. A new Daily Challenge comes tomorrow."
			else "Not this time. Try a different team.")
		if not panelOpen() then
			current = "modes"
			setCenter("panel")
		end
		redraw()
	elseif message.type == "end" and message.mode == "echo" then
		-- Echo Duels: EchoDuelsUI.client.luau shows the result; just go back to the hub.
		task.wait(1.6)
		inBattle = false
		if not panelOpen() then
			current = "campaign"
			setCenter("panel")
		end
		redraw()
	elseif message.type == "end" then
		local r = message.rewards
		local tower = message.mode == "tower"
		local boss = message.mode == "boss"
		local duo = message.mode == "duo"
		if boss then
			replayOn = message.replay
		end
		local text: string
		if message.result == "win" and r then
			local parts = { string.format("+%d %s", r.gold, NAMES.gold) }
			if r.xp > 0 then
				table.insert(parts, string.format("+%d XP", r.xp))
			end
			if r.gems > 0 then
				table.insert(parts, string.format("+%d %s", r.gems, NAMES.gems))
			end
			if r.cores > 0 then
				table.insert(parts, string.format("+%d %s", r.cores, NAMES.cores))
			end
			text = string.format("%s!  %s", if boss then "Boss defeated" elseif duo then "Cleared Duo floor " .. message.fight elseif tower then "Cleared floor " .. message.fight else "Victory on " .. Campaign[message.fight].name, table.concat(parts, "  "))
			if boss then
				if r.unlocked then
					text = if r.unlocked == "new" then "You unlocked " .. shardHero.name .. "!" else "You got a copy of " .. shardHero.name .. "!"
				elseif r.shard then
					text = "You got a " .. shardHero.name .. " shard!"
				else
					text ..= "  No shard this time."
				end
			end
			if r.joined then
				text ..= "  " .. Exp.joinedText(r.joined)
			end
		elseif message.result == "quit" then
			text = if duo then "The battle was ended. No rewards this time." else "You surrendered. No rewards this time."
		else
			-- Plain words for kids and new readers: "hero stars", not stage stars (playtest, 2026-12-18).
			text = if message.hitLimit
				then "Defeat. The fight went too long. Level up your heroes, give them more hero stars, or try a different team."
				else "Defeat. Your team needs to be stronger. Level up your heroes, give them more hero stars, or try a different team."
			-- The defeat screen shows team power and buttons to the weakest hero and the party (Results.luau).
			if view and not duo then
				local key = if boss then "bossTeam" elseif tower then "towerTeam" else "team"
				local team = view[key] or view.team
				local owned, Rules = {}, require(Shared.Progression.Rules)
				for _, h in view.heroes do
					owned[h.id] = h
				end
				message.help = {
					team = key,
					power = Rules.teamPower(team, owned),
					recommended = if message.mode == "campaign" then Rules.recommendedPower(message.fight, view.slots) else nil,
					weakest = Rules.weakestHero(team, owned),
				}
				-- The main reason for the loss, from what the fight reported (LossReason.luau).
				local tally = require(Shared.Combat.FightTally).get()
				local _, why = require(Shared.Progression.LossReason).pick({
					hitLimit = message.hitLimit,
					stats = message.stats,
					bigHit = tally.bigHit,
					firstFall = tally.firstFall,
					power = message.help.power,
					recommended = message.help.recommended,
				})
				message.help.reason = why
			end
		end
		local target = if boss then bossResultLabel elseif duo then duoResultLabel elseif tower then towerResultLabel else resultLabel
		target:SetAttribute("OutcomeIcon", if message.result == "win" then "Victory" elseif message.result == "quit" then "End" else "Defeat")
		if boss then
			bossResult = text
		elseif duo then
			duoResult = text
		elseif tower then
			towerResult = text
		else
			if message.result == "win" and message.firstClear and message.fight == #Campaign then
				text ..= "  More chapters coming soon!"
			end
			lastResult = text
		end
		if message.result ~= "quit" then
			require(script.Parent:WaitForChild("Results")).last = { message = message, text = text }
		end
		-- Campaign results get Retry and Next stage buttons (Results.luau). The next stage is open if it is
		-- unlocked already, or this was the first win here (the save is fetched again after the screen).
		if message.mode == "campaign" and message.result ~= "quit" and view and typeof(message.fight) == "number" then
			local onward = message.fight + 1
			local open = onward <= #Campaign and (onward <= view.stage or (message.result == "win" and message.firstClear == true))
			message.nav = { retry = message.fight, next = if open then onward else nil }
		end
		if message.replay then
			-- Another fight is about to start. Only a shard or a new party member is worth a notice.
			if r and (r.shard or r.joined) then
				showToast(text)
			end
			while busy do
				task.wait()
			end
			request("get")
			return
		end
		if panelOpen() then
			showToast(text) -- the player is in a tab, so tell them there
		elseif message.result == "quit" then
			task.wait(0.4)
		elseif not require(script.Parent:WaitForChild("Results")).show(message, text, 1.2) then
			return -- the next fight already started (the Duo partner was faster)
		end
		local jump = require(script.Parent:WaitForChild("Results")).jump -- a button: the weakest hero, the party, or a stage to fight
		if message.mode == "campaign" and message.firstClear and view then
			while busy do
				task.wait() -- a summon may be on screen
			end
			require(script.Parent:WaitForChild("StoryScene")).play(message.fight, "after", view.team)
		end
		inBattle = false
		if jump and jump.units and message.help then
			editing = message.help.team
			open("units")
		elseif not panelOpen() then
			current = if boss then "boss" elseif duo then "duo" elseif tower then "tower" else "campaign"
			setCenter("panel")
		end
		while busy do
			task.wait()
		end
		local res = request("get")
		if res and view and message.firstClear and not boss and not duo then
			if tower then
				selectedFloor = view.towerBest + 1
			else
				selectNewestStage()
			end
		end
		redraw()
		if jump and jump.hero and styled and styled.focus then
			styled.focus(jump.hero)
		end
		if jump and jump.stage and not inBattle then -- Retry or Next stage
			selectedStage = jump.stage
			lastResult = ""
			battleAction:FireServer("start", jump.stage)
		end
		-- Auto next stage and auto replay are run by the server now (CampaignAuto.client.luau, free for everyone).
	end
end)

do
	local saves = 0
	local function dispatch(key: string, arg: any?): any
		if key == "fallback" then -- this page broke in the styled hub: it shows on the plain panels until the player moves on
			if current == "events" then
				current = "campaign"
				redraw()
			end
		elseif key == "back" then
			goBack()
		elseif key == "units" then
			editing = arg or "team"
			if current == "units" and arg then redraw() else open("units") end
		elseif key == "tower" then
			if view and view.towerOpen then
				selectedFloor = view.towerBest + 1
				open("tower")
			end
		elseif key == "boss" then
			if view and view.bossOpen then open("boss") end
		elseif key == "duo" then
			openDuo()
		elseif key == "expeditions" then
			Exp.open()
		elseif key == "weekly" then
			Exp.ev.open("weekly")
		elseif key == "dailyChallenge" then -- the challenge window (RewardsUI), on its own without the Rewards tabs
			local rewards = player.PlayerGui:FindFirstChild("RewardsGui")
			local openRewards = rewards and rewards:FindFirstChild("OpenRewards")
			if openRewards and openRewards:IsA("BindableFunction") then
				task.spawn(function() openRewards:Invoke("challenge") end)
			end
		elseif key == "summonPull" then
			return summonFromHub((arg :: any).count, (arg :: any).featured)
		elseif key == "lastPull" then
			return summonResults
		elseif key == "stage" then
			selectedStage = arg
			redraw()
		elseif key == "fight" then
			if inBattle then goBack()
			elseif view and #view.team.Front + #view.team.Back > 0 then
				require(script.Parent:WaitForChild("StoryScene")).start(view, selectedStage, function(index: number)
					lastResult = ""
					battleAction:FireServer("start", index)
				end)
			else
				editing = "team"
				open("units")
			end
		elseif key == "save" then
			saves += 1
			-- A background refresh may be running; wait for it instead of failing.
			local started = os.clock()
			while busy and os.clock() - started < 3 do
				task.wait()
			end
			return request(SET_TEAM[editing], arg)
		elseif key == "saveLate" then -- a party that could not be saved before leaving the page
			local mine = saves
			task.spawn(function()
				for _ = 1, 10 do
					task.wait(1)
					if saves ~= mine then
						return -- a newer party was saved meanwhile
					end
					if not busy and request(SET_TEAM[arg.which], arg.team) then
						return
					end
				end
			end)
		elseif key == "levelUp" or key == "starUp" or key == "buyCopy" or key == "evolve" or key == "reset" or key == "claimOffline" or key == "claimChest" then
			return request(key, arg)
		else
			open(key)
		end
		return nil
	end
	local ok, screen = pcall(function()
		return (require(script.Parent:WaitForChild("HubView")) :: any).new(player, dispatch, battleGui, {tower = towerPanel, boss = bossPanel, duo = duoPanel, expeditions = Exp.panel, events = Exp.ev.panels.events, winter = Exp.ev.panels.winter, banner = Exp.ev.panels.banner, weekly = Exp.ev.panels.weekly})
	end)
	if ok then styled = screen else warn("Using standard hub panels", screen) end
end
-- The dev panel (DevUI.client.luau) asks for a normal summon or fresh data here.
do
	local control = Instance.new("BindableFunction")
	control.Name = "DevControl"
	control.OnInvoke = function(what: string, arg: any): any
		while busy do
			task.wait()
		end
		if what == "summon" then
			return summonFromHub(arg)
		end
		request("get")
		if what == "stage" then
			selectNewestStage()
		end
		redraw()
		return view
	end
	control.Parent = gui
end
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
	selectNewestStage()
	redraw()
	-- The loading screen (src/first/Loading) waits for the hub, and the hub waits for it: the pieces slide in
	-- when it says "home", and the first battle starts once it has gone.
	local hub: any = view
	player:SetAttribute("HubReady", if hub.stage > 1 or hub.campaignDone then "back" else "new")
	while player:GetAttribute("Loading") == "on" do
		player:GetAttributeChangedSignal("Loading"):Wait()
	end
	if player:GetAttribute("Loading") == "home" and styled and styled.entrance then
		styled.entrance()
	end
	while player:GetAttribute("Loading") do
		player:GetAttributeChangedSignal("Loading"):Wait()
	end
	battleAction:FireServer("ready") -- starts the guided first battle for a new player
	while true do
		task.wait(60)
		if not inBattle then
			request("get")
		end
	end
end)
