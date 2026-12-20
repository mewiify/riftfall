--!strict
-- The dev panel: a small window with cheats for testing. Open it with the DEV tab on the left edge or
-- with F2. The server decides who may use it (DevService.server.luau); nobody else gets to see it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local devRequest = remotes:WaitForChild("DevRequest") :: RemoteFunction
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent

local first = devRequest:InvokeServer("hello")
if not first or not first.ok then
	return
end

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local EnemyData = require(Shared.Combat:WaitForChild("EnemyData"))
local Progression = Shared:WaitForChild("Progression")
local Campaign = require(Progression:WaitForChild("Campaign"))
local Config = require(Progression:WaitForChild("Config"))
local Tweaks = require(Shared:WaitForChild("Dev"):WaitForChild("Tweaks"))

local COLORS = UIKit.COLORS
local make = UIKit.make
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local devControl = playerGui:WaitForChild("RiftfallHub"):WaitForChild("DevControl") :: BindableFunction

for id, value in first.result.tweaks do
	Tweaks.set(id, value)
end

-- State -----------------------------------------------------------------------------

local TABS = { "Summon", "Heroes", "Money", "Progress", "Battle", "Tweaks" }
local tab = "Summon"
local view: any = nil -- the player's data, as the hub screens see it
local selected = "Pyre" -- the hero picked in the grid, shared by every tab
local tweakGroup = "Heroes"
local tweakEnemy = "Grunt"
local cheats = { god = first.result.god, oneHit = first.result.oneHit }
local armed: string? = nil -- a button that needs a second tap
local busy = false

local draw: () -> ()

-- Window ----------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "DevGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 13,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local stage = UIKit.stage(gui)

local function rounded(pixels: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, pixels) })
end

local opener = UIKit.button({
	Name = "Open", Position = UDim2.fromScale(0.015,0.836), Size = UDim2.fromScale(0.096,0.055),
	BackgroundColor3 = COLORS.inset, TextColor3 = COLORS.active, MaxText = 16, Text = "Dev", Icon = "Settings", IconSide = "Left",
})
opener.Parent = stage
UIKit.dock(opener, stage, true)

local WIDTH, TALLEST = 568, 787
local window = make("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 26),
	BackgroundColor3 = COLORS.bg,
	BorderSizePixel = 0,
	Active = true, -- taps on the window must not reach the game behind it
	Visible = false,
}, { rounded(15) })
UIKit.panel(window)
window.Parent = stage
local scale = make("UIScale", {})
scale.Parent = window

-- The same size in the hand on every screen: it grows on large monitors and gets shorter on phones.
local function fit()
	local size = stage.AbsoluteSize
	if size.X < 1 or size.Y < 1 then return end
	scale.Scale = math.min(math.clamp(size.Y / 890, 0.83, 2), math.max(0.1, (size.X - 24) / WIDTH))
	window.Size = UDim2.fromOffset(WIDTH, math.clamp((size.Y-74)/scale.Scale, 205, TALLEST))
end
stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

local function text(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = Enum.Font.BuilderSansMedium,
		TextColor3 = COLORS.text,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for key, value in props do
		base[key] = value
	end
	return make("TextLabel", base)
end

local function plainButton(caption: string, color: Color3?): TextButton
	local b = make("TextButton", {
		BackgroundColor3 = if color == COLORS.yellow then COLORS.active else color or COLORS.panelLight,
		BorderSizePixel = 0, Font = Enum.Font.BuilderSansBold, TextColor3 = if color == COLORS.yellow then COLORS.bg else COLORS.text,
		TextScaled = true, Text = caption, Name = caption,
	}, { rounded(7), UIKit.shade(0.81), make("UITextSizeConstraint", { MaxTextSize = 18 }),
		make("UIPadding",{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4)}) })
	UIKit.trim(b, COLORS.muted, 0.64)
	return b
end

UIKit.icon("Settings", {Position=UDim2.fromOffset(16,9), Size=UDim2.fromOffset(42,42)}).Parent = window
text({ Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(290, 42), Text = "Developer tools", TextColor3=COLORS.active, FontFace = UIKit.TITLE_FONT, TextSize = 24 }).Parent = window
text({ Position = UDim2.fromOffset(364, 11), Size = UDim2.fromOffset(116, 36), Text = "F2 to toggle", TextColor3=COLORS.muted, TextXAlignment=Enum.TextXAlignment.Right, TextSize=14 }).Parent = window
local close = plainButton("Close")
close.Position = UDim2.new(1, -76, 0, 12)
close.Size = UDim2.fromOffset(64, 34)
close.Parent = window

local tabBar = make("Frame", { Name = "Tabs", Position = UDim2.fromOffset(14, 62), Size = UDim2.new(1, -28, 0, 42), BackgroundTransparency = 1 }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
tabBar.Parent = window
local tabButtons = {}
for i, name in TABS do
	local b = plainButton(name)
	b.Name = "Tab"..name
	b.LayoutOrder = i
	b.Size = UDim2.new(1 / #TABS, -5, 1, 0)
	b.Parent = tabBar
	tabButtons[name] = b
end

local body = make("ScrollingFrame", {
	Name = "Body",
	Position = UDim2.fromOffset(14, 114),
	Size = UDim2.new(1, -28, 1, -154),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = COLORS.active,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
})
body.Parent = window

local status = text({ Position = UDim2.new(0, 12, 1, -30), Size = UDim2.new(1, -24, 0, 28), Text = "Choose a tab to inspect or change test data.", TextColor3 = COLORS.muted, TextTruncate = Enum.TextTruncate.AtEnd })
status.Parent = window

local function say(message: string, bad: boolean?)
	status.Text = message
	status.TextColor3 = if bad then COLORS.hpEnemy else COLORS.heal
end

-- Requests --------------------------------------------------------------------------

-- Asks the server, then refreshes the hub and this window. Returns the result, or nil if it failed.
local function ask(action: string, arg: any?, done: string, refresh: string?): any
	if busy then
		return nil
	end
	busy = true
	local ok, res = pcall(function()
		return devRequest:InvokeServer(action, arg)
	end)
	busy = false
	if not ok or not res or not res.ok then
		say(if ok and res and res.message then res.message else "Couldn't reach the server", true)
		return nil
	end
	view = devControl:Invoke(refresh or "refresh") or view
	say(done)
	draw()
	return res
end

local function owned(id: string): any
	if view then
		for _, hero in view.heroes do
			if hero.id == id then
				return hero
			end
		end
	end
	return nil
end

-- Building blocks -------------------------------------------------------------------

local content: Frame -- everything in the open tab
local order = 0

local function row(height: number): Frame
	order += 1
	local frame = make("Frame", { Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1, LayoutOrder = order })
	frame.Parent = content
	return frame
end

local function section(title: string)
	local line = row(32)
	make("Frame",{Position=UDim2.fromOffset(5,16), Size=UDim2.fromOffset(8,8),Rotation=45,BorderSizePixel=0,BackgroundColor3=COLORS.active}).Parent=line
	local heading=text({Position=UDim2.fromOffset(24,3), Size=UDim2.new(1,-28,1,-3), Text=title, Font=Enum.Font.BuilderSansBold, TextColor3=COLORS.active, TextScaled=true})
	make("UITextSizeConstraint",{MaxTextSize=19}).Parent=heading
	heading.Parent=line
end

local function note(message: string)
	local frame = row(0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	text({ Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = message, TextWrapped = true, TextColor3 = COLORS.muted, TextSize = 12 }).Parent = frame
end

type Choice = { [number]: any } -- caption, what it does, color

local function buttons(list: { Choice })
	local frame = row(36)
	for i, entry in list do
		local b = plainButton(entry[1], entry[3])
		b.Position = UDim2.new((i - 1) / #list, 2, 0, 0)
		b.Size = UDim2.new(1 / #list, -4, 1, 0)
		b.Parent = frame
		b.Activated:Connect(entry[2])
	end
end

-- A button that wipes something, so it wants a second tap.
local function risky(caption: string, sure: string, action: () -> ())
	buttons({ { if armed == caption then sure else caption, function()
		if armed == caption then
			armed = nil
			action()
		else
			armed = caption
			draw()
		end
	end, COLORS.red } })
end

-- A name, a box with the number in it, and buttons that use what was typed.
local function field(name: string, value: any, list: { Choice })
	local frame = row(36)
	text({ Size = UDim2.new(0.42, -4, 1, 0), Position = UDim2.fromOffset(2, 0), Text = name, TextTruncate = Enum.TextTruncate.AtEnd }).Parent = frame
	local box = make("TextBox", {
		Position = UDim2.fromScale(0.42, 0),
		Size = UDim2.new(0.26, -4, 1, 0),
		BackgroundColor3 = COLORS.inset,
		BorderSizePixel = 0,
		Font = Enum.Font.BuilderSansMedium,
		TextColor3 = COLORS.text,
		TextSize = 14,
		ClearTextOnFocus = false,
		Text = tostring(value),
	}, { rounded(6) })
	UIKit.trim(box, COLORS.active, 0.62)
	box.Parent = frame
	local function use(action: (number?) -> ())
		action(tonumber((box.Text:gsub("[,%s]", ""))))
	end
	for i, entry in list do
		local b = plainButton(entry[1], entry[3])
		b.Position = UDim2.new(0.68 + (i - 1) * 0.32 / #list, 2, 0, 0)
		b.Size = UDim2.new(0.32 / #list, -4, 1, 0)
		b.Parent = frame
		b.Activated:Connect(function()
			use(entry[2])
		end)
	end
	box.FocusLost:Connect(function(enter)
		if enter then
			use(list[1][2])
		end
	end)
end

-- Four names across, colored by rarity. The picked one is outlined.
local function picker(ids: { string }, data: any, chosen: string, choose: (string) -> ())
	local lines = math.ceil(#ids / 4)
	local frame = row(lines * 38)
	for i, id in ids do
		local def = data[id]
		local color = UIKit.RARITY_COLORS[def.rarity] or COLORS.red
		local b = plainButton(def.name, color:Lerp(COLORS.bg, if data == HeroData and not owned(id) then 0.72 else 0.4))
		b.Name = "Pick"..id
		b.Position = UDim2.new(((i - 1) % 4) / 4, 2, 0, math.floor((i - 1) / 4) * 38 + 2)
		b.Size = UDim2.new(0.25, -5, 0, 33)
		if id == chosen then
			UIKit.trim(b, COLORS.active, 0).Thickness=2
			b.TextColor3 = COLORS.active
		end
		b.Parent = frame
		b.Activated:Connect(function()
			choose(id)
			draw()
		end)
	end
end

local heroIds: { string } = {}
for id in HeroData do
	table.insert(heroIds, id)
end
table.sort(heroIds, function(a, b)
	local rankA, rankB = Config.RarityRank[HeroData[a].rarity], Config.RarityRank[HeroData[b].rarity]
	if rankA ~= rankB then
		return rankA < rankB
	end
	return a < b
end)
local enemyIds: { string } = {}
for id in EnemyData do
	table.insert(enemyIds, id)
end
table.sort(enemyIds)

local function heroPicker()
	picker(heroIds, HeroData, selected, function(id)
		selected = id
	end)
end

-- Tabs ------------------------------------------------------------------------------

local pages: { [string]: () -> () } = {}

local setOpen: (boolean) -> ()

local function showSummons(res: any)
	if not res then
		return
	end
	setOpen(false)
	local ok, reason = pcall(function()
		(require(script.Parent:WaitForChild("SummonResults")) :: any).show(res.result, function()
			return { ok = false, message = "Summon again from the dev panel." }
		end)
	end)
	if not ok then
		warn("Couldn't show the summon", reason)
	end
end

local function realSummon(count: number)
	if ask("summonGems", count, "Summoning...") then
		setOpen(false)
		devControl:Invoke("summon", count)
		view = devControl:Invoke("refresh") or view
		draw()
	end
end

function pages.Summon()
	section("Free summon, real odds")
	buttons({
		{ "Summon 1", function() realSummon(1) end, COLORS.blue },
		{ "Summon 10", function() realSummon(10) end, COLORS.yellow },
	})
	section("Choose the rarity (x10)")
	local list = {}
	for _, entry in Config.RarityOdds do
		local rarity = entry.rarity
		table.insert(list, { rarity, function()
			showSummons(ask("summonRarity", { rarity = rarity, count = 10 }, "Summoned 10 " .. rarity))
		end, UIKit.RARITY_COLORS[rarity]:Lerp(COLORS.bg, 0.35) })
	end
	buttons(list)
	section("Choose the hero")
	heroPicker()
	local name = HeroData[selected].name
	buttons({
		{ name .. " x1", function() showSummons(ask("summonHero", { id = selected, count = 1 }, "Summoned " .. name)) end, COLORS.blue },
		{ name .. " x10", function() showSummons(ask("summonHero", { id = selected, count = 10 }, "Summoned 10 " .. name)) end, COLORS.yellow },
	})
	local pity = if view then view.pity else { Epic = 0, Legendary = 0, Mythic = 0 }
	section(string.format("Guarantees: Epic %d/%d, Legendary %d/%d, Mythic %d/%d", pity.Epic, Config.Pity.Epic, pity.Legendary, Config.Pity.Legendary, pity.Mythic, Config.Pity.Mythic))
	buttons({
		{ "Reset", function() ask("pity", nil, "Guarantees start over") end },
		{ "Next Epic", function() ask("pity", "Epic", "The next summon is an Epic or better") end },
		{ "Next Leg.", function() ask("pity", "Legendary", "The next summon is a Legendary or better") end },
		{ "Next Mythic", function() ask("pity", "Mythic", "The next summon is a Mythic") end },
	})
end

function pages.Heroes()
	buttons({
		{ "Give all heroes", function() ask("giveAll", nil, "You own every hero") end, COLORS.green },
		{ "Max all heroes", function()
			ask("setHero", { id = "all", level = Config.MaxLevel, stars = Config.MaxStars }, "Every hero you own is maxed")
		end, COLORS.yellow },
	})
	heroPicker()
	local hero = owned(selected)
	local name = HeroData[selected].name
	section(if hero then string.format("%s: level %d, %d stars, %d duplicates", name, hero.level, hero.stars, hero.dupes) else name .. ": not owned")
	if not hero then
		buttons({ { "Give " .. name, function() ask("giveHero", selected, "You got " .. name) end, COLORS.green } })
		return
	end
	local function set(key: string, label: string): (number?) -> ()
		return function(value)
			ask("setHero", { id = selected, [key] = value }, string.format("%s: %s changed", name, label))
		end
	end
	local function all(key: string, label: string): (number?) -> ()
		return function(value)
			ask("setHero", { id = "all", [key] = value }, "All heroes: " .. label .. " changed")
		end
	end
	field("Level (1-" .. Config.MaxLevel .. ")", hero.level, { { "Set", set("level", "level"), COLORS.blue }, { "All", all("level", "level") } })
	field("Stars (1-" .. Config.MaxStars .. ")", hero.stars, { { "Set", set("stars", "stars"), COLORS.blue }, { "All", all("stars", "stars") } })
	field("Duplicates", hero.dupes, { { "Set", set("dupes", "duplicates"), COLORS.blue }, { "All", all("dupes", "duplicates") } })
	risky("Remove " .. name, "Tap again to remove", function()
		ask("removeHero", selected, name .. " removed")
	end)
end

function pages.Money()
	for _, entry in { { "gold", Config.CurrencyNames.gold }, { "gems", Config.CurrencyNames.gems }, { "cores", Config.CurrencyNames.cores }, { "shards", "Timekeeper shards" } } do
		local key, name = entry[1], entry[2]
		field(name, if view then view[key] else 0, {
			{ "Set", function(value) ask("money", { key = key, amount = value }, name .. " set") end, COLORS.blue },
			{ "Add", function(value) ask("money", { key = key, amount = value, add = true }, name .. " added") end },
		})
	end
	buttons({
		{ "+10K gold", function() ask("money", { key = "gold", amount = 10000, add = true }, "+10,000 gold") end, COLORS.yellow },
		{ "+10K gems", function() ask("money", { key = "gems", amount = 10000, add = true }, "+10,000 gems") end, COLORS.purple },
		{ "+100 cores", function() ask("money", { key = "cores", amount = 100, add = true }, "+100 cores") end, COLORS.blue },
	})
	section("AFK rewards")
	field("Pretend I was away", 12, { { "Hours", function(value)
		ask("away", value, "Done. Collect it from Rewards")
	end, COLORS.blue } })
end

function pages.Progress()
	local current = if view then (if view.campaignDone then #Campaign + 1 else view.stage) else 1
	field("Player level", if view then view.level else 1, { { "Set", function(value)
		ask("playerLevel", value, "Player level set")
	end, COLORS.blue } })
	note("Team slots: 3 from the start, 4 at level " .. Config.SlotUnlocks[4] .. ", 5 at level " .. Config.SlotUnlocks[5] .. ".")
	field("Open stage (1-" .. #Campaign .. ")", math.min(current, #Campaign), { { "Set", function(value)
		ask("stage", if value then math.min(value, #Campaign) else nil, "Campaign stage set", "stage")
	end, COLORS.blue } })
	section("Open a chapter")
	local chapters = {}
	for chapter = 1, math.ceil(#Campaign / 10) do
		table.insert(chapters, { tostring(chapter), function()
			ask("stage", (chapter - 1) * 10 + 1, "Chapter " .. chapter .. " is open", "stage")
		end })
	end
	table.insert(chapters, { "All", function()
		ask("stage", #Campaign + 1, "The whole campaign is cleared", "stage")
	end, COLORS.green })
	buttons(chapters)
	field("Tower floor", if view then view.towerBest + 1 else 1, { { "Set", function(value)
		ask("towerFloor", value, "Tower floor set", "stage")
	end, COLORS.blue } })
	buttons({
		{ "Open the boss", function() ask("openBoss", nil, "The boss is open", "stage") end },
		{ "Skip tutorial", function()
			battleAction:FireServer("endBattle")
			say("Tutorial or fight ended")
		end },
	})
	section("Everything at once")
	buttons({ { "Max account", function()
		ask("maxAccount", nil, "Every hero, stage and team slot is yours", "stage")
	end, COLORS.green } })
	risky("Reset save (new player)", "Tap again to wipe this save", function()
		if ask("resetSave", nil, "You are a new player again", "stage") then
			battleAction:FireServer("choose", 0) -- lets a fight in progress end
			task.delay(2.5, function()
				battleAction:FireServer("ready") -- starts the tutorial
			end)
		end
	end)
	section("Right to erasure")
	note("Deletes another player's save, leaderboard scores, guild place and friend links for good. They must be offline. Owner only.")
	local armedId = if armed and string.sub(armed, 1, 6) == "erase:" then tonumber(string.sub(armed, 7)) else nil
	field("Erase user ID", armedId or "", { { if armedId then "Sure?" else "Erase", function(value)
		if not value then
			say("Type a user ID first", true)
		elseif armed ~= "erase:" .. value then
			armed = "erase:" .. value
			draw()
			say("Tap Sure? to delete everything for " .. value, true)
		else
			armed = nil
			local res = ask("eraseUser", value, "Erased " .. value)
			if res and res.result then
				say(res.result)
			end
		end
	end, COLORS.red } })
end

local function endFight(ending: string, done: string)
	if ask("endFight", ending, done) then
		battleAction:FireServer("choose", 0) -- if the fight is waiting for a tap, let it go on
	end
end

function pages.Battle()
	local function toggle(name: string, caption: string): Choice
		local on = (cheats :: any)[name]
		return { caption .. (if on then ": ON" else ": OFF"), function()
			if ask("cheat", { name = name, on = not on }, caption .. (if on then " is off" else " is on")) then
				(cheats :: any)[name] = not on
				draw()
			end
		end, if on then COLORS.green else COLORS.panelLight }
	end
	section("Cheats (stay on until you turn them off)")
	buttons({ toggle("god", "No damage to us"), toggle("oneHit", "One-hit enemies") })
	section("This fight")
	buttons({
		{ "Win", function() endFight("win", "The fight ends as a win") end, COLORS.green },
		{ "Lose", function() endFight("lose", "The fight ends as a loss") end, COLORS.red },
		{ "Skip to the end", function() endFight("finish", "Playing the rest at once, on auto") end, COLORS.blue },
	})
	note("Win pays the normal rewards. Skip to the end plays the rest by the real rules, so you see who would have won. These work at the end of the current turn, and not in the tutorial.")
	section("Echo Duels (live PvP, off for players)")
	buttons({
		{ "Open Echo Duels", function()
			local open = playerGui:FindFirstChild("OpenEchoDuels")
			if open and open:IsA("BindableEvent") then
				open:Fire()
			end
		end, COLORS.purple },
	})
	note("Two players in the same Studio test (Test > Clients and Servers) can queue and fight each other. It only opens while EchoDuels.STUDIO_ENABLED or ENABLED is on.")
end

local function tweakFields(group: string)
	for _, tweak in Tweaks.list do
		if tweak.group == group then
			local now = Tweaks.value(tweak)
			local changed = now ~= tweak.default
			field((if changed then "* " else "") .. tweak.name, now, {
				{ "Set", function(value)
					local res = ask("tweak", { id = tweak.id, value = value }, tweak.name .. " changed")
					if res then
						Tweaks.set(tweak.id, res.result)
						devControl:Invoke("refresh")
						draw()
					end
				end, COLORS.blue },
				{ tostring(tweak.default), function()
					if ask("tweak", { id = tweak.id, value = tweak.default }, tweak.name .. " is back to normal") then
						Tweaks.set(tweak.id, tweak.default)
						devControl:Invoke("refresh")
						draw()
					end
				end },
			})
		end
	end
end

function pages.Tweaks()
	if not first.result.studio then
		note("Game numbers can only be changed in Studio, because here they would change for everyone on the server.")
		return
	end
	note("Not saved: everything goes back to normal when you stop playing. Health, attack and speed count from the next fight. The right button puts the normal number back.")
	local groups = {}
	for _, name in { "Heroes", "Enemies", "Rules", "Economy", "Changes" } do
		table.insert(groups, { name, function()
			tweakGroup = name
			draw()
		end, if tweakGroup == name then COLORS.purple else COLORS.panelLight })
	end
	buttons(groups)
	if tweakGroup == "Heroes" then
		heroPicker()
		section(HeroData[selected].name)
		tweakFields(selected)
	elseif tweakGroup == "Enemies" then
		picker(enemyIds, EnemyData, tweakEnemy, function(id)
			tweakEnemy = id
		end)
		section(EnemyData[tweakEnemy].name .. " (before stage strength)")
		tweakFields(tweakEnemy)
	elseif tweakGroup == "Changes" then
		local lines = {}
		for _, tweak in Tweaks.list do
			local now = Tweaks.value(tweak)
			if now ~= tweak.default then
				table.insert(lines, string.format("%s %s: %s -> %s", tweak.group, tweak.name, tostring(tweak.default), tostring(now)))
			end
		end
		if #lines == 0 then
			note("Nothing is changed.")
			return
		end
		note("To keep these, copy the list and send it to Claude.")
		local frame = row(#lines * 18 + 12)
		make("TextBox", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = COLORS.inset,
			BorderSizePixel = 0,
			Font = Enum.Font.BuilderSansMedium,
			TextColor3 = COLORS.text,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextEditable = false,
			ClearTextOnFocus = false,
			MultiLine = true,
			Text = table.concat(lines, "\n"),
		}, { rounded(6), make("UIPadding", { PaddingLeft = UDim.new(0, 8) }) }).Parent = frame
		buttons({ { "Put everything back to normal", function()
			if ask("resetTweaks", nil, "All numbers are back to normal") then
				Tweaks.reset()
				devControl:Invoke("refresh")
				draw()
			end
		end, COLORS.red } })
	else
		tweakFields(tweakGroup)
	end
end

-- Drawing ---------------------------------------------------------------------------

local drawn = ""
function draw()
	if not window.Visible then
		return
	end
	local at = body.CanvasPosition
	if content then
		content:Destroy()
	end
	order = 0
	content = make("Frame", { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, {
		make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for name, b in tabButtons do
		UIKit.tab(b, name == tab)
	end
	pages[tab]()
	content.Parent = body
	-- Stay at the same place in the list after a change, but start at the top of another tab.
	local page = tab .. tweakGroup
	task.defer(function()
		body.CanvasPosition = if page == drawn then at else Vector2.zero
		drawn = page
	end)
end

function setOpen(open: boolean)
	gui.DisplayOrder = if open then 150 else 13
	window.Visible = open
	opener.Visible = not open
	armed = nil
	if open then
		fit()
		draw()
		task.spawn(function()
			view = devControl:Invoke("refresh") or view
			draw()
		end)
	end
end

for name, b in tabButtons do
	b.Activated:Connect(function()
		tab = name
		armed = nil
		draw()
	end)
end
opener.Activated:Connect(function()
	setOpen(true)
end)
close.Activated:Connect(function()
	setOpen(false)
end)

local context = make("InputContext", { Name = "DevInput" })
local toggleAction = make("InputAction", { Name = "ToggleDevPanel", Type = Enum.InputActionType.Bool })
make("InputBinding", { KeyCode = Enum.KeyCode.F2 }).Parent = toggleAction
toggleAction.Parent = context
toggleAction.Pressed:Connect(function()
	setOpen(not window.Visible)
end)
context.Parent = gui

-- The button stays away during the tutorial, where it could cover the hero bar. F2 still works.
task.spawn(function()
	local battleGui = playerGui:WaitForChild("RiftfallGui")
	local function update()
		local show = not window.Visible and battleGui:GetAttribute("Tutorial") ~= true
		if opener.Visible ~= show then
			opener.Visible = show
		end
	end
	battleGui:GetAttributeChangedSignal("Tutorial"):Connect(update)
	opener:GetPropertyChangedSignal("Visible"):Connect(update)
	update()
end)

fit()
gui.Parent = playerGui
