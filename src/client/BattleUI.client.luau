--!strict
-- Combat-test battle screen, laid out from Earl's sketch (D-059, D-060):
--   stage name + info on top, settings top-left, Modes/Units/Social on the left,
--   Events on the right, battlefield in the middle, heroes + ability dots along the bottom.
-- Pyre, Tracker, Warden, Stoker, Herbalist, Brawler, Skater, Sniper, Alchemist, Frost Knight, Grunt and Guard use sprite art. Other units retain their prototype shapes. The server decides everything (D-069);
-- this script only draws the fight and sends choices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local Effects = require(Combat:WaitForChild("Effects"))
-- Equipped shop looks (effect colors, name color, card frame). They only change colors on this screen.
local Looks = require(script.Parent:WaitForChild("Shop"):WaitForChild("Looks"))
local function effectColor(name: string): Color3
	return Looks.effectColor(name, Effects.Info[name].color)
end
local HeroData = require(Combat:WaitForChild("HeroData"))
local EnemyData = require(Combat:WaitForChild("EnemyData"))
local Evolutions = require(Combat:WaitForChild("Evolutions"))
local Story = require(Combat.Parent:WaitForChild("Progression"):WaitForChild("Story"))

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local FloatText = require(script.Parent:WaitForChild("FloatText"))
local Fields = require(script.Parent:WaitForChild("Battlefields"))
local HeroArt = require(script.Parent:WaitForChild("HeroArt"))
local Shortlist = require(script.Parent:WaitForChild("ShortlistArt"))
local visuals = table.clone(HeroArt)
for id,art in Shortlist.enemies do visuals[id]=art end
visuals.Grunt = require(script.Parent:WaitForChild("GruntArt")) -- enemy art is only used in battle
-- Heroes whose moves need special handling below.
local Pyre = HeroArt.Pyre
local Guard = HeroArt.Guard
local Duelist = HeroArt.Duelist
local Riftwalker = HeroArt.Riftwalker
local StormCaller = HeroArt.StormCaller
local Drummer = HeroArt.Drummer
local Beekeeper = HeroArt.Beekeeper
local Acrobat = HeroArt.Acrobat
local FrostKnight = HeroArt.FrostKnight
local Alchemist = HeroArt.Alchemist
local Sniper = HeroArt.Sniper
local Skater = HeroArt.Skater
local Brawler = HeroArt.Brawler
local Herbalist = HeroArt.Herbalist
local Stoker = HeroArt.Stoker
local Warden = HeroArt.Warden
local function hasArt(id: string): boolean
	return visuals[id] ~= nil and visuals[id].ready
end
local Keywords = require(script.Parent:WaitForChild("Keywords"))
local COLORS = UIKit.COLORS
local RARITY_COLORS = UIKit.RARITY_COLORS
local make = UIKit.make
local corner = UIKit.corner
local label = UIKit.label
local button = UIKit.button

local PYRE_BATTLE_SCALE = 1.39 * 1.5

-- evo: the unit's evolution, so an evolved hero shows its own numbers and passive.
local function defFor(defId: string, evo: string?)
	local def = HeroData[defId]
	if def and evo then
		return Evolutions.def(def, evo)
	end
	return def or EnemyData[defId]
end

-- Screen layout --------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "RiftfallGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
-- The picture fills the whole screen. Everything else goes on the stage, which never stretches.
local backdrop = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BorderSizePixel = 0 }, nil)
backdrop.Parent = gui
UIKit.battlefield(backdrop)
local root = UIKit.stage(gui)
root.ZIndex = 2
-- Menus sit on the same picture, dimmed, so the battlefield is always the home of the game.
local dim = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = -4 })
dim.Parent = backdrop

-- Moonfall battle banner. Text and portraits stay live over one shared decorative atlas.
local fightNote = ""
local banner = make("Frame", {
	Name = "BattleHeader", Visible = false, BackgroundTransparency = 1,
	Position = UDim2.fromScale(0.255, 0.006), Size = UDim2.fromScale(0.49, 0.129),
})
banner.Parent = root

-- Use the same packed RGBA format as InterfaceArt. Keep gameplay legible if image memory is full.
local function loadMoonfall(): Content
	local encoding = game:GetService("EncodingService")
	local source = assert(script.Parent:FindFirstChild("MoonfallAtlas")) :: ModuleScript
	local data = encoding:Base64Decode(buffer.fromstring(require(source)))
	local pixels = encoding:DecompressBuffer(data, Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(1024, 208)
	local image = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Battle banner"))
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return Content.fromObject(image)
end
local hasTrim, trim = pcall(loadMoonfall)
local function decoration(parent: Frame, name: string, x: number, y: number, w: number, h: number): ImageLabel
	local art = make("ImageLabel", {
		Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ImageContent = trim, ImageRectOffset = Vector2.new(x, y), ImageRectSize = Vector2.new(w, h),
	})
	art.Parent = parent
	return art
end

local crown = make("Frame", {
	Name = "Crown", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.55), ZIndex = 2,
})
crown.Parent = banner
if hasTrim then
	decoration(crown, "Canopy", 0, 0, 1024, 92)
	local crest = decoration(crown, "Moonfall", 646, 98, 200, 70)
	crest.AnchorPoint = Vector2.new(0.5, 0)
	crest.Position = UDim2.fromScale(0.5, -0.025)
	crest.Size = UDim2.fromScale(0.24, 0.47)
	crest.ScaleType = Enum.ScaleType.Fit
else
	corner(0.15).Parent = crown
	UIKit.panel(crown)
end

local stageName = label({
	Name = "StageName", Text = "Riftfall", FontFace = UIKit.TITLE_FONT, Outline = false,
	Position = UDim2.fromScale(0.237, 0.435), Size = UDim2.fromScale(0.526, 0.455),
	TextColor3 = COLORS.text, MaxText = 29, ZIndex = 3,
})
stageName.Parent = crown
local stageInfo = label({
	Name = "Round", Text = "", TextColor3 = COLORS.active, Outline = false,
	Position = UDim2.fromScale(0.792, 0.5), Size = UDim2.fromScale(0.155, 0.364),
	FontFace = UIKit.TITLE_FONT, MaxText = 21, ZIndex = 3,
})
stageInfo.Parent = crown
local modifier = label({
	Name = "FightRule", Text = "", TextColor3 = COLORS.text, MaxText = 17, Outline = false,
	Position = UDim2.fromScale(0.038, 0.437), Size = UDim2.fromScale(0.924, 0.155),
	BackgroundColor3 = COLORS.inset, BackgroundTransparency = 0, BorderSizePixel = 0, Visible = false,
})
modifier.Parent = banner
local turnStrip = make("Frame", {
	Name = "TurnOrder", BackgroundTransparency = 1,
	Position = UDim2.fromScale(0.034, 0.495), Size = UDim2.fromScale(0.932, 0.505),
}, {
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Top,
	}),
})
turnStrip.Parent = banner

local function diamond(parent: GuiObject, x: number, y: number, size: number): Frame
	local gem = make("Frame", {
		Name = "Diamond", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y),
		SizeConstraint = Enum.SizeConstraint.RelativeYY, Size = UDim2.fromScale(size, size),
		Rotation = 45, BackgroundColor3 = COLORS.active, BorderSizePixel = 0, ZIndex = 4,
	})
	gem.Parent = parent
	return gem
end

do
	local function rule(): Frame
		local line = make("Frame", {
			Name = "GoldRule", BackgroundColor3 = COLORS.active, BackgroundTransparency = 0.25,
			BorderSizePixel = 0, ZIndex = 3,
		})
		line.Parent = crown
		return line
	end
	local left, right = rule(), rule()
	local a, b = diamond(crown, 0, 0.67, 0.093), diamond(crown, 1, 0.67, 0.093)
	local function fit()
		local width = crown.AbsoluteSize.X
		local inset = stageName.TextBounds.X * 0.5 + width * 0.029
		local x1, x2 = width * 0.5 - inset, width * 0.5 + inset
		local stop = width * 0.846 - stageInfo.TextBounds.X * 0.5
		local y = 0.67
		left.Position = UDim2.new(0.061, 0, y, 0)
		left.Size = UDim2.fromOffset(math.max(0, x1 - width * 0.061), UIKit.px(1.6))
		right.Position = UDim2.new(0, x2, y, 0)
		right.Size = UDim2.fromOffset(math.max(0, stop - x2), UIKit.px(1.6))
		a.Position, b.Position = UDim2.new(0, x1, y, 0), right.Position
	end
	stageName:GetPropertyChangedSignal("TextBounds"):Connect(fit)
	stageInfo:GetPropertyChangedSignal("TextBounds"):Connect(fit)
	crown:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

-- Phones: the hub's top row is wider there, so the banner fits between Social and the gold (HubView measures them).
local function placeBanner()
	local left, right = 0.255, 0.745
	local from, to = gui:GetAttribute("TopRowFrom"), gui:GetAttribute("TopRowTo")
	local width = root.AbsoluteSize.X
	if UIKit.isPhone() and from and to and width > 0 then
		left = math.max(left, (from - root.AbsolutePosition.X) / width + 0.004)
		right = math.min(right, (to - root.AbsolutePosition.X) / width - 0.004)
	end
	banner.Position = UDim2.fromScale(left, 0.006)
	banner.Size = UDim2.fromScale(math.max(0.2, right - left), banner.Size.Y.Scale)
end
gui:GetAttributeChangedSignal("TopRowFrom"):Connect(placeBanner)
gui:GetAttributeChangedSignal("TopRowTo"):Connect(placeBanner)
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeBanner)
placeBanner()

local function setRound(round: number)
	banner.Visible = true
	local hasRule = fightNote ~= ""
	banner.Size = UDim2.fromScale(banner.Size.X.Scale, if hasRule then 0.149 else 0.129)
	crown.Size = UDim2.fromScale(1, if hasRule then 0.469 else 0.55)
	stageInfo.Text = string.format("Round %d", math.max(1, round))
	modifier.Text, modifier.Visible = fightNote, hasRule
	turnStrip.Position = UDim2.fromScale(0.034, if hasRule then 0.592 else 0.495)
	turnStrip.Size = UDim2.fromScale(0.932, if hasRule then 0.408 else 0.505)
end

local slots: {Frame} = {}
local function clearTurns()
	for _, slot in slots do slot:Destroy() end
	table.clear(slots)
end

local function drawTurn(i: number, unit: {[string]: any}, count: number)
	local first = i == 1
	local ally = unit.side == "P"
	local key = unit.defId .. ":" .. unit.side .. ":" .. unit.name .. ":" .. tostring(unit.slot)
	local slot = slots[i]
	if not slot or slot:GetAttribute("Occupant") ~= key then
		if slot then slot:Destroy() end
		slot = make("Frame", {
			Name = "Turn" .. i, LayoutOrder = i, BackgroundTransparency = 1, BorderSizePixel = 0,
		})
		if hasTrim then
			local column = (if first then 2 else 0) + (if ally then 0 else 1)
			decoration(slot, "Shield", column * 160, 96, 160, 112)
		else
			slot.BackgroundTransparency = 0
			slot.BackgroundColor3 = if ally then Color3.fromHex("264371") else Color3.fromHex("743346")
			corner(0.12).Parent = slot
			UIKit.outline(if first then 3 else 1, COLORS.active).Parent = slot
		end
		slot:SetAttribute("Occupant", key)
		local face = make("Frame", {
			Name = "Portrait", BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2,
			Position = UDim2.fromScale(0.078, 0.046), Size = UDim2.fromScale(0.844, 0.754),
		})
		face.Parent = slot
		local portrait = if hasArt(unit.defId) then (Shortlist.forUnit(unit) or visuals[unit.defId]).icon(face, 0, 1.1) else nil
		if not portrait then
			label({ Name = "UnitName", Text = unit.name, Size = UDim2.fromScale(1, 1),
				TextWrapped = true, MaxText = 16 }).Parent = face
		end
		if first then
			local active = diamond(slot, 0.5, 0.854, 0.191)
			UIKit.outline(1.8, COLORS.outline).Parent = active
			diamond(active, 0.5, 0.5, 0.61).BackgroundColor3 = COLORS.panel
		end
		slot.Parent = turnStrip
		slots[i] = slot
	end
	slot.Size = UDim2.fromScale(1 / math.max(8, count), 1)
end

-- Top-left settings
local settingsButton = button({ Position = UDim2.fromScale(0.01, 0.015), Size = UDim2.fromScale(0.07, 0.06), Text = "", Icon = "Settings", IconSide = "Only" })
settingsButton.Parent = root
-- Shop and Social sit beside Settings, as in the hub's top row (applyTopbar places all three).
local shopTop = button({ Name = "TopShop", Position = UDim2.fromScale(0.09, 0.015), Size = UDim2.fromScale(0.07, 0.06), Text = "", Icon = "Shop", IconSide = "Only" })
shopTop.Parent = root
local socialTop = button({ Name = "TopSocial", Position = UDim2.fromScale(0.17, 0.015), Size = UDim2.fromScale(0.07, 0.06), Text = "", Icon = "Social", IconSide = "Only" })
socialTop.Parent = root

-- Left column: Modes / Units, as in the hub. On touch it collapses into one Menu button (D-060).
local leftColumn = make("Frame", {
	Position = UDim2.fromScale(0.01, 0.16),
	Size = UDim2.fromScale(0.1, 0.33),
	BackgroundTransparency = 1,
}, { make("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }) })
leftColumn.Parent = root
do
	local left = UIKit.ribbon(root, "LeftRibbon", leftColumn.Position, UDim2.fromScale(0.1,0.32), 2, false, 0)
	local right = UIKit.ribbon(root, "RightRibbon", UDim2.fromScale(0.89,0.168), UDim2.fromScale(0.1,0.53), 4, false, 0)
	local function follow()
		left.Visible = leftColumn.Visible
		left.Position = leftColumn.Position
		right.Visible = gui:GetAttribute("Tutorial") ~= true
	end
	leftColumn:GetPropertyChangedSignal("Visible"):Connect(follow)
	leftColumn:GetPropertyChangedSignal("Position"):Connect(follow)
	gui:GetAttributeChangedSignal("Tutorial"):Connect(follow)
	follow()
end
local navButtons = {}
for _, name in { "Modes", "Units" } do
	local b = button({
		Size = UDim2.fromScale(1, 0.485),
		LayoutOrder = if name == "Units" then 2 else 1,
		Text = name,
		Icon = name,
		BackgroundColor3 = if name == "Modes" then COLORS.red else COLORS.blue,
	})
	b.Name = "Nav" .. name
	b.Parent = leftColumn
	table.insert(navButtons, b)
end
local menuButton = button({ Position = UDim2.fromScale(0.01, 0.16), Size = UDim2.fromScale(0.08, 0.08), Text = "Menu", Icon = "Menu", IconSide = "Left", Visible = false })
menuButton.Parent = root

-- Right: Events
local eventsButton = button({ Position = UDim2.fromScale(0.89, 0.18), Size = UDim2.fromScale(0.1, 0.11), Text = "Events", Icon = "Events", BackgroundColor3 = COLORS.orange })
eventsButton.Name = "NavEvents"
eventsButton.Parent = root

-- Short notices. They take over the log line's spot while they show, so nothing is covered.
-- The hub sends its notices here through the "Toast" attribute. They get their own screen layer,
-- because the hub (display order 12) covers this one.
local noticeGui = make("ScreenGui", { Name = "RiftfallNotices", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 13 })
local toast = label({
	Position = UDim2.fromScale(0.13, 0.73),
	Size = UDim2.fromScale(0.74, 0.05),
	Text = "",
	TextColor3 = COLORS.ready,
	MaxText = 18,
	BackgroundColor3 = COLORS.panel,
})
corner(0.3).Parent = toast
toast.Parent = UIKit.stage(noticeGui)
local toastId = 0
local function showToast(text: string)
	toast.Text = text
	toastId += 1
	local id = toastId
	task.delay(2.4, function()
		if toastId == id then
			toast.Text = ""
		end
	end)
end
-- The hub handles Modes and Units. Shop and Social open the same windows as the hub's top row.
shopTop.Activated:Connect(function()
	local shop = player.PlayerGui:FindFirstChild("RiftfallShop")
	local open = shop and shop:FindFirstChild("OpenFromHub")
	if open and open:IsA("BindableEvent") then
		open:Fire()
	end
end)
socialTop.Activated:Connect(function()
	local open = player.PlayerGui:FindFirstChild("OpenSocial")
	if open and open:IsA("BindableEvent") then
		open:Fire() -- friends and guilds window (SocialUI)
	end
end)
settingsButton.Activated:Connect(function() -- SettingsUI.client.luau draws the window
	local open = script.Parent:FindFirstChild("OpenSettings") :: BindableEvent?
	if open then
		open:Fire()
	end
end)

-- Center: battlefield
local battlefield = make("Frame", {
	Position = UIKit.CENTER_POSITION,
	Size = UIKit.CENTER_SIZE,
	BackgroundTransparency = 1, -- the picture behind the whole screen shows through
	ClipsDescendants = false,
})
battlefield.Parent = root

-- Plain-language log line under the battlefield (pillar 3: readable at a glance)
local logLabel = label({
	Position = UDim2.fromScale(0.13, 0.73),
	Size = UDim2.fromScale(0.74, 0.05),
	Text = "",
	TextColor3 = COLORS.text,
	MaxText = 20,
})
logLabel.Parent = root
-- In a battle, messages sit in the open ground between the two front lines, clear of every
-- unit's name, HP bar and effects. In menus, notices sit on a dark plate under the page.
-- Larger text (Settings > Display > Text size) makes this box wider and taller; its bottom edge stays put.
local function placeLog()
	local scale = UIKit.textScale()
	logLabel.Size = UDim2.fromScale(0.19 * scale, 0.12 * scale)
	logLabel.Position = UDim2.fromScale(0.5 - 0.095 * scale, 0.765 - 0.12 * scale) -- grows upward, clear of the hero bar
end
placeLog()
local function placeToast()
	local inBattle = gui:GetAttribute("Center") == "battle"
	toast.Position = if inBattle then logLabel.Position else UDim2.fromScale(0.16, 0.885)
	toast.Size = if inBattle then logLabel.Size else UDim2.fromScale(0.55, 0.055)
	toast.BackgroundTransparency = if inBattle or toast.Text == "" then 1 else 0.1
end
gui:GetAttributeChangedSignal("Center"):Connect(placeToast)
placeToast()
require(script.Parent:WaitForChild("Settings")).changed:Connect(function(key)
	if key == "textSize" then
		placeLog()
		placeToast()
	end
end)
toast:GetPropertyChangedSignal("Text"):Connect(function()
	placeToast()
	logLabel.Visible = toast.Text == "" and gui:GetAttribute("Tutorial") ~= true
end)
gui:GetAttributeChangedSignal("Toast"):Connect(function()
	local text = gui:GetAttribute("Toast")
	if typeof(text) == "string" and text ~= "" then
		gui:SetAttribute("Toast", "")
		showToast(text)
	end
end)

-- Bottom bar: Units + Abilities. A little taller than the side buttons so each portrait fits a health
-- bar and big ability buttons (Gabr). It ends where the side buttons end.
local BAR_Y, BAR_H = 0.77, 0.215
local bottomBar = make("Frame", {
	Position = UDim2.fromScale(0.13, BAR_Y),
	Size = UDim2.fromScale(0.62, BAR_H),
}, {
	corner(0.085),
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0.015, 0),
	}),
})
UIKit.plate(bottomBar) -- the hub's sidebar look
bottomBar.Parent = root

local attackButton = button({
	Name = "AttackButton",
	Position = UDim2.fromScale(0.765, 0.795),
	Size = UDim2.fromScale(0.105, 0.085),
	Text = "Attack",
	Icon = "Attack",
	IconSide = "Left",
	BackgroundColor3 = COLORS.red,
	Visible = false,
})
attackButton.Parent = root
local autoButton = button({ Position = UDim2.fromScale(0.765, 0.895), Size = UDim2.fromScale(0.105, 0.085), Text = "Auto: OFF", Icon = "Auto", IconSide = "Left" })
autoButton.Parent = root
local speedButton = button({ Position = UDim2.fromScale(0.88, 0.895), Size = UDim2.fromScale(0.105, 0.085), Text = "Speed: 1x", Icon = "Speed", IconSide = "Left" })
speedButton.Parent = root
local endButton = button({ Position = UDim2.fromScale(0.88, 0.795), Size = UDim2.fromScale(0.105, 0.085), Text = "Surrender", Icon = "End", IconSide = "Left", Visible = false })
endButton.Parent = root

-- The old side buttons and fight controls. The hub draws its own frame over a fight (HubView, "battle" page)
-- and sets HubChrome; these show only if that frame could not be drawn.
local oldChrome = make("Frame", { Name = "OldChrome", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 })
oldChrome.Parent = root
for _, o in { settingsButton, shopTop, socialTop, leftColumn, menuButton, eventsButton, attackButton, autoButton, speedButton, endButton, root:FindFirstChild("LeftRibbon"), root:FindFirstChild("RightRibbon") } :: { any } do
	o.Parent = oldChrome
end
gui:GetAttributeChangedSignal("HubChrome"):Connect(function()
	oldChrome.Visible = gui:GetAttribute("HubChrome") ~= true
end)
endButton:GetPropertyChangedSignal("Visible"):Connect(function()
	gui:SetAttribute("CanSurrender", endButton.Visible) -- the hub's Surrender button follows this one
end)
attackButton:GetPropertyChangedSignal("Visible"):Connect(function()
	gui:SetAttribute("CanAttack", attackButton.Visible) -- and its Attack button this one
end)

-- In the guided first battle (Tutorial.client.luau) Guard fills the right side, so the side buttons
-- go away and the fight's controls move left.
gui:GetAttributeChangedSignal("Tutorial"):Connect(function()
	local guided = gui:GetAttribute("Tutorial") == true
	autoButton.Visible = not guided
	speedButton.Visible = not guided
	settingsButton.Visible = not guided
	shopTop.Visible = not guided
	socialTop.Visible = not guided
	logLabel.Visible = not guided
	eventsButton.Visible = not guided
	bottomBar.Position = UDim2.fromScale(if guided then 0.02 else 0.13, BAR_Y)
	bottomBar.Size = UDim2.fromScale(if guided then 0.5 else 0.62, BAR_H)
	attackButton.Position = UDim2.fromScale(if guided then 0.535 else 0.765, 0.795)
end)
-- While the tutorial shows a line to read, the team bar slides below the screen so the speech box has
-- the bottom to itself, and comes back for the next move.
gui:GetAttributeChangedSignal("TutorialTalk"):Connect(function()
	local away = gui:GetAttribute("TutorialTalk") == true
	local x = bottomBar.Position.X.Scale
	TweenService:Create(bottomBar, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(x, if away then 1.08 else BAR_Y) }):Play()
end)

-- Hero card (D-065). It takes the battlefield's place while it is open.
local cardPopup = make("Frame", {
	Position = UIKit.CENTER_POSITION,
	Size = UIKit.CENTER_SIZE,
	BackgroundColor3 = COLORS.panel,
	Visible = false,
	ZIndex = 30,
}, { corner(0.06), UIKit.outline(4), UIKit.shade(0.75) })
cardPopup.Parent = root
local cardArt = make("Frame", {
	Name = "PyrePreview", BackgroundTransparency = 1, Visible = false, ZIndex = 31,
	Position = UDim2.fromScale(0, 0.05), Size = UDim2.fromScale(0.35, 0.78),
})
cardArt.Parent = cardPopup

local cardText = make("TextLabel", {
	Position = UDim2.fromScale(0.05, 0.04),
	Size = UDim2.fromScale(0.9, 0.82),
	BackgroundTransparency = 1,
	TextColor3 = COLORS.text,
	Font = Enum.Font.BuilderSans,
	RichText = true,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextScaled = true,
	ZIndex = 31,
}, { UIKit.textCap(24) })
cardText.Parent = cardPopup
Keywords.attach(cardText)
UIKit.closeButton(cardPopup, function()
	gui:SetAttribute("Center", "battle")
end)

-- State ----------------------------------------------------------------------------

local snapshot: { [string]: any }? = nil
local unitById: { [string]: { [string]: any } } = {}
local cards: { [string]: { [string]: any } } = {}
local portraits: { [string]: { [string]: any } } = {}
local awaitingUnit: string? = nil
local focusId: string? = nil -- manual play: the enemy our heroes prefer (the server confirms it)
local canFocus = false
local readyList: { number } = {}
local autoOn = false
local fighting = false
local you: number? = nil -- Duo Tower: which of the two teams is ours (1 or 2); nil in other modes
local partnerName = ""
local timerToken = 0 -- the Duo turn countdown only updates the turn it was started for

-- What the middle of the screen shows: "battle", "card" (a hero card) or "panel" (a hub tab).
-- The hub script reads and sets the same attribute.
gui:SetAttribute("Center", "panel")

local function clearBattle()
	for _, card in cards do
		card.frame:Destroy()
	end
	cards = {}
	for _, p in portraits do
		p.frame:Destroy()
	end
	portraits = {}
	clearTurns()
	banner.Visible = false
	cardArt:ClearAllChildren()
	bottomBar.Visible = false
	snapshot = nil
	unitById = {}
	stageName.Text = "Riftfall"
	stageInfo.Text = ""
	logLabel.Text = ""
end

local function refreshCenter()
	local center = gui:GetAttribute("Center")
	battlefield.Visible = center == "battle"
	dim.Visible = center ~= "battle"
	cardPopup.Visible = center == "card"
	if center == "panel" and not fighting then
		clearBattle() -- the fight is over and the player has moved on
	end
end
gui:GetAttributeChangedSignal("Center"):Connect(refreshCenter)
refreshCenter()

local function nameOf(id: string?): string
	if id and unitById[id] then
		local u = unitById[id]
		return (if u.side == "E" then "enemy " else "") .. u.name
	end
	return "?"
end

-- Hero card text
local function showCard(defId: string, unit: { [string]: any }?)
	local def = defFor(defId, if unit then unit.evo else nil)
	if not def or not fighting then
		return
	end
	-- In the guided first battle the tutorial's covers sit above this screen and would hide the
	-- card's Close button, so a stray tap on a portrait or an ability that isn't ready yet would
	-- leave the player stuck behind an open card.
	if gui:GetAttribute("Tutorial") == true then
		return
	end
	local lines = {}
	local rarityColor = RARITY_COLORS[def.rarity] or COLORS.muted
	table.insert(
		lines,
		string.format(
			'<b>%s</b>  <font color="#%s">%s</font>%s',
			if unit then unit.name else def.name,
			rarityColor:ToHex(),
			def.rarity,
			if def.class then "  " .. def.class else ""
		)
	)
	if unit then
		table.insert(lines, string.format("Health %d / %d   Attack %d   Speed %d", unit.hp, unit.maxHp, unit.atk, unit.spd))
	else
		table.insert(lines, string.format("Health %d   Attack %d   Speed %d", def.hp, def.atk, def.spd))
	end
	table.insert(lines, "")
	table.insert(lines, "<b>Attack:</b> Hit an enemy for 100% of my attack.")
	table.insert(lines, "<b>Passive:</b> " .. Keywords.mark(Effects.passiveText(def.passive, unit and unit.stars)))
	for i, ability in def.abilities do
		local cd = if unit and unit.cooldowns[i] and unit.cooldowns[i] > 0 then string.format(" (ready in %d)", unit.cooldowns[i]) elseif unit and unit.blocked and unit.blocked[i] then " (no use right now)" else " (ready)"
		table.insert(lines, string.format("<b>%s</b> [cooldown %d]%s: %s", ability.name, ability.cooldown, if unit then cd else "", Keywords.mark(ability.text)))
	end
	if def.rowBuffText ~= "" then
		table.insert(lines, "")
		table.insert(lines, string.format("<b>Suggested row:</b> %s. %s", def.row, def.rowBuffText))
		if unit then
			table.insert(lines, if unit.rowBuffActive then "Row buff: active" else "Row buff: not active in this row")
		end
	end
	-- With larger text on a phone, the words get the whole card instead of sharing it with the picture.
	local roomy = UIKit.textScale() > 1 and gui.AbsoluteSize.Y < 600
	local withArt = hasArt(defId) and not roomy
	cardArt:ClearAllChildren()
	if withArt then
		local art=if unit then (Shortlist.forUnit(unit) or visuals[defId]) else visuals[defId]
		art.actor(cardArt,1.12)
	end
	cardArt.Visible = withArt
	cardText.Position = UDim2.fromScale(if withArt then 0.36 else 0.05, 0.04)
	cardText.Size = UDim2.fromScale(if withArt then 0.56 else 0.87, 0.82) -- clear of the X
	cardText.Text = table.concat(lines, "\n")
	UIKit.skillStrip(cardPopup, if HeroData[defId] then def else nil, UDim2.fromScale(0.02, 0.87), UDim2.fromScale(0.30, 0.10), 32)
	local strip=cardPopup:FindFirstChild("SkillStrip")
	local hero=Shortlist.heroes[defId]
	if strip and hero then
		strip:ClearAllChildren()
		for i,n in hero.iconKeys do
			local glyph=hero.icon(strip,n)
			glyph.Position=UDim2.fromScale(.5+(i-(#hero.iconKeys+1)/2)*.25,.5)
			glyph.Size=UDim2.fromScale(.24,1)
			glyph.ZIndex=32
		end
	end
	local border = cardPopup:FindFirstChild("Outline") :: UIStroke
	local frameColor = if unit and unit.side == "P" then Looks.frameColor() else nil -- equipped card frame
	border.Color = frameColor or COLORS.outline
	border.Thickness = UIKit.px(if frameColor then 7 else 4)
	gui:SetAttribute("Center", "card")
end

-- Battlefield cards -----------------------------------------------------------------

-- Player side on the left, enemies on the right, front rows facing each other.
-- Everyone stands on the grass, which starts about 38% down the screen (higher on wide phones).
-- Units are 50% larger than their first battle size. Names, HP bars and effects keep their size.
-- Each lower unit in a row stands a step further from the enemy, and the front row fills the gaps
-- between the back row, so nobody covers a name, HP bar or effects.
-- All numbers are shares of the battlefield. FEET is where the shadow sits inside a card.
local CARD_WIDTH = 0.13
local CARD_HEIGHT = 0.27
local FEET = 0.58
local BODY_SCALE = 1.5
local BODY_SIZE = UDim2.fromScale(0.7 * BODY_SCALE, 0.55 * BODY_SCALE)
-- The feet sit 96.4% of the way down the body, so it grows upward from the shadow.
local BODY_POSITION = UDim2.fromScale(0.5 - 0.35 * BODY_SCALE, FEET - 0.964 * 0.55 * BODY_SCALE)
-- x = middle of a row's top unit, player side. top = its feet. pitch = feet to feet.
-- spread = the most a row may take from its top feet to its bottom feet.
local ROWS = {
	Front = { x = 0.405, top = 0.598, pitch = 0.339, spread = 0.339 },
	Back = { x = 0.27, top = 0.4375, pitch = 0.286, spread = 0.572 },
}
local ROW_STEP = 0.108 -- how far each lower unit steps back
local BAR_TOP = (BAR_Y - UIKit.CENTER_POSITION.Y.Scale) / UIKit.CENTER_SIZE.Y.Scale -- where the hero cards begin
local INFO_LAYER = 10 -- above the units, below hit effects
-- Phones: names, HP bars and effects are drawn larger, and everyone stands a little higher to make room.
local SMALL_SCREEN = 600 -- screen height in pixels
local SMALL_LIFT = 0.048
local function isSmallScreen(): boolean
	return root.AbsoluteSize.Y < SMALL_SCREEN
end
-- Duo Tower puts 10 heroes against up to 8 enemies in three rows, so everyone is drawn smaller and
-- each row spreads down the whole field. x = middle of the row on the player side.
local compact = false
local COMPACT_SCALE = 0.72
local COMPACT_ROWS = { Front = 0.41, Mid = 0.315, Back = 0.235 }
local COMPACT_TOP, COMPACT_BOTTOM = 0.42, 0.93 -- feet of the first and last unit in a row
local COMPACT_SLANT = 0.02 -- each lower unit steps back a little
local function cardPosition(side: string, row: string, slot: number, rowCount: number): UDim2
	if compact then
		local width, height = CARD_WIDTH * COMPACT_SCALE, CARD_HEIGHT * COMPACT_SCALE
		local gap = (COMPACT_BOTTOM - COMPACT_TOP) / math.max(1, rowCount)
		local feet = COMPACT_TOP + gap * (slot - 0.5)
		local x = (COMPACT_ROWS[row] or COMPACT_ROWS.Back) - (slot - 1) * COMPACT_SLANT
		if side ~= "P" then
			x = 1 - x
		end
		if isSmallScreen() then
			feet -= SMALL_LIFT
		end
		return UDim2.fromScale(x - width / 2, feet - height * FEET)
	end
	local spot = if row == "Front" then ROWS.Front else ROWS.Back
	local x = spot.x - (slot - 1) * ROW_STEP
	local feet = spot.top + (slot - 1) * math.min(spot.pitch, spot.spread / math.max(1, rowCount - 1))
	if rowCount == 1 then -- someone alone in a row stands in the middle of it
		if row == "Front" then
			feet = 0.6875
		else
			x -= ROW_STEP
			feet += spot.pitch
		end
	end
	if side ~= "P" then
		x = 1 - x
	end
	if isSmallScreen() then
		feet -= SMALL_LIFT
	end
	return UDim2.fromScale(x - CARD_WIDTH / 2, feet - CARD_HEIGHT * FEET)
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
		Outline = false,
		MaxText = 14,
	})
	corner(0.3).Parent = b
	UIKit.outline(2).Parent = b
	if UIKit.hasIcon(name) then
		b.TextTransparency = 1
		UIKit.icon(name, {Name = "Effect", ZIndex = 2}).Parent = b
		label({Name = "EffectText", Text = "", TextColor3 = Color3.new(0,0,0), MaxText = 14, Outline = false, ZIndex = 3}).Parent = b
	end
	Keywords.hint(b, function()
		return if b.Text == "Frozen" or b.Text == "Trapped" then b.Text else name -- one badge shows Chill, Frozen and Trapped
	end)
	b.Parent = parent
	return b
end

local signals = require(script.Parent:WaitForChild("DuoSignals")).new(root, function(id: string): Frame?
	return cards[id] and cards[id].info
end, function(id: string, target: string?)
	battleAction:FireServer("duoSignal", { id = id, target = target })
end)

local function buildCards(state: { [string]: any })
	for _, card in cards do
		card.frame:Destroy()
	end
	cards = {}
	local rowCounts: { [string]: number } = {}
	compact = false
	for _, u in state.units do
		local key = u.side .. u.row
		rowCounts[key] = (rowCounts[key] or 0) + 1
		if u.row == "Mid" or rowCounts[key] > 3 then
			compact = true
		end
	end
	local cardScale = if compact then COMPACT_SCALE else 1
	for _, u in state.units do
		local def = defFor(u.defId, u.evo)
		local position = cardPosition(u.side, u.row, u.slot, rowCounts[u.side .. u.row])
		local frame = make("TextButton", {
			Name = u.id,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(CARD_WIDTH * cardScale, CARD_HEIGHT * cardScale),
			Position = position,
			ZIndex = math.floor(position.Y.Scale * 8) + 1, -- lower units stand in front
		})
		local body = make("Frame", {
			Name = "Body",
			Size = BODY_SIZE,
			Position = BODY_POSITION,
			BackgroundColor3 = def.color,
		}, { corner(0.5) })
		body.BackgroundTransparency = 1
		-- Where the unit stands: a soft shadow, and a glowing ring on its turn.
		UIKit.icon("Shadow", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, FEET),
			Size = UDim2.fromScale(1.2, 0.2),
			ScaleType = Enum.ScaleType.Stretch,
		}).Parent = frame
		local ring = UIKit.icon("Ring", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, FEET),
			Size = UDim2.fromScale(1.35, 0.28),
			ScaleType = Enum.ScaleType.Stretch,
			Visible = false,
		})
		ring.Parent = frame
		local targetRing = UIKit.icon("Ring", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, FEET),
			Size = UDim2.fromScale(1.5, 0.32),
			ScaleType = Enum.ScaleType.Stretch,
			ImageColor3 = Color3.fromRGB(235, 70, 60),
			Visible = false,
		})
		targetRing.Parent = frame
		body.Parent = frame
		local token = if hasArt(u.defId) then nil else UIKit.token({ name = u.name, color = def.color }, { Size = UDim2.fromScale(1, 0.98) })
		if token then
			token.Parent = body
		end
		local actor: any = nil
		if hasArt(u.defId) then
			-- 50% larger than the first pass (1.39). She grows upward so her feet stay put.
			actor = (Shortlist.forUnit(u) or visuals[u.defId]).actor(body, PYRE_BATTLE_SCALE)
			local stage = body:FindFirstChild(u.defId)
			if stage and stage:IsA("GuiObject") then
				stage.Position = UDim2.fromScale(0.5, 0.5 - (PYRE_BATTLE_SCALE - 1.39) / 2)
			end
			if not actor then
				-- The art couldn't load (a low-memory phone, say): show the plain token so the unit isn't invisible.
				UIKit.token({ name = u.name, color = def.color }, { Size = UDim2.fromScale(1, 0.98) }).Parent = body
			end
		end
		-- Names, HP bars and effects sit in a layer above every unit, so no art can cover them.
		local info = make("Frame", {
			Name = "Info",
			BackgroundTransparency = 1,
			Size = frame.Size,
			Position = position,
			ZIndex = INFO_LAYER,
		})
		frame:GetPropertyChangedSignal("Position"):Connect(function()
			info.Position = frame.Position
		end)
		frame:GetPropertyChangedSignal("Visible"):Connect(function() -- a defeated unit is hidden
			info.Visible = frame.Visible
		end)
		frame.Destroying:Once(function()
			info:Destroy()
		end)
		local nameLabel = label({ Size = UDim2.fromScale(1, 0.14), Position = UDim2.fromScale(0, 0.6), Text = u.name, MaxText = 18 })
		if you and u.side == "P" and u.owner ~= you then
			nameLabel.TextColor3 = COLORS.muted -- the partner's heroes: shown, but not ours to control
		elseif u.side == "P" and Looks.nameColor() then
			nameLabel.TextColor3 = Looks.nameColor() :: Color3 -- equipped name color
		end
		nameLabel.Parent = info
		local targetLabel = label({
			Name = "TargetLabel",
			Position = UDim2.fromScale(0, 0.04),
			Size = UDim2.fromScale(1, 0.12),
			Text = "TARGET",
			TextColor3 = Color3.fromRGB(255, 110, 95),
			MaxText = 16,
			Visible = false,
		})
		targetLabel.Parent = info
		local hpBack = make("Frame", {
			Size = UDim2.fromScale(0.9, 0.075),
			Position = UDim2.fromScale(0.05, 0.76),
			BackgroundColor3 = COLORS.inset,
		}, { corner(0.5), UIKit.outline(2.5) })
		hpBack.Parent = info
		local hpFill = make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if u.side == "P" then COLORS.hp else COLORS.hpEnemy,
		}, { corner(0.5), UIKit.shade(0.72) })
		hpFill.Parent = hpBack
		local shieldFill = make("Frame", {
			Size = UDim2.fromScale(0, 0.5),
			Position = UDim2.fromScale(0, -0.6),
			BackgroundColor3 = effectColor("Shield"),
		}, { corner(0.5) })
		shieldFill.Parent = hpBack
		local badges = make("Frame", {
			Size = UDim2.fromScale(1, 0.11),
			Position = UDim2.fromScale(0, 0.88),
			BackgroundTransparency = 1,
		}, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0.02, 0),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		badges.Parent = info
		local burnBadge = badge(badges, "Burn", effectColor("Burn"), 1)
		local poisonBadge = badge(badges, "Poison", effectColor("Poison"), 5)
		local regenBadge = badge(badges, "Regen", effectColor("Regen"), 6)
		local chillBadge = badge(badges, "Chill", effectColor("Chill"), 7)
		local rallyBadge = badge(badges, "Rally", effectColor("Rally"), 8)
		local shieldBadge = badge(badges, "Shield", effectColor("Shield"), 2)
		local markBadge = badge(badges, "Mark", effectColor("Mark"), 3)
		local tauntBadge = badge(badges, "Taunt", effectColor("Taunt"), 4)
		local function fitInfo()
			local small = isSmallScreen()
			nameLabel.Position = UDim2.fromScale(0, if small then 0.56 else 0.6)
			nameLabel.Size = UDim2.fromScale(1, if small then 0.24 else 0.14)
			hpBack.Position = UDim2.fromScale(0.05, if small then 0.81 else 0.76)
			hpBack.Size = UDim2.fromScale(0.9, if small then 0.1 else 0.075)
			local badgeY, badgeH = if small then 0.94 else 0.88, if small then 0.21 else 0.11
			-- The lowest back unit's effects would end up behind the hero cards: they go above its name instead.
			local top = cardPosition(u.side, u.row, u.slot, rowCounts[u.side .. u.row]).Y.Scale
			if top + (badgeY + badgeH) * frame.Size.Y.Scale > BAR_TOP then
				badgeY = nameLabel.Position.Y.Scale - badgeH
			end
			badges.Position = UDim2.fromScale(0, badgeY)
			badges.Size = UDim2.fromScale(1, badgeH)
		end
		fitInfo()
		frame.Parent = battlefield
		info.Parent = battlefield
		-- The art stands taller than the card, so taps on the head and chest count too, up to the
		-- top of the face. In Duo Tower the units stand closer: the one in front gets the tap, as it is drawn.
		local reach = 0.55
		local head = make("TextButton", {
			Name = "Head",
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(0.2, -reach),
			Size = UDim2.fromScale(0.6, reach),
		})
		head.Parent = frame
		local function tapped()
			if u.side == "E" and signals.pick(u.id) then
				return
			end
			-- The first tap focuses the enemy, the next one opens its card.
			if u.side == "E" and canFocus and not autoOn and focusId ~= u.id then
				battleAction:FireServer("focus", u.id)
				return
			end
			showCard(u.defId, unitById[u.id])
		end
		frame.Activated:Connect(tapped)
		head.Activated:Connect(tapped)
		cards[u.id] = {
			frame = frame,
			refit = function()
				fitInfo()
				frame.Position = cardPosition(u.side, u.row, u.slot, rowCounts[u.side .. u.row])
			end,
			body = body,
			ring = ring,
			token = token,
			actor = actor,
			art = Shortlist.forUnit(u) or visuals[u.defId],
			hpFill = hpFill,
			shieldFill = shieldFill,
			burnBadge = burnBadge,
			poisonBadge = poisonBadge,
			regenBadge = regenBadge,
			chillBadge = chillBadge,
			rallyBadge = rallyBadge,
			badges = badges,
			info = info,
			targetRing = targetRing,
			targetLabel = targetLabel,
			shieldBadge = shieldBadge,
			markBadge = markBadge,
			tauntBadge = tauntBadge,
			side = u.side,
		}
	end
end
-- Crossing between phone and full size (a rotated or resized screen) lays the units out again.
local wasSmall = isSmallScreen()
local rebuildPortraits: () -> () = function() end -- set below, once the bottom bar can be drawn
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	if isSmallScreen() ~= wasSmall then
		wasSmall = not wasSmall
		for _, card in cards do
			card.refit()
		end
		rebuildPortraits()
	end
end)

local function setFocus(id: string?)
	focusId = id
	for cardId, card in cards do
		card.targetRing.Visible = cardId == id
		card.targetLabel.Visible = cardId == id
	end
end

-- Bottom bar portraits: face, name, health bar and the ability buttons ------------------------------------------------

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
	-- Phones: heroes with more ability buttons get wider cards, so each button stays big enough for a thumb. The
	-- whole row ends before the Attack button.
	local small = isSmallScreen()
	local widths: { [string]: number } = {}
	if small then
		local total, count = 0, 0
		for _, u in state.units do
			if u.side == "P" and not (you and u.owner ~= you) then
				local abilities = #defFor(u.defId, u.evo).abilities
				widths[u.id] = if abilities <= 1 then 0.165 elseif abilities == 2 then 0.185 elseif abilities == 3 then 0.25 else 0.32
				total += widths[u.id]
				count += 1
			end
		end
		local fit = math.min(1, (0.92 - 0.015 * (count - 1)) / total)
		for id, width in widths do
			widths[id] = width * fit
		end
	end
	local order = 0
	for _, u in state.units do
		-- In Duo Tower the bar shows only our own 5 heroes (D-063).
		if u.side ~= "P" or (you and u.owner ~= you) then
			continue
		end
		order += 1
		local def = defFor(u.defId, u.evo)
		local frame = make("TextButton", {
			Name = u.id,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			Size = UDim2.fromScale(widths[u.id] or 0.185, 0.9),
			BackgroundColor3 = (RARITY_COLORS[def.rarity] or COLORS.panelLight):Lerp(COLORS.panel, 0.7),
		}, {
			corner(0.12),
			UIKit.outline(3),
			UIKit.shade(0.68),
		})
		-- On phones the name sits beside the face, which leaves room for ability buttons a thumb can hit.
		local faceShare = if small then math.min(0.4, 0.074 / widths[u.id]) else 0.4 -- a wider card keeps its face small
		local face = make("Frame", {
			Size = UDim2.fromScale(faceShare, if small then 0.34 else 0.3),
			Position = UDim2.fromScale(if small then 0 else 0.3, 0.03),
			BackgroundTransparency = 1,
		})
		face.Parent = frame
		if hasArt(u.defId) then
			local view=Shortlist.forUnit(u) or visuals[u.defId]
			view.icon(face,0,1.15)
		else
			UIKit.token({ name = u.name, color = def.color }).Parent = face
		end
		local nameLabel = label({
			Size = if small then UDim2.fromScale(1.02 - faceShare, 0.32) else UDim2.fromScale(0.96, 0.13),
			Position = if small then UDim2.fromScale(faceShare - 0.04, 0.04) else UDim2.fromScale(0.02, 0.33),
			Text = u.name,
			MaxText = if small then 14 else 18,
		})
		nameLabel.Parent = frame
		-- Health bar, like the one under each unit on the battlefield.
		local hpBack = make("Frame", {
			Name = "Health",
			Position = UDim2.fromScale(0.08, if small then 0.4 else 0.48),
			Size = UDim2.fromScale(0.84, 0.065),
			BackgroundColor3 = COLORS.outline,
		}, { corner(0.5) :: Instance })
		hpBack.Parent = frame
		local hpFill = make("Frame", {
			Name = "Fill",
			Size = UDim2.fromScale(math.clamp(u.hp / math.max(1, u.maxHp), 0, 1), 1),
			BackgroundColor3 = COLORS.hp,
		}, { corner(0.5) :: Instance })
		hpFill.Parent = hpBack
		local dotsRow = make("Frame", {
			Size = UDim2.fromScale(0.98, if small then 0.5 else 0.4),
			Position = UDim2.fromScale(0.01, if small then 0.49 else 0.57),
			BackgroundTransparency = 1,
		}, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0.02, 0),
			}),
		})
		dotsRow.Parent = frame
		local dots = {}
		-- Up to three keep their full size; a fourth would make all of them a little smaller, so they fit the card.
		local dotWidth = math.min(if small then 0.48 else 0.32, 1.02 / math.max(1, #def.abilities) - 0.02)
		for i, ability in def.abilities do
			local dot = button({
				Name = ability.name,
				LayoutOrder = i,
				Size = UDim2.fromScale(dotWidth, 1),
				Text = string.sub(ability.name, 1, 1),
				BackgroundColor3 = COLORS.ready,
				MaxText = 24,
			})
			make("UIAspectRatioConstraint", { AspectRatio = 1 }).Parent = dot
			dot.Parent = dotsRow
			local skillKey = UIKit.abilityKey(ability.id)
			if ((visuals[u.defId] and visuals[u.defId].shortlist) or u.defId == "StormCaller" or u.defId == "Riftwalker" or u.defId == "Duelist") and hasArt(u.defId) then
				local glyph = visuals[u.defId].icon(dot,i,.9)
				glyph.Name = "SpellIcon"
				glyph.ZIndex = 4
			elseif UIKit.hasIcon(skillKey) then
				UIKit.icon(skillKey, {Name = "SpellIcon", Position = UDim2.fromScale(0.05, 0.035),
					Size = UDim2.fromScale(0.9, 0.9), ZIndex = 4}).Parent = dot
			elseif hasArt(u.defId) then
				local icon = visuals[u.defId].icon(dot,i,.9)
				if icon then icon.Name = "SpellIcon" end
			end
			dot.Activated:Connect(function()
				if awaitingUnit == u.id and table.find(readyList, i) then
					choose(i)
				else
					showCard(u.defId, unitById[u.id])
				end
			end)
			-- After use: the icon stays, dimmed, with the turns left on top of it.
			local cooldown = label({
				Name = "Cooldown",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.8, 0.8),
				Text = "",
				MaxText = 30,
				Visible = false,
				ZIndex = 6,
			})
			cooldown.Parent = dot
			dots[i] = dot
		end
		frame.Parent = bottomBar
		frame.Activated:Connect(function()
			showCard(u.defId, unitById[u.id])
		end)
		portraits[u.id] = { frame = frame, dots = dots, hpFill = hpFill }
	end
end

-- Drawing state -----------------------------------------------------------------------

local goDown: (card: any) -> boolean -- set below, once the effect layer and the speed exist

local function render(state: { [string]: any })
	snapshot = state
	for _, u in state.units do
		unitById[u.id] = u
		local card = cards[u.id]
		if card then
			if u.alive then
				card.frame.Visible = true
				card.info.Visible = true
				card.stood, card.fallen = true, false
			elseif not card.fallen then
				card.fallen = true
				card.frame.Visible = card.stood == true and goDown(card)
				card.info.Visible = false
			end
			if u.alive and card.actor and card.actor.condition then -- hunched when badly hurt, reeling when frozen
				card.actor.condition(u.hp / u.maxHp, u.frozen == true)
			end
			card.hpFill.Size = UDim2.fromScale(math.clamp(u.hp / u.maxHp, 0, 1), 1)
			card.shieldFill.Size = UDim2.fromScale(math.clamp(u.shield / u.maxHp, 0, 1), 0.5)
			card.burnBadge.Visible = u.burnCount > 0
			card.burnBadge.Text = if u.burnCount > 1 then "Burn x" .. u.burnCount else "Burn"
			card.poisonBadge.Visible = u.poisonCount > 0
			card.poisonBadge.Text = if u.poisonCount > 1 then "Poison x" .. u.poisonCount else "Poison"
			card.regenBadge.Visible = u.regen
			card.chillBadge.Visible = u.chill or u.frozen or u.trapped > 0
			card.chillBadge.Text = if u.trapped > 0 then "Trapped" elseif u.frozen then "Frozen" else "Chill"
			card.rallyBadge.Visible = u.rally
			card.shieldBadge.Visible = u.shield > 0
			card.markBadge.Visible = u.marked
			card.tauntBadge.Visible = (u.taunt or 0) > 0
			-- Badges share the row, so many effects shrink them instead of running into the next unit.
			local shown = {}
			for _, b in card.badges:GetChildren() do
				if b:IsA("TextLabel") and b.Visible then
					table.insert(shown, b)
				end
			end
			for _, b in shown do
				local compact = #shown > 3 or isSmallScreen() -- icons only: words would be too small to read
				b.Size = UDim2.fromScale(math.min(0.41, 1 / #shown - 0.02), 1)
				local art = b:FindFirstChild("Effect") :: ImageLabel?
				if art then
					local caption = b:FindFirstChild("EffectText") :: TextLabel
					local suffix = string.match(b.Text, "x%d+$")
					local stuck = b.Text == "Frozen" or b.Text == "Trapped" -- a letter tells them from Chill
					local wide = not compact or suffix ~= nil or stuck
					art.Position = UDim2.fromScale(0.02, 0)
					art.Size = UDim2.fromScale(if wide then 0.33 else 0.96, 1)
					caption.Position = UDim2.fromScale(0.35, 0.05)
					caption.Size = UDim2.fromScale(0.63, 0.90)
					caption.Text = if compact then suffix or (if stuck then string.sub(b.Text, 1, 1) else "") else b.Text
				end
			end
			card.ring.Visible = state.current == u.id
		end
		local portrait = portraits[u.id]
		if portrait then
			portrait.frame.BackgroundTransparency = if u.alive then 0 else 0.7
			local stroke = portrait.frame:FindFirstChild("Outline") :: UIStroke
			local lit = awaitingUnit == u.id or state.current == u.id
			stroke.Color = if lit then COLORS.active else COLORS.outline
			stroke.Thickness = UIKit.px(if awaitingUnit == u.id then 5 else 3)
			portrait.hpFill.Size = UDim2.fromScale(math.clamp(u.hp / math.max(1, u.maxHp), 0, 1), 1)
			for i, dot in portrait.dots do
				local cd = u.cooldowns[i] or 0
				local ability = defFor(u.defId, u.evo).abilities[i]
				local icon = dot:FindFirstChild("SpellIcon") :: ImageLabel?
				local turns = dot:FindFirstChild("Cooldown") :: TextLabel
				turns.Visible = cd > 0
				turns.Text = if cd > 0 then tostring(cd) else ""
				local blocked = u.blocked ~= nil and u.blocked[i] == true
				if icon then icon.ImageTransparency = if cd > 0 then 0.7 elseif blocked then 0.65 else 0 end
				if cd > 0 then
					dot.BackgroundColor3 = COLORS.cooling
					dot.TextColor3 = COLORS.muted
					dot.Text = "" -- the Cooldown label shows the turns left
				elseif blocked and not icon then
					dot.BackgroundColor3 = COLORS.cooling
					dot.TextColor3 = COLORS.muted
					dot.Text = string.sub(ability.name, 1, 1)
				else
					dot.BackgroundColor3 = COLORS.yellow
					dot.TextColor3 = COLORS.text
					dot.Text = if icon then "" else string.sub(ability.name, 1, 1)
					if icon then
						dot.BackgroundColor3 = if awaitingUnit == u.id then COLORS.yellow else COLORS.panel
					end
				end
			end
		end
	end

	local count = #state.upcoming
	local shown = 0
	for _, id in state.upcoming do
		local unit = unitById[id]
		if unit then
			shown += 1
			drawTurn(shown, unit, count)
		end
	end
	for i = #slots, shown + 1, -1 do
		slots[i]:Destroy()
		table.remove(slots, i)
	end
	setRound(state.round)
end

rebuildPortraits = function()
	if snapshot and next(portraits) then
		buildPortraits(snapshot)
		render(snapshot)
	end
end

-- Animations --------------------------------------------------------------------------

local speed = 1
local showFloat = FloatText.new(battlefield)

local function floatText(id: string, text: string, color: Color3)
	local card = cards[id]
	if card then
		showFloat(id, card.frame, text, color, speed, 0.07)
	end
end

local Access = require(script.Parent:WaitForChild("Settings")) -- Reduce motion / Reduce effects

-- Where ability pictures are drawn. With Reduce effects on (slower phones) they go to a hidden copy of the
-- battlefield instead, so the timing of every move stays the same but nothing extra is drawn.
local hiddenField: Frame? = nil
local function fx(): GuiObject
	if not Access.get("reducedEffects") then
		return battlefield
	end
	if not hiddenField or not hiddenField.Parent then
		hiddenField = make("Frame", { Name = "HiddenEffects", BackgroundTransparency = 1, Visible = false })
	end
	local hidden = hiddenField :: Frame
	hidden.Position = battlefield.Position
	hidden.Size = battlefield.Size
	hidden.AnchorPoint = battlefield.AnchorPoint
	hidden.Parent = battlefield.Parent
	return hidden
end

local function lunge(id: string)
	local card = cards[id]
	if not card or Access.reducedMotion() then
		return -- Reduce motion: heroes act in place
	end
	local dir = if card.side == "P" then 0.12 else -0.12
	local body = card.body
	local start = BODY_POSITION
	local out = TweenService:Create(body, TweenInfo.new(0.12), { Position = BODY_POSITION + UDim2.fromScale(dir, 0) })
	out:Play()
	out.Completed:Once(function()
		TweenService:Create(body, TweenInfo.new(0.15), { Position = start }):Play()
	end)
end

local function flash(id: string, color: Color3)
	local card = cards[id]
	if not card or not card.token then
		return
	end
	local body = card.token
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
	elseif e.type == "rule" then -- a Tower floor rule did something
		return string.format("%s: %s", nameOf(e.target), e.text)
	elseif e.type == "skipped" then
		return string.format(if e.reason == "globe" then "%s is inside a snow globe and skips a turn." else "%s is frozen and skips a turn.", nameOf(e.target))
	elseif e.type == "trapped" then
		return string.format("%s is trapped in a snow globe!", nameOf(e.target))
	elseif e.type == "globeBreak" then
		return string.format("The snow globe around %s breaks!", nameOf(e.target))
	elseif e.type == "rescue" then
		return string.format("%s saves %s!", nameOf(e.source), nameOf(e.target))
	elseif e.type == "extraTurn" then
		return string.format("%s gets an extra turn!", nameOf(e.target))
	elseif e.type == "defeat" then
		return string.format("%s is defeated.", nameOf(e.target))
	end
	return nil
end

-- Heroes with a full motion set make an entrance: Riftwalker steps out of a seam, Guard marches on, Skater glides in.
local function riftEntrance(ids: { [string]: boolean }?)
	for id, card in cards do
		if card.actor and card.art and card.art.perform and (ids == nil or ids[id]) then
			card.art.perform(fx(), card.body, "BattleEnter", speed)
		end
	end
end

-- A hero with a full motion set falls before the card disappears. False: hide it right away.
goDown = function(card: any): boolean
	local fall = card.actor and card.art.fall and card.art.fall(card.body)
	if not fall then
		return false
	end
	card.art.perform(fx(), card.body, "Defeat", speed)
	task.delay(fall / speed, function()
		if card.fallen and card.frame.Parent then
			card.frame.Visible = false
		end
	end)
	return true
end

-- Most heroes have one hit. Guard and Skater answer to how hard it was, and Guard blocks while he has a Shield.
local function takeHit(card: any, event: any, rate: number)
	local move = if card.art and card.art.reaction then card.art.reaction(card.body, event, unitById[event.target]) else "Hit"
	if move == "Hit" then
		card.actor.play("Hit", rate)
	else
		card.art.perform(fx(), card.body, move, rate)
	end
end

local function damageFeedback(e: any)
	if e.amount > 0 then
		local color = if e.kind == "burn" then effectColor("Burn") elseif e.kind == "poison" then effectColor("Poison") else COLORS.damage
		floatText(e.target, "-" .. e.amount, color)
		flash(e.target, Color3.fromRGB(255, 80, 80))
	end
	if e.absorbed > 0 then
		floatText(e.target, "Blocked " .. e.absorbed, effectColor("Shield"))
	end
end

local function playAnimations(events: { any }, timed: { [any]: boolean }): number
	local function onContact(event: any, delayTime: number)
		local card = cards[event.target]
		timed[event] = true
		task.delay(delayTime,function()
			if card and cards[event.target] == card and card.body.Parent then damageFeedback(event) end
		end)
	end
	local impact = 0
	local move = ""
	local source: string? = nil
	local rallied = {}
	local baked = {}
	local primary: string? = nil
	local flurryHit = 0
	local attackerId: string? = nil
	local hexed = {} -- enemies that just got a debuff, for Riftwalker's passive
	for _,event in events do
		if event.kind == "bodyguard" then continue end -- the Bodyguard's share of a hit: only its number shows
		if event.type == "burnApplied" or event.type == "poisonApplied" or event.type == "chillApplied" then
			table.insert(hexed, event.target)
		end
		if event.type == "rallyGain" then
			-- One flourish per performer and one note for each actual recipient.
			local playerCard, ally = cards[event.source], cards[event.target]
			if playerCard and playerCard.art == Drummer and playerCard.actor and ally then
				local opening = if events[1] and events[1].unit == event.source then "Pickup" else "Rally"
				if not rallied[event.source] then
					playerCard.actor.play(opening,speed,true)
					rallied[event.source] = true
				end
				Drummer.cast(fx(),playerCard.body,ally.body,opening,speed)
			end
		elseif event.type == "attack" or event.type == "ability" then
			attackerId = event.source
			local card = cards[event.source]
			if card and card.actor then
				move = event.name or "Attack"
				source = event.source
				local big = move == "Volley"
				if card.art == HeroArt.Baker then
					move = if event.type == "ability" then "FreshBread" else "Attack"
					card.actor.play(move,speed,true)
				elseif card.art.shortlist then
					move = string.gsub(move,"%s+","")
					primary = event.target
					if card.art == Skater and snapshot then
						for _,prior in snapshot.units do
							if prior.id==event.target and prior.chill then move="Glide" break end
						end
					end
					if card.art == HeroArt.Brewer and card.art.cheers and move == "Attack" then -- a yawn, then a potion, in turns
						if card.tossNext then
							move = "PotionToss"
						end
						card.tossNext = not card.tossNext
					end
					if card.art == HeroArt.Falconer and card.art.mark and move == "Attack" and snapshot then
						for _, prior in snapshot.units do -- Grumble dives on a target that is already Marked
							if prior.id == event.target and prior.marked then
								move = "TalonDive"
								break
							end
						end
					end
					if card.art == HeroArt.Mason and card.art.wall and move == "Attack" and snapshot then
						for _, prior in snapshot.units do -- the big swing, while Mason has a Shield
							if prior.id == event.source and prior.shield > 0 then
								move = "WallSlam"
								break
							end
						end
					end
					card.actor.play(move,speed,true)
					if move=="Rewind" then impact=card.art.cast(fx(),card.body,card.body,move,speed) end
				elseif card.art == Pyre then
					card.actor.play(move, speed)
				elseif card.art == Guard then
					card.actor.play(move, speed)
				elseif card.art == Duelist then
					move = if move == "En Garde" then "EnGarde" else move
					flurryHit = 0
					card.actor.play(move,speed,true)
				elseif card.art == Riftwalker then
					move = if move == "Rift Tear" then "RiftTear" elseif move == "Void Step" then "VoidStep" else move
					card.actor.play(move,speed,true)
				elseif card.art == Drummer or card.art == Beekeeper then
					card.actor.play(move,speed,true)
				elseif card.art == Acrobat then
					move = if move == "Ribbon Dance" then "RibbonDance" else move
					card.actor.play(move,speed)
				elseif card.art == FrostKnight then
					move = if move == "Glacier Cut" then "GlacierCut" elseif move == "Ice Armor" then "IceArmor" else move
					card.actor.play(move,speed)
					if move == "IceArmor" then
						impact = FrostKnight.cast(fx(),card.body,card.body,move,speed)
					end
				elseif card.art == Alchemist then
					move = if move == "Toxic Cloud" then "ToxicCloud" else move
					card.actor.play(move, speed)
				elseif card.art == Brawler then
					local u = unitById[event.source]
					move = if u then Brawler.variant(u.hp,u.maxHp) else "Attack"
					card.actor.play(move,speed)
				elseif card.art == Stoker then
					-- Follow the actual combat result, even if this hit defeated the target.
					for _, feedback in events do
						if feedback.type == "combo" and feedback.source == source
							and feedback.target == event.target and feedback.text == "Burning: extra damage" then
							move = "Empowered"
							break
						end
					end
					if move == "Attack" then
						-- Alternate normal attack drawings per Stoker. The combo takes priority.
						if card.forgeNext then move = "Forge" end
						card.forgeNext = not card.forgeNext
					end
					card.actor.play(move,speed)
				else
					card.actor.play(if big then "Ability" else "Attack", speed)
				end
			end
		elseif event.type == "damage" then
			local target = cards[event.target]
			if source and event.source == source and cards[source].art == Duelist and move == "Flurry" then
				flurryHit += 1
			end
			local isChain = source and cards[source].art == StormCaller and move == "Attack" and primary and event.target ~= primary
			local isPierce = source and event.source == source and cards[source].art == HeroArt.Lancer and HeroArt.Lancer.through and move == "Attack" and primary and event.target ~= primary
			-- Strike Back is a reverse damage event, without a separate attack event.
			local counter = cards[event.source]
			if attackerId and event.target == attackerId and event.source ~= attackerId
				and counter and counter.art == Duelist and counter.actor and target then
				local rate, defender, attacker = speed, event.source, event.target
				local delayTime = impact + .09/rate
				onContact(event, delayTime + Duelist.impact("StrikeBack")/rate)
				task.delay(delayTime,function()
					if cards[defender] ~= counter or cards[attacker] ~= target then return end
					if not counter.body.Parent or not target.body.Parent then return end
					counter.actor.play("StrikeBack",rate,true)
					local cue = Duelist.cast(fx(),counter.body,target.body,"StrikeBack",rate)
					if target.actor and event.amount > 0 then
						task.delay(cue,function()
							if cards[attacker] == target and target.body.Parent then target.actor.play("Hit",rate) end
						end)
					end
				end)
			elseif target and target.actor and (event.amount > 0 or (event.absorbed > 0 and target.art.reaction)) then
				local art = if source and event.source == source then cards[source].art else nil
				-- Guard and Warden only have a cue for their normal attack.
				if art and (art.impact or move == "Attack") then
					-- Match the reaction to the actual impact, even at double speed.
					local cue = if art == Duelist then Duelist.impact(move,flurryHit) elseif art.impact then art.impact(if isChain then "ChainLightning" elseif isPierce then "Pierce" else move) else art.attackCue
					local hitSpeed = speed
					task.delay(cue/hitSpeed,function()
						if cards[event.target] == target and target.body.Parent then takeHit(target,event,hitSpeed) end
					end)
				else
					takeHit(target,event,speed)
				end
			end
		end
		local sender = cards[event.source]
		local recipient = cards[event.target]
		if event.type == "regenGain" and sender and sender.art == HeroArt.Baker and sender.actor and recipient then
			local fresh = source == event.source and move == "FreshBread"
			if not fresh and not baked[event.source] then
				baked[event.source] = true
				sender.actor.play("Regen",speed,true)
			end
			local cue = sender.art.cast(fx(),sender.body,recipient.body,if fresh then "FreshBread" else "Regen",speed)
			impact = math.max(impact,cue)
		end
		-- Ice Fisher's Marks land on the enemy's own turn, when its Chill runs out.
		if event.type == "marked" and sender and recipient and sender.art == HeroArt.IceFisher and sender.art.bite then
			local fisher = unitById[event.source]
			if sender.actor and event.source ~= attackerId and fisher and fisher.hp > 0 then sender.actor.play("MarkAfterChill", speed, true) end
			sender.art.bite(fx(), recipient.body, speed)
		end
		-- Beekeeper's Poison heals an ally on the poisoned enemy's own turn.
		if event.type == "heal" and (event.amount or 0) > 0 and event.source ~= attackerId and sender and recipient and sender.art == Beekeeper and Beekeeper.nectar then
			local keeper = unitById[event.source]
			if sender.actor and keeper and keeper.hp > 0 then sender.actor.play("PoisonHeals", speed, true) end
			Beekeeper.nectar(fx(), recipient.body, speed)
		end
		impact = math.max(impact,Shortlist.support(event,sender,recipient,battlefield,if source and event.source==source then move else nil,speed))
		if move=="PullStrings" and source and sender and event.type=="damage" and event.source~=source then
			impact=math.max(impact,cards[source].art.cast(fx(),cards[source].body,sender.body,move,speed))
		end
		if source and event.source == source and event.target and cards[event.target] then
			if cards[source].art == Alchemist and move == "Catalyst" and event.type == "heal" and (event.amount or 0) > 0 then
				Alchemist.heal(fx(),cards[event.target].body,speed)
			elseif cards[source].art == Skater and event.type == "chillApplied" then
				Skater.chill(fx(),cards[event.target].body,move,speed)
			elseif cards[source].art == Skater and event.type == "hasteGain" and Skater.boost then
				Skater.boost(fx(),cards[event.target].body,move,speed)
			elseif event.type == "rallyGain" and cards[source].art == HeroArt.Brewer and HeroArt.Brewer.cheers then
				HeroArt.Brewer.cheers(fx(), cards[event.target].body, move, speed)
			elseif event.type == "marked" and cards[source].art == HeroArt.Falconer and HeroArt.Falconer.mark then
				HeroArt.Falconer.mark(fx(), cards[event.target].body, move, speed)
			elseif event.type == "shieldGain" and cards[source].art == HeroArt.Mason and HeroArt.Mason.wall then
				HeroArt.Mason.wall(fx(), cards[event.target].body, move, speed)
			elseif cards[source].art == Herbalist and event.type == "regenGain" then
				Herbalist.regen(fx(), cards[event.target].body, speed)
			elseif (move == "Protect" and event.type == "shieldGain")
				or (move == "Flare" and event.type == "burnApplied")
				or (move ~= "Flare" and event.type == "damage") then
				if cards[source].art == Acrobat then cards[source].actor.target(cards[event.target].body) end
				if cards[source].art == StormCaller and move == "Attack" and primary and cards[primary] and primary ~= event.target then
					impact = math.max(impact,StormCaller.cast(fx(),cards[primary].body,cards[event.target].body,"ChainLightning",speed))
				elseif cards[source].art == HeroArt.Lancer and HeroArt.Lancer.through and move == "Attack" and primary and cards[primary] and primary ~= event.target then
					impact = math.max(impact, HeroArt.Lancer.through(fx(), cards[primary].body, cards[event.target].body, speed))
				elseif cards[source].art == Duelist then
					impact = Duelist.cast(fx(),cards[source].body,cards[event.target].body,move,speed,flurryHit)
					if move == "Flurry" then onContact(event,impact) end
				else
					impact = cards[source].art.cast(fx(), cards[source].body, cards[event.target].body, move, speed)
				end
			end
		end
	end
	-- Rift Power: each new debuff flies to every Riftwalker on the other side as a thread.
	if #hexed > 0 and Riftwalker and Riftwalker.passive then
		for id, card in cards do
			local u = unitById[id]
			if card.art == Riftwalker and card.actor and u and u.hp > 0 then
				local bodies = {}
				for _, target in hexed do
					local t, c = unitById[target], cards[target]
					if t and c and t.side ~= u.side and #bodies < 3 and not table.find(bodies, c.body) then
						table.insert(bodies, c.body)
					end
				end
				if #bodies > 0 then Riftwalker.passive(fx(), card.body, bodies, speed) end
			end
		end
	end
	return impact
end

local function playEvents(events: { any }, timed: { [any]: boolean })
	local lines = {}
	for _, e in events do
		if e.type == "attack" or e.type == "ability" then
			if not (cards[e.source] and cards[e.source].actor) then lunge(e.source) end
		elseif e.type == "damage" then
			if not timed[e] then damageFeedback(e) end
		elseif e.type == "heal" and e.amount > 0 then
			floatText(e.target, "+" .. e.amount, COLORS.heal)
		elseif e.type == "burnApplied" then
			floatText(e.target, "Burn!", effectColor("Burn"))
		elseif e.type == "poisonApplied" then
			floatText(e.target, "Poison!", effectColor("Poison"))
		elseif e.type == "regenGain" then
			floatText(e.target, "Regen!", effectColor("Regen"))
		elseif e.type == "chillApplied" then
			floatText(e.target, "Chill!", effectColor("Chill"))
		elseif e.type == "frozen" then
			floatText(e.target, "Frozen!", effectColor("Chill"))
		elseif e.type == "trapped" then
			floatText(e.target, "Trapped!", effectColor("Chill"))
		elseif e.type == "globeBreak" then
			floatText(e.target, "Globe breaks!", effectColor("Chill"))
		elseif e.type == "skipped" then
			floatText(e.target, "Skips turn", effectColor("Chill"))
		elseif e.type == "rallyGain" then
			floatText(e.target, "Rally!", effectColor("Rally"))
		elseif e.type == "hasteGain" then
			floatText(e.target, "Faster!", COLORS.ready)
		elseif e.type == "rule" then
			floatText(e.target, e.text, COLORS.ready)
		elseif e.type == "cleanse" then
			floatText(e.target, "Cleansed!", COLORS.heal)
		elseif e.type == "rescue" then
			floatText(e.target, "Rescued!", COLORS.ready)
		elseif e.type == "extraTurn" then
			floatText(e.target, "Extra turn!", COLORS.ready)
		elseif e.type == "marked" then
			floatText(e.target, "Marked!", effectColor("Mark"))
		elseif e.type == "shieldGain" then
			floatText(e.target, "Shield!", effectColor("Shield"))
		elseif e.type == "taunt" then
			floatText(e.target, "Taunt!", effectColor("Taunt"))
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

-- Input ---------------------------------------------------------------------------------

attackButton.Activated:Connect(function()
	choose(0)
end)

local function showSpeed()
	gui:SetAttribute("BattleSpeed", speed)
	speedButton.Text = string.format("Speed: %dx", speed)
	speedButton.BackgroundColor3 = if speed == 3 then Color3.fromRGB(150, 110, 40) elseif speed == 2 then Color3.fromRGB(60, 100, 150) else COLORS.panelLight
end
local function toggleSpeed()
	-- Rift Pass owners also get 3x (set by ShopService). The server checks it too.
	-- Not in a Duo fight, where both players share the speed.
	local top = if player:GetAttribute("RiftPass") == true and not (fighting and you) then 3 else 2
	speed = if speed >= top then 1 else speed + 1
	showSpeed()
	battleAction:FireServer("setSpeed", speed)
	require(script.Parent:WaitForChild("Settings")).set("speed", speed)
end
speedButton.Activated:Connect(toggleSpeed)

local function showAuto()
	local on = autoOn or gui:GetAttribute("AutoLocked") == true -- the Daily Challenge always plays itself
	gui:SetAttribute("BattleAuto", on)
	autoButton.Text = if on then "Auto: ON" else "Auto: OFF"
	autoButton.BackgroundColor3 = if on then Color3.fromRGB(60, 130, 80) else COLORS.panelLight
	if autoOn then
		awaitingUnit = nil
		attackButton.Visible = false
	end
end
local function toggleAuto()
	if fighting and gui:GetAttribute("AutoLocked") then
		showToast("The Daily Challenge always plays on Auto.")
		return
	end
	autoOn = not autoOn
	showAuto()
	battleAction:FireServer("setAuto", autoOn)
	require(script.Parent:WaitForChild("Settings")).set("auto", autoOn)
end
autoButton.Activated:Connect(toggleAuto)

-- Keyboard shortcuts (listed on the Controls page of Settings): Space attacks, 1 to 4 use the
-- hero's abilities, A switches Auto, S changes the speed. Only when the
-- matching button could be pressed.
local ABILITY_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 }
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not fighting or not gui.Enabled or UserInputService:GetFocusedTextBox() then
		return
	end
	if gui:GetAttribute("Center") == "panel" or gui:GetAttribute("Window") == true then
		return -- a hub page or window covers the fight
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.Space then
		if awaitingUnit and attackButton.Visible then
			choose(0)
		end
	elseif ABILITY_KEYS[key] then
		local slot = ABILITY_KEYS[key]
		if awaitingUnit and table.find(readyList, slot) then
			choose(slot)
		end
	elseif key == Enum.KeyCode.A then
		if autoButton.Visible then
			toggleAuto()
		end
	elseif key == Enum.KeyCode.S then
		if speedButton.Visible then
			toggleSpeed()
		end
	end
end)

-- Both sets of controls use the same battle state and server requests.
local tapSurrender: () -> () -- below: the old Surrender button and the hub's both call it
do
	local controls = Instance.new("BindableEvent")
	controls.Name = "HubControls"
	controls.Event:Connect(function(command)
		if command == "Speed" then toggleSpeed()
		elseif command == "Auto" then toggleAuto()
		elseif command == "Surrender" and endButton.Visible then tapSurrender()
		elseif command == "Attack" and attackButton.Visible then choose(0) end
	end)
	controls.Parent = gui
	showSpeed()
	showAuto()
end

-- Auto and speed come back the way the player left them, once their saved settings arrive.
do
	local Settings = require(script.Parent:WaitForChild("Settings"))
	local function applySpeed()
		local top = if player:GetAttribute("RiftPass") == true then 3 else 2
		local saved = math.min(Settings.get("speed"), top)
		if saved ~= speed then
			speed = saved
			showSpeed()
			battleAction:FireServer("setSpeed", speed)
		end
	end
	local function applyAuto()
		if Settings.get("auto") ~= autoOn then
			autoOn = Settings.get("auto")
			showAuto()
			battleAction:FireServer("setAuto", autoOn)
		end
	end
	Settings.changed:Connect(function(key)
		if key == "speed" then
			applySpeed()
		elseif key == "auto" then
			applyAuto()
		end
	end)
	player:GetAttributeChangedSignal("RiftPass"):Connect(function()
		if Settings.get("speed") == 3 then -- the pass can load after the settings
			applySpeed()
		end
	end)
	if Settings.get("speed") ~= Settings.DEFAULTS.speed then
		applySpeed()
	end
	if Settings.get("auto") ~= Settings.DEFAULTS.auto then
		applyAuto()
	end
end

-- Campaign Auto retry and Auto next have no button in a fight: they live only in Settings (Gabr).

-- Surrender asks for a second tap, so a stray tap never throws a fight away.
local endConfirm = 0 -- 0 = not asking; otherwise the id of the current question
local endAsked = 0
local function resetEndButton()
	endConfirm = 0
	endButton.Text = "Surrender"
	endButton.BackgroundColor3 = COLORS.panelLight
	gui:SetAttribute("SurrenderAsk", false)
end
function tapSurrender()
	if endConfirm == 0 then
		endAsked += 1
		local id = endAsked
		endConfirm = id
		endButton.Text = "Tap to confirm"
		endButton.BackgroundColor3 = COLORS.red
		gui:SetAttribute("SurrenderAsk", true)
		task.delay(3, function()
			if endConfirm == id then
				resetEndButton()
			end
		end)
	else
		resetEndButton()
		endButton.Visible = false
		attackButton.Visible = false
		awaitingUnit = nil
		logLabel.Text = "Surrendering..."
		battleAction:FireServer("endBattle")
	end
end
endButton.Activated:Connect(tapSurrender)

-- Phone layout: collapse the left column into one Menu button (D-060).
local menuTop: number? = nil -- pixels: set by applyTopbar when Settings, Shop and Social stack down the left edge
local function applyInputLayout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local guided = gui:GetAttribute("Tutorial") == true -- no side buttons then
	menuButton.Visible = touch and not guided
	leftColumn.Visible = not touch and not guided
	if menuTop then
		menuButton.Position = UDim2.new(0.01, 0, 0, menuTop)
		leftColumn.Position = UDim2.new(0.01, 0, 0, menuTop + menuButton.AbsoluteSize.Y + 6)
	elseif touch then
		menuButton.Position = UDim2.fromScale(0.01, 0.16)
		leftColumn.Position = UDim2.fromScale(0.01, 0.26)
	else
		leftColumn.Position = UDim2.fromScale(0.01, 0.16)
	end
end
menuButton.Activated:Connect(function()
	leftColumn.Visible = not leftColumn.Visible
end)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyInputLayout)
gui:GetAttributeChangedSignal("Tutorial"):Connect(applyInputLayout)
applyInputLayout()

-- Roblox's own buttons sit in the top corners, so Settings, Shop and Social start after them,
-- in one row left of the stage banner (which starts at 27% of the width).
local function applyTopbar()
	local width = root.AbsoluteSize.X
	local free = GuiService.TopbarInset
	local edge = root.AbsolutePosition.X - gui.AbsolutePosition.X -- Roblox measures from the screen's edge
	local left = math.max(width * 0.01, if free.Width > 0 then free.Min.X + 4 - edge else 0)
	local gap = width * 0.006
	-- The row ends before the banner (starts at 0.255), so the two never overlap.
	local w = math.min(width * 0.07, (width * 0.248 - left - 2 * gap) / 3)
	if w >= width * 0.04 then
		menuTop = nil
		for i, b in { settingsButton, shopTop, socialTop } do
			b.Position = UDim2.new(0, left + (i - 1) * (w + gap), 0.015, 0)
			b.Size = UDim2.new(0, w, 0.06, 0)
		end
	else
		-- No room beside Roblox's buttons (an upright phone): stack the three down the left edge just under
		-- Roblox's top bar, and the Menu button below them.
		local size = math.clamp(width * 0.1, 32, 44)
		local top = (if free.Height > 0 then free.Max.Y else 0) + 4 - (root.AbsolutePosition.Y - gui.AbsolutePosition.Y)
		for i, b in { settingsButton, shopTop, socialTop } do
			b.Position = UDim2.new(0.01, 0, 0, top + (i - 1) * (size + 4))
			b.Size = UDim2.fromOffset(size, size)
		end
		menuTop = top + 3 * (size + 4) + 2
	end
	applyInputLayout()
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applyTopbar)
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyTopbar)
applyTopbar()

-- Server messages ------------------------------------------------------------------------

-- A new server state supersedes a pending impact if the client falls behind.
local revision = 0
local stateRevision = 0 -- counts only turn and action messages (the ones that carry a new state)
local bossName: string? = nil -- this chapter's name for its boss
battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "auto" then -- auto replay turned Auto on
		autoOn = message.auto
		showAuto()
		if message.speed then -- farming picked up again after a rejoin
			speed = message.speed
			showSpeed()
		end
		return
	end
	if message.type == "guide" then
		return -- Tutorial.client.luau draws these
	end
	if message.type == "focus" then
		setFocus(message.unit)
		return
	end
	if message.type == "duoSignal" then
		signals.show(partnerName, message.id, message.target)
		return
	end
	if string.sub(message.type, 1, 3) == "duo" then
		return -- the hub's Duo Tower screen handles these
	end
	if string.sub(message.type, 1, 4) == "echo" then
		return -- EchoDuelsUI.client.luau handles these
	end
	if message.type == "partnerTurn" then -- Duo Tower: the partner is picking a move
		timerToken += 1
		local token = timerToken
		local who = nameOf(message.unit)
		task.spawn(function()
			for left = message.seconds or 10, 1, -1 do
				if timerToken ~= token or not fighting then
					return
				end
				logLabel.Text = string.format("%s is choosing for %s...  %d", partnerName, who, left)
				task.wait(1)
			end
		end)
		return
	end
	revision += 1
	local kind = message.type
	if kind == "start" then
		bossName = if message.mode == "campaign" then Story.bossName(message.fight) else nil
	end
	if bossName and message.state then
		for _, u in message.state.units do
			if u.defId == "Boss" then
				u.name = bossName
			end
		end
	end
	if kind == "start" then
		fighting = true
		Fields.battle(message.mode, message.fight)
		if message.mode == "tutorial" then
			gui:SetAttribute("Tutorial", true)
		end
		stageName.Text = if message.mode == "campaign" then Story.stageTitle(message.fight) else message.name
		fightNote = message.info or ""
		you = if message.mode == "duo" then message.you else nil
		partnerName = message.partner or ""
		signals.setOpen(you ~= nil)
		setFocus(nil)
		canFocus = message.mode ~= "tutorial" and message.mode ~= "echo" and not message.autoLocked
		gui:SetAttribute("AutoLocked", message.autoLocked == true)
		showAuto()
		resetEndButton()
		endButton.Visible = message.mode ~= "tutorial"
		logLabel.Text = ""
		unitById = {}
		for _, u in message.state.units do
			unitById[u.id] = u
		end
		buildCards(message.state)
		buildPortraits(message.state)
		bottomBar.Visible = true
		render(message.state)
		riftEntrance()
	elseif kind == "join" then -- a new teammate runs in from the left, and the others make room
		local from = {}
		for id, card in cards do
			from[id] = card.frame.Position
		end
		for _, u in message.state.units do
			unitById[u.id] = u
		end
		buildCards(message.state)
		buildPortraits(message.state)
		render(message.state)
		for id, card in cards do
			local to = card.frame.Position
			card.frame.Position = from[id] or UDim2.fromScale(-0.3, to.Y.Scale)
			TweenService:Create(card.frame, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Position = to }):Play()
		end
		local joined = {}
		for id in cards do
			if not from[id] then joined[id] = true end
		end
		riftEntrance(joined)
	elseif kind == "turn" or kind == "action" then
		-- In Duo Tower the timer may have picked for us, or the partner chose early: the prompt and countdown are over.
		timerToken += 1
		awaitingUnit = nil
		attackButton.Visible = false
		for _, u in message.state.units do
			unitById[u.id] = u
		end
		if focusId and not unitById[focusId].alive then
			setFocus(nil)
		end
		stateRevision += 1
		local myState = stateRevision
		local timed = {}
		local impact = playAnimations(message.events, timed)
		if impact > 0 then
			task.wait(impact)
		end
		-- Only a newer turn or action replaces this one's drawing. Before, any newer message (the "await"
		-- prompt, or the "end" of the fight) dropped the whole update when an animation ran longer than the
		-- server's pause: lost log lines, stale health, and a defeated enemy left standing behind Victory.
		playEvents(message.events, timed)
		if myState == stateRevision then
			render(message.state)
		end
	elseif kind == "await" then
		awaitingUnit = message.unit
		readyList = message.ready
		attackButton.Visible = true
		logLabel.Text = string.format("%s's turn: tap a ready ability, or Attack.", nameOf(message.unit))
		timerToken += 1
		if message.seconds then -- Duo Tower: auto picks when the time runs out
			local token, unit = timerToken, message.unit
			task.spawn(function()
				for left = message.seconds, 1, -1 do
					if timerToken ~= token or awaitingUnit ~= unit then
						return
					end
					logLabel.Text = string.format("%s's turn: tap a ready ability, or Attack.  %d", nameOf(unit), left)
					task.wait(1)
				end
			end)
		end
		if snapshot then
			render(snapshot)
		end
	elseif kind == "end" then
		timerToken += 1
		awaitingUnit = nil
		attackButton.Visible = false
		resetEndButton()
		endButton.Visible = false
		if message.result == "win" then
			for id, card in cards do
				local u = unitById[id]
				if card.actor and card.art and card.art.perform and u and u.side == "P" and u.hp > 0 then
					card.art.perform(fx(), card.body, "Victory", 1)
				end
			end
		end
		logLabel.Text = if message.result == "win" then "Victory!"
			elseif message.result == "quit" then "Battle ended"
			elseif message.result == "draw" then "Draw"
			else "Defeat"
		fighting = false
		canFocus = false
		signals.setOpen(false)
		if gui:GetAttribute("Center") == "card" then
			gui:SetAttribute("Center", "battle")
		end
		refreshCenter()
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
noticeGui.Parent = gui.Parent
battleAction:FireServer("hello")
