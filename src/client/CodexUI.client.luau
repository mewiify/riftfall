--!strict
-- The Codex (Earl, 2026-12-17): one button, four tabs.
--   Combos   the launch combos. Tap a found one for its page (ComboHints.page); missing ones show a
--            hint that grows with the roster (ComboHints.hint, Earl 2026-12-20).
--   Enemies  the Herbalist's Leftover notes, opened by meeting each enemy.
--   Laws     the Laws of Moments: six laws and an empty seventh slot.
--   Archive  replays the story scenes of every cleared campaign stage.
-- Hero backstories are on each hero's page (Backstory.luau), not here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local StoryScene = require(script.Parent:WaitForChild("StoryScene"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lore = require(Shared:WaitForChild("Codex"):WaitForChild("Lore"))
local ComboHints = require(Shared:WaitForChild("Codex"):WaitForChild("ComboHints"))
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local EnemyData = require(Shared:WaitForChild("Combat"):WaitForChild("EnemyData"))
local Campaign = require(Shared:WaitForChild("Progression"):WaitForChild("Campaign"))
local Story = require(Shared:WaitForChild("Progression"):WaitForChild("Story"))

local COLORS = UIKit.COLORS
local make = UIKit.make
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local hubRequest = remotes:WaitForChild("HubRequest") :: RemoteFunction
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local playerGui = player:WaitForChild("PlayerGui")
local battleGui = playerGui:WaitForChild("RiftfallGui")

local TABS = { "Combos", "Enemies", "Laws", "Archive" }
local NO_TEAM = { Front = {}, Back = {} }

local gui = make("ScreenGui", {
	Name = "CodexGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 13, -- above the hub (12), below the fight results screen (14)
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local stage = UIKit.stage(gui)

-- In the hub the Codex icon sits in the side menu (HubView menu()) and fires OpenCodex.
-- This button is only for a fight, where the hub is hidden: it sits under the right ribbon.
-- Hidden during the guided first battle and while a fight's results show.
local openButton = UIKit.button({
	Name = "OpenCodex",
	Text = "Codex",
	BackgroundColor3 = COLORS.blue,
	MaxText = 22,
	Visible = false,
})
local function hubShowing(): boolean
	local styled = playerGui:FindFirstChild("RiftfallHubView")
	return styled ~= nil and styled:IsA("ScreenGui") and styled.Enabled
end
local function blocked(): boolean
	local results = playerGui:FindFirstChild("RiftfallResults")
	return battleGui:GetAttribute("Tutorial") == true or (results ~= nil and results:IsA("ScreenGui") and results.Enabled)
end
local function follow()
	if blocked() then
		openButton.Visible = false
		return
	end
	if hubShowing() then
		openButton.Visible = false -- the hub has its own Codex icon
		return
	end
	-- During a fight: sit under the right ribbon (ends at 0.698), above the Surrender button (starts at 0.795).
	if openButton.Parent ~= stage then
		openButton.Parent = stage
	end
	openButton.Position = UDim2.fromScale(0.89, 0.708)
	openButton.Size = UDim2.fromScale(0.1, 0.075)
	openButton.ZIndex = 1
	openButton.Visible = true
end
task.spawn(function()
	while true do
		pcall(follow)
		task.wait(0.2)
	end
end)

local panel = make("Frame", {
	Name = "Codex",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UIKit.WINDOW_BIG,
	BackgroundColor3 = COLORS.panel,
	Visible = false,
	Active = true, -- taps on the window don't fall through to the hub
	ZIndex = 10,
}, { UIKit.corner(0.04), UIKit.outline(3) })
panel.Parent = stage
-- A shade behind the window, like News and Shop: the hub can't be used (or another window opened) under it.
-- Tapping the shade closes the Codex.
local shade = UIKit.dim(gui, COLORS.bg, 0.35)
shade.Visible = false
stage.ZIndex = 2
shade.Activated:Connect(function()
	panel.Visible = false
end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	shade.Visible = panel.Visible
end)

UIKit.label({
	Position = UDim2.fromScale(0.03, 0.02),
	Size = UDim2.fromScale(0.3, 0.09),
	Text = "Codex",
	TextXAlignment = Enum.TextXAlignment.Left,
	MaxText = 34,
	ZIndex = 11,
}).Parent = panel
local counter = UIKit.label({
	Position = UDim2.fromScale(0.55, 0.03),
	Size = UDim2.fromScale(0.29, 0.07),
	Text = "",
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Right,
	MaxText = 20,
	ZIndex = 11,
})
counter.Parent = panel

local tabButtons: { [string]: TextButton } = {}
for i, name in TABS do
	local b = UIKit.button({
		Position = UDim2.fromScale(0.03 + (i - 1) * 0.16, 0.13),
		Size = UDim2.fromScale(0.15, if UIKit.isPhone() then 0.1 else 0.08),
		Text = name,
		ZIndex = 11,
	})
	b.Parent = panel
	tabButtons[name] = b
end

local list = make("ScrollingFrame", {
	Name = "Entries",
	Position = UDim2.fromScale(0.03, 0.24),
	Size = UDim2.fromScale(0.94, 0.73),
	BackgroundColor3 = COLORS.inset,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 8,
	ZIndex = 11,
}, {
	UIKit.corner(0.03),
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	make("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 16),
	}),
})
list.Parent = panel

gui.Parent = playerGui

-- Building blocks -----------------------------------------------------------------------

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A block of wrapped text that grows to fit. size is in pixels at 800 px screen height.
local function text(parent: Instance, s: string, size: number, color: Color3?, font: Enum.Font?): TextLabel
	local l = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = s,
		RichText = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = math.max(UIKit.px(size), math.min(size, 11)), -- phones would shrink the small lines to half
		TextColor3 = color or COLORS.text,
		Font = font or Enum.Font.BuilderSans,
		LayoutOrder = nextOrder(),
		ZIndex = 12,
	})
	l.Parent = parent
	return l
end

-- One entry: a card that holds a column of lines.
local function card(locked: boolean?): Frame
	local f = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = if locked then COLORS.cooling else COLORS.panelLight,
		BackgroundTransparency = if locked then 0.4 else 0.15,
		LayoutOrder = nextOrder(),
		ZIndex = 11,
	}, {
		UIKit.corner(0.08),
		make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
	})
	f.Parent = list
	return f
end

local function heroName(id: string): string
	local def = (HeroData :: any)[id]
	return if def and def.name then def.name else id
end

-- Tabs ----------------------------------------------------------------------------------

local view: any = nil
local current = "Combos"

local openCombo: string? = nil -- the found combo whose page is open
local redraw: () -> ()

-- The payoff hero's portrait, if the hero has art yet.
local function portrait(parent: Instance, id: string)
	local holder = make("Frame", {
		Size = UDim2.new(0, UIKit.px(110), 0, UIKit.px(110)),
		BackgroundColor3 = COLORS.panel,
		LayoutOrder = nextOrder(),
		ZIndex = 12,
	}, { UIKit.corner(0.5) :: Instance })
	holder.Parent = parent
	local ok, shown = pcall(function()
		local art = require(script.Parent:WaitForChild("HeroArt"))[id]
		return art and art.ready and art.icon(holder, 0, 0.84)
	end)
	if not ok or not shown then
		text(holder, heroName(id), 15, COLORS.muted)
	end
end

local function drawComboPage(page: any)
	local back = UIKit.button({
		Size = UDim2.new(0.2, 0, 0, math.max(30, UIKit.px(40))),
		Text = "Back",
		BackgroundColor3 = COLORS.panelLight,
		MaxText = 18,
		ZIndex = 12,
	})
	back.LayoutOrder = nextOrder()
	back.Parent = list
	back.Activated:Connect(function()
		openCombo = nil
		redraw()
	end)
	local c = card(false)
	text(c, page.name, 26, COLORS.active, Enum.Font.BuilderSansExtraBold)
	portrait(c, page.hero)
	text(c, page.rule, 18)
	text(c, "Payoff hero: " .. page.heroName, 16, COLORS.muted)
	if #page.setupHeroes > 0 then
		text(c, "Your heroes who can set it up: " .. ComboHints.names(page.setupHeroes), 16)
	else
		text(c, "None of your heroes can set it up yet.", 16, COLORS.muted)
	end
end

local function drawCombos()
	local found = (view and view.combos) or {}
	local heroes = (view and view.heroes) or {}
	local count = 0
	for _, combo in Lore.COMBOS do
		if found[combo.name] == true then
			count += 1
		end
	end
	counter.Text = string.format("%d / %d found", count, #Lore.COMBOS)
	local open = if openCombo then ComboHints.page(openCombo, found, heroes) else nil
	if open then
		drawComboPage(open)
		return
	end
	openCombo = nil
	for _, combo in Lore.COMBOS do
		local page = ComboHints.page(combo.name, found, heroes)
		local c = card(page == nil)
		if page then
			text(c, combo.name, 22, COLORS.active, Enum.Font.BuilderSansExtraBold)
			text(c, page.rule, 17)
			text(c, "Payoff hero: " .. page.heroName, 15, COLORS.muted)
			local tap = UIKit.button({
				Size = UDim2.new(0.22, 0, 0, math.max(30, UIKit.px(34))),
				Text = "Open page",
				BackgroundColor3 = COLORS.purple,
				MaxText = 16,
				ZIndex = 12,
			})
			tap.LayoutOrder = nextOrder()
			tap.Parent = c
			tap.Activated:Connect(function()
				openCombo = combo.name
				redraw()
			end)
		else
			local hint = ComboHints.hint(combo.name, found, heroes)
			text(c, if hint then hint.title else "???", 22, COLORS.muted, Enum.Font.BuilderSansExtraBold)
			local lines: { string } = if hint then hint.lines else {}
			for i, line in lines do
				text(c, line, if i == 1 then 17 else 15, COLORS.muted)
			end
		end
	end
	text(list, string.format("Each new combo you land in battle pays %d gems.", Lore.COMBO_GEMS), 15, COLORS.muted)
end

-- Enemies count as met once the player has cleared a stage they appear in.
local function metEnemies(): { [string]: boolean }
	local met: { [string]: boolean } = {}
	if not view then
		return met
	end
	local cleared = if view.campaignDone then #Campaign else (view.stage or 1) - 1
	for i = 1, cleared do
		local stageDef = Campaign[i]
		for _, row in { "Front", "Mid", "Back" } do
			for _, id in (stageDef.enemies :: any)[row] or {} do
				met[id] = true
			end
		end
	end
	if (view.bossWins or 0) > 0 then
		met.ClockBoss = true
	end
	return met
end

local function drawEnemies()
	local met = metEnemies()
	local count = 0
	for _, id in Lore.ENEMY_ORDER do
		local def = (EnemyData :: any)[id]
		local name = if def then def.name else id
		local c = card(not met[id])
		if met[id] then
			count += 1
			text(c, name, 22, COLORS.active, Enum.Font.BuilderSansExtraBold)
			text(c, "<i>\"" .. Lore.LEFTOVERS[id] .. "\"</i>", 18)
			text(c, "Leftover note, written by the Herbalist", 14, COLORS.muted)
		else
			text(c, "???", 22, COLORS.muted, Enum.Font.BuilderSansExtraBold)
			text(c, "Meet this enemy to read its note.", 16, COLORS.muted)
		end
	end
	counter.Text = string.format("%d / %d met", count, #Lore.ENEMY_ORDER)
end

local function drawLaws()
	text(list, "The Laws of Moments", 22, COLORS.active, Enum.Font.BuilderSansExtraBold)
	for i = 1, Lore.LAW_SLOTS do
		local law = Lore.LAWS[i]
		local c = card(law == nil)
		if law then
			text(c, string.format("%d. %s", i, law.title), 19, COLORS.text, Enum.Font.BuilderSansBold)
			if law.text ~= "" then
				text(c, law.text, 17, COLORS.muted)
			end
		else
			text(c, string.format("%d.", i), 19, COLORS.muted, Enum.Font.BuilderSansBold)
		end
	end
	counter.Text = string.format("%d laws", #Lore.LAWS)
end

local function drawArchive()
	local cleared = if view and view.campaignDone then #Campaign elseif view then (view.stage or 1) - 1 else 0
	local team = if view and view.team then view.team else NO_TEAM
	local lastChapter = 0
	local scenes = 0
	for i = 1, cleared do
		local chapter = tonumber(string.match(Campaign[i].name, "^(%d+)%-")) or 0
		local hasBefore = Story.scene(i, "before", team) ~= nil
		local hasAfter = Story.scene(i, "after", team) ~= nil
		if hasBefore or hasAfter then
			if chapter ~= lastChapter then
				lastChapter = chapter
				text(list, string.format("Chapter %d: %s", chapter, Story.place(chapter) or ""), 22, COLORS.active, Enum.Font.BuilderSansExtraBold)
			end
			local row = make("Frame", {
				Size = UDim2.new(1, 0, 0, UIKit.px(46)),
				BackgroundColor3 = COLORS.panelLight,
				BackgroundTransparency = 0.15,
				LayoutOrder = nextOrder(),
				ZIndex = 11,
			}, { UIKit.corner(0.2) })
			row.Parent = list
			UIKit.label({
				Position = UDim2.fromScale(0.02, 0.1),
				Size = UDim2.fromScale(0.6, 0.8),
				Text = Story.stageTitle(i),
				TextXAlignment = Enum.TextXAlignment.Left,
				MaxText = 20,
				ZIndex = 12,
			}).Parent = row
			for n, when in { "before", "after" } do
				if (when == "before" and hasBefore) or (when == "after" and hasAfter) then
					scenes += 1
					local b = UIKit.button({
						Position = UDim2.fromScale(0.64 + (n - 1) * 0.18, 0.1),
						Size = UDim2.fromScale(0.16, 0.8),
						Text = if when == "before" then "Before" else "After",
						BackgroundColor3 = COLORS.purple,
						MaxText = 18,
						ZIndex = 12,
					})
					b.Parent = row
					b.Activated:Connect(function()
						panel.Visible = false
						StoryScene.replay(i, when, team)
						panel.Visible = true
					end)
				end
			end
		end
	end
	if scenes == 0 then
		text(list, "Clear campaign stages to keep their story scenes here.", 17, COLORS.muted)
	end
	counter.Text = string.format("%d scenes", scenes)
end

local DRAW = { Combos = drawCombos, Enemies = drawEnemies, Laws = drawLaws, Archive = drawArchive }

function redraw()
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	order = 0
	list.CanvasPosition = Vector2.zero
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == current then COLORS.yellow else COLORS.panelLight
	end
	DRAW[current]()
end

local function refresh()
	local ok, res = pcall(function()
		return hubRequest:InvokeServer("get")
	end)
	if ok and type(res) == "table" and res.view then
		view = res.view
	end
end

for name, b in tabButtons do
	b.Activated:Connect(function()
		current = name
		openCombo = nil
		redraw()
	end)
end
local function toggle()
	if panel.Visible then
		panel.Visible = false
		return
	end
	refresh()
	panel.Visible = true
	redraw()
end
openButton.Activated:Connect(toggle)
local openEvent = make("BindableEvent", { Name = "OpenCodex" }) -- fired by the hub's Codex icon
openEvent.Event:Connect(toggle)
openEvent.Parent = playerGui
UIKit.closeButton(panel, function()
	panel.Visible = false
end)

-- "New combo!" notices when a battle finds one -----------------------------------------
-- They go through the battle screen's notice line (the "Toast" attribute), which takes the log
-- line's spot, so they never cover the stage name. Several finds show one after another.

-- Ask the hub to fetch fresh data, so the gem count on screen goes up right away.
local function refreshHub()
	local hub = playerGui:FindFirstChild("RiftfallHub")
	local control = hub and hub:FindFirstChild("DevControl")
	if control and control:IsA("BindableFunction") then
		task.spawn(function()
			pcall(function()
				control:Invoke("get")
			end)
		end)
	end
end

local queue: { string } = {}
local showing = false
local function showNext()
	if showing or #queue == 0 then
		return
	end
	showing = true
	battleGui:SetAttribute("Toast", table.remove(queue, 1) :: string)
	task.delay(2.6, function()
		showing = false
		showNext()
	end)
end
battleEvent.OnClientEvent:Connect(function(message: any)
	if type(message) ~= "table" then
		return
	end
	-- A fight that ends closes the Codex, so the hub isn't covered when the player comes back.
	-- Not when Auto retry or Auto next starts another fight right away: the player may be reading.
	if message.type == "end" and not message.replay then
		panel.Visible = false
	end
	if type(message.codex) ~= "table" then
		return
	end
	for _, found in message.codex do
		table.insert(queue, string.format("New combo: %s!  +%d gems", tostring(found.name), found.gems or 0))
	end
	showNext()
	refreshHub()
end)
