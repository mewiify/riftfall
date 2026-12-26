--!strict
-- The Rewards page (Earl's pick D1): daily tasks, the 28-day login calendar and offline rewards,
-- with one Claim All button. It opens over the hub. For the first claim of each day it pops up
-- by itself once the guided first battle is over.
--
-- Other scripts open it through the "OpenRewards" BindableFunction on RewardsGui, and can show a
-- red dot from RewardsGui's "HasClaim" attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Rules"))
local HeroData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("HeroData"))
local EnemyData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("EnemyData"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local HubPopups = require(script.Parent:WaitForChild("HubPopups"))
local COLORS = UIKit.COLORS
local make = UIKit.make

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local dailyRequest = remotes:WaitForChild("DailyRequest") :: RemoteFunction
local dailyUpdate = remotes:WaitForChild("DailyUpdate") :: RemoteEvent
local hubRequest = remotes:WaitForChild("HubRequest") :: RemoteFunction
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent -- the Daily Challenge's Fight button

local state: any = nil -- the server's Dailies.view
local offline: any = nil -- the hub view's offline rewards
local tab = "daily"
local busy = false
local poppedToday = false
local fighting = false -- a battle of any mode is running; the calendar never pops up over one
local fightToken = 0

local gui = make("ScreenGui", {
	Name = "RewardsGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 14, -- above the hub (2, 12) and notices (13), under summon results and dev tools
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
UIKit.dim(gui, COLORS.bg, 0.35)
local stage = UIKit.stage(gui)

local page = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UIKit.WINDOW_BIG,
	BackgroundColor3 = COLORS.panel,
	ZIndex = 2,
}, { UIKit.corner(0.04) :: Instance, UIKit.outline(4), UIKit.shade(0.72) })
page.Parent = stage

local function label(props: { [string]: any }): TextLabel
	props.ZIndex = props.ZIndex or 3
	return UIKit.label(props)
end
local function button(props: { [string]: any }): TextButton
	props.ZIndex = props.ZIndex or 3
	return UIKit.button(props)
end

UIKit.panel(page)
UIKit.heading(page,"Rewards","Rewards",0.111)
local resetLabel = label({ Position = UDim2.fromScale(0.47, 0.035), Size = UDim2.fromScale(0.3, 0.06), Text = "", TextColor3 = COLORS.muted, MaxText = 18, Outline = false })
resetLabel.Parent = page

local dailyTab = button({ Position = UDim2.fromScale(0.03, 0.13), Size = UDim2.fromScale(0.16, 0.09), Text = "Daily", MaxText = 22 })
dailyTab.Parent = page
local calendarTab = button({ Position = UDim2.fromScale(0.38, 0.13), Size = UDim2.fromScale(0.16, 0.09), Text = "Calendar", MaxText = 22 })
calendarTab.Parent = page
local weeklyTab = button({ Position = UDim2.fromScale(0.205, 0.13), Size = UDim2.fromScale(0.16, 0.09), Text = "Weekly", MaxText = 22 })
weeklyTab.Parent = page
local claimAll = button({ Position = UDim2.fromScale(0.72, 0.13), Size = UDim2.fromScale(0.25, 0.09), Text = "Claim All", BackgroundColor3 = COLORS.green, MaxText = 22 })
claimAll.Parent = page

local body = make("Frame", { Position = UDim2.fromScale(0.03, 0.25), Size = UDim2.fromScale(0.94, 0.72), BackgroundTransparency = 1, ZIndex = 2 })
body.Parent = page
local toast = label({ Position = UDim2.fromScale(0.1, 0.92), Size = UDim2.fromScale(0.8, 0.06), Text = "", TextColor3 = COLORS.active, MaxText = 20, ZIndex = 6 })
toast.Parent = page

local function say(text: string)
	toast.Text = text
	local shown = text
	task.delay(3, function()
		if toast.Text == shown then
			toast.Text = ""
		end
	end)
end

local function plural(n: number, word: string): string
	return string.format("%d %s%s", n, word, if n == 1 then "" else "s")
end

local function rewardText(reward: any): string
	local parts = {}
	if reward.gems and reward.gems > 0 then
		table.insert(parts, plural(reward.gems, "gem"))
	end
	if reward.cores and reward.cores > 0 then
		table.insert(parts, plural(reward.cores, "Rift Core"))
	end
	if reward.gold and reward.gold > 0 then
		table.insert(parts, string.format("%d gold", reward.gold))
	end
	return table.concat(parts, " and ")
end

local function setState(newState: any)
	if newState then
		state = newState
		gui:SetAttribute("HasClaim", state.hasClaim or (offline ~= nil and offline.minutes >= 1))
	end
end

-- Asks the hub to fetch fresh data so the gem counter at the top updates.
local function refreshHub()
	local hub = playerGui:FindFirstChild("RiftfallHub")
	local control = hub and hub:FindFirstChild("DevControl")
	if control and control:IsA("BindableFunction") then
		local ok, view = pcall(function()
			return control:Invoke("refresh")
		end)
		if ok and view then
			offline = view.offline
		end
	end
end

local function ask(action: string, arg: any?): any
	if busy then
		return nil
	end
	busy = true
	local ok, res = pcall(function()
		return dailyRequest:InvokeServer(action, arg)
	end)
	busy = false
	if not ok or typeof(res) ~= "table" then
		say("Couldn't reach the server")
		return nil
	end
	setState(res.daily)
	if not res.ok and res.message then
		say(res.message)
	end
	return res
end

local redraw: () -> ()

local function clearBody()
	for _, child in body:GetChildren() do
		child:Destroy()
	end
end

local function drawDaily()
	-- Offline rewards stay one tap away here, since the Rewards button opens this page.
	-- Rows: offline rewards, up to 5 tasks, then the all-done bonus, all in the body's height.
	local ROW, STEP, TOP = 0.118, 0.13, 0.13
	-- Phones: the buttons fill their row, and the progress bar is tall enough to read the count in it.
	local phone = UIKit.isPhone()
	local buttonY, buttonH = if phone then 0.02 else 0.15, if phone then 0.96 else 0.7
	local row = make("Frame", { Size = UDim2.fromScale(1, ROW), BackgroundColor3 = COLORS.inset, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5) })
	row.Parent = body
	local minutes = if offline then offline.minutes else 0
	label({ Position = UDim2.fromScale(0.03, 0.1), Size = UDim2.fromScale(0.6, 0.8), ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 22,
		Text = if minutes >= 1 then string.format("Offline rewards: %d gold (%d min)", offline.gold, minutes) else "Offline rewards: building up" }).Parent = row
	local collect = button({ Position = UDim2.fromScale(0.74, if phone then 0.02 else 0.12), Size = UDim2.fromScale(0.24, if phone then 0.96 else 0.76), ZIndex = 4, Text = "Collect", BackgroundColor3 = if minutes >= 1 then COLORS.yellow else COLORS.cooling, MaxText = 20 })
	collect.Parent = row
	collect.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		local ok, res = pcall(function()
			return hubRequest:InvokeServer("claimOffline")
		end)
		busy = false
		if ok and typeof(res) == "table" then
			if res.view then
				offline = res.view.offline
			end
			if res.ok and res.result then
				say(string.format("Collected %d gold and %d XP", res.result.gold, res.result.xp) .. (if res.result.joined then "  " .. Rules.joinedText(res.result.joined) else ""))
				-- The daily task for collecting is counted on the server; fetch it.
				ask("get")
				refreshHub()
			elseif res.message then
				say(res.message)
			end
		end
		redraw()
	end)

	for i, item in state.tasks do
		local y = TOP + (i - 1) * STEP
		local card = make("Frame", { Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, ROW), BackgroundColor3 = COLORS.panelLight, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5), UIKit.shade(0.85) })
		card.Parent = body
		label({ Position = UDim2.fromScale(0.03, 0.06), Size = UDim2.fromScale(0.5, if phone then 0.46 else 0.5), ZIndex = 4, Text = item.text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24 }).Parent = card
		local barBack = make("Frame", { Position = UDim2.fromScale(0.03, if phone then 0.53 else 0.62), Size = UDim2.fromScale(0.5, if phone then 0.42 else 0.26), BackgroundColor3 = COLORS.inset, ZIndex = 4 }, { UIKit.corner(0.4) :: Instance, UIKit.outline(2) })
		barBack.Parent = card
		make("Frame", { Size = UDim2.fromScale(math.clamp(item.progress / item.goal, 0, 1), 1), BackgroundColor3 = if item.done then COLORS.green else COLORS.blue, ZIndex = 5 }, { UIKit.corner(0.4) :: Instance }).Parent = barBack
		label({ Size = UDim2.fromScale(1, 1), ZIndex = 6, Text = string.format("%d/%d", item.progress, item.goal), MaxText = 16 }).Parent = barBack
		UIKit.icon("Gems", { Position = UDim2.fromScale(0.56, 0.2), Size = UDim2.fromScale(0.06, 0.6), ZIndex = 4 }).Parent = card
		label({ Position = UDim2.fromScale(0.62, 0.2), Size = UDim2.fromScale(0.08, 0.6), ZIndex = 4, Text = tostring(item.gems), MaxText = 22 }).Parent = card

		local action = button({ Position = UDim2.fromScale(0.74, buttonY), Size = UDim2.fromScale(0.24, buttonH), ZIndex = 4, MaxText = 20, Text = "" })
		action.Parent = card
		if item.claimed then
			action.Text = "Done"
			action.BackgroundColor3 = COLORS.cooling
			action.AutoButtonColor = false
		elseif item.done then
			action.Text = "Claim"
			action.BackgroundColor3 = COLORS.green
			action.Activated:Connect(function()
				local res = ask("claimTask", i)
				if res and res.ok then
					say("+" .. rewardText(res.result))
					refreshHub()
				end
				redraw()
			end)
		elseif state.swapsLeft > 0 then
			action.Text = "Swap"
			action.BackgroundColor3 = COLORS.purple
			action.Activated:Connect(function()
				local res = ask("swap", i)
				if res and res.ok then
					say("Task swapped. No more swaps today.")
				end
				redraw()
			end)
		else
			action.Text = "In progress"
			action.BackgroundColor3 = COLORS.cooling
			action.AutoButtonColor = false
		end
	end
	if #state.tasks == 0 then
		label({ Position = UDim2.fromScale(0, 0.4), Size = UDim2.fromScale(1, 0.15), Text = "No tasks today.", MaxText = 24 }).Parent = body
		return
	end

	-- The all-done bonus: paid once a day when every task above is finished.
	local bonus = state.bonus
	if bonus then
		local y = TOP + #state.tasks * STEP
		local card = make("Frame", { Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, ROW), BackgroundColor3 = COLORS.inset, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5) })
		card.Parent = body
		local finished = 0
		for _, item in state.tasks do
			finished += if item.done then 1 else 0
		end
		label({ Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.68, 0.84), ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 22,
			Text = string.format("All tasks done (%d/%d): %s", finished, #state.tasks, rewardText(bonus.reward)) }).Parent = card
		local action = button({ Position = UDim2.fromScale(0.74, if phone then 0.02 else 0.12), Size = UDim2.fromScale(0.24, if phone then 0.96 else 0.76), ZIndex = 4, MaxText = 20, Text = "" })
		action.Parent = card
		if bonus.claimed then
			action.Text = "Done"
			action.BackgroundColor3 = COLORS.cooling
			action.AutoButtonColor = false
		elseif bonus.ready then
			action.Text = "Claim"
			action.BackgroundColor3 = COLORS.green
			action.Activated:Connect(function()
				local res = ask("claimBonus")
				if res and res.ok then
					say("+" .. rewardText(res.result))
					refreshHub()
				end
				redraw()
			end)
		else
			action.Text = "Locked"
			action.BackgroundColor3 = COLORS.cooling
			action.AutoButtonColor = false
		end
	end
end

local function drawCalendar()
	local slot, ready = state.calSlot, state.calReady
	-- Days before the next slot are claimed. Right after day 28 is claimed, the whole month is.
	local claimedThrough = slot - 1
	if slot == 1 and not ready and state.calCount > 0 then
		claimedThrough = #state.calendar
	end
	label({ Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.09), ZIndex = 3, MaxText = 20, TextColor3 = COLORS.muted, Outline = false,
		Text = "One reward for every day you log in. Missed days are never lost." }).Parent = body
	local columns, rows = 7, 4
	local phone = UIKit.isPhone() -- the picture goes beside the amount there, so both lines of text can be larger
	for day = 1, #state.calendar do
		local reward = state.calendar[day]
		local col, rowIndex = (day - 1) % columns, (day - 1) // columns
		local big = day % 7 == 0
		local isToday = ready and day == slot
		local claimed = day <= claimedThrough
		local tile = make("Frame", {
			Position = UDim2.fromScale(col / columns + 0.004, 0.11 + rowIndex * (0.7 / rows)),
			Size = UDim2.fromScale(1 / columns - 0.008, 0.7 / rows - 0.015),
			BackgroundColor3 = if isToday then COLORS.yellow elseif big then COLORS.pink else COLORS.panelLight,
			BackgroundTransparency = if claimed then 0.55 else 0,
			ZIndex = 3,
		}, { UIKit.corner(0.15) :: Instance, UIKit.outline(if isToday then 4 else 2.5, if isToday then COLORS.active else nil), UIKit.shade(0.85) })
		tile.Parent = body
		label({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, if phone then 0.44 else 0.28), ZIndex = 4, Text = "Day " .. day, MaxText = 16 }).Parent = tile
		UIKit.icon(if reward.cores > 0 then "Cores" else "Gems", { AnchorPoint = Vector2.new(0.5, 0.5), Position = if phone then UDim2.fromScale(0.18, 0.72) else UDim2.fromScale(0.5, 0.52), Size = if phone then UDim2.fromScale(0.3, 0.42) else UDim2.fromScale(0.42, 0.36), ZIndex = 4 }).Parent = tile
		label({ Position = if phone then UDim2.fromScale(0.34, 0.49) else UDim2.fromScale(0.05, 0.7), Size = if phone then UDim2.fromScale(0.62, 0.46) else UDim2.fromScale(0.9, 0.26), ZIndex = 4, MaxText = 16,
			Text = if reward.cores > 0 then string.format("%d + %d", reward.gems, reward.cores) else tostring(reward.gems) }).Parent = tile
		if claimed then
			label({ Size = UDim2.fromScale(1, 1), ZIndex = 5, Text = "✓", TextColor3 = COLORS.hp, MaxText = 40 }).Parent = tile
		elseif isToday then
			local claim = button({ Size = UDim2.fromScale(1, 1), ZIndex = 6, Text = "", BackgroundTransparency = 1 })
			claim.Parent = tile
			claim.Activated:Connect(function()
				local res = ask("claimCalendar")
				if res and res.ok then
					say(string.format("Day %d: +%s", day, rewardText(res.result)))
					refreshHub()
				end
				redraw()
			end)
		end
	end
	if not ready then
		label({ Position = UDim2.fromScale(0, 0.82), Size = UDim2.fromScale(1, 0.08), ZIndex = 3, MaxText = 18, TextColor3 = COLORS.muted, Outline = false,
			Text = "Collected for today. Come back tomorrow!" }).Parent = body
	end
end

local function drawWeekly()
	-- Phones: the same larger bars and buttons as the daily page.
	local phone = UIKit.isPhone()
	local buttonY, buttonH = if phone then 0.02 else 0.15, if phone then 0.96 else 0.7
	local left = state.weekResetIn or 0
	label({ Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.06), ZIndex = 3, MaxText = 18, TextColor3 = COLORS.muted, Outline = false,
		Text = string.format("The same goals every week. New week in %dd %dh.", left // 86400, (left % 86400) // 3600) }).Parent = body
	for i, item in state.weekly or {} do
		local y = 0.07 + (i - 1) * 0.185
		local card = make("Frame", { Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.165), BackgroundColor3 = COLORS.panelLight, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5), UIKit.shade(0.85) })
		card.Parent = body
		label({ Position = UDim2.fromScale(0.03, 0.06), Size = UDim2.fromScale(0.5, if phone then 0.46 else 0.5), ZIndex = 4, Text = item.text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24 }).Parent = card
		local barBack = make("Frame", { Position = UDim2.fromScale(0.03, if phone then 0.53 else 0.62), Size = UDim2.fromScale(0.5, if phone then 0.42 else 0.26), BackgroundColor3 = COLORS.inset, ZIndex = 4 }, { UIKit.corner(0.4) :: Instance, UIKit.outline(2) })
		barBack.Parent = card
		make("Frame", { Size = UDim2.fromScale(math.clamp(item.progress / item.goal, 0, 1), 1), BackgroundColor3 = if item.done then COLORS.green else COLORS.blue, ZIndex = 5 }, { UIKit.corner(0.4) :: Instance }).Parent = barBack
		label({ Size = UDim2.fromScale(1, 1), ZIndex = 6, Text = string.format("%d/%d", item.progress, item.goal), MaxText = 16 }).Parent = barBack
		UIKit.icon("Gems", { Position = UDim2.fromScale(0.56, 0.2), Size = UDim2.fromScale(0.06, 0.6), ZIndex = 4 }).Parent = card
		label({ Position = UDim2.fromScale(0.62, 0.2), Size = UDim2.fromScale(0.08, 0.6), ZIndex = 4, Text = tostring(item.gems), MaxText = 22 }).Parent = card
		local action = button({ Position = UDim2.fromScale(0.74, buttonY), Size = UDim2.fromScale(0.24, buttonH), ZIndex = 4, MaxText = 20, Text = "" })
		action.Parent = card
		if item.claimed then
			action.Text = "Done"
			action.BackgroundColor3 = COLORS.cooling
			action.AutoButtonColor = false
		elseif item.done then
			action.Text = "Claim"
			action.BackgroundColor3 = COLORS.green
			action.Activated:Connect(function()
				local res = ask("claimWeekly", i)
				if res and res.ok then
					say("+" .. rewardText(res.result))
					refreshHub()
				end
				redraw()
			end)
		else
			action.Text = "In progress"
			action.BackgroundColor3 = COLORS.cooling
			action.AutoButtonColor = false
		end
	end
end

local function formatReset(seconds: number): string
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	return string.format("New day in %dh %02dm", h, m)
end

-- The Daily Challenge: today's enemies (often with one trait they all share), a pool of 10
-- heroes, and a team of 5 the player picks and arranges. The fight plays itself (Smart Auto).
-- Only the challenge's name and trait come from the server: the name is the hint.
local close: () -> ()
local function names(row: { string }, data: any): string
	local out = {}
	for _, id in row do
		table.insert(out, if data[id] then data[id].name else id)
	end
	return table.concat(out, ", ")
end

local TEAM_SIZE = Rules.MAX_FRONT + Rules.MAX_BACK -- 2 front + 3 back = 5
local chosen: { string } = {} -- picked pool heroes, in tap order
local layout: any = { Front = {}, Back = {} } -- where the picked heroes stand
local selected: string? = nil -- a placed hero tapped to swap rows
local chosenDay: number? = nil -- picks are kept between redraws, and cleared on a new day

local function indexOf(list: { string }, id: string): number?
	for i, v in list do
		if v == id then
			return i
		end
	end
	return nil
end

-- Lays the picks out again with Rules.arrange, which puts tanks in front, then makes sure
-- neither row is over its limit.
local function relayout()
	selected = nil
	if #chosen == 0 then
		layout = { Front = {}, Back = {} }
		return
	end
	local arranged = Rules.arrange(table.clone(chosen))
	local front, back = table.clone(arranged.Front), table.clone(arranged.Back)
	while #front > Rules.MAX_FRONT and #back < Rules.MAX_BACK do
		table.insert(back, table.remove(front) :: string)
	end
	while #back > Rules.MAX_BACK and #front < Rules.MAX_FRONT do
		table.insert(front, table.remove(back) :: string)
	end
	layout = { Front = front, Back = back }
end

-- Keeps the picks only while they belong to today's pool.
local function syncPicks(c: any)
	if chosenDay ~= c.day then
		chosenDay = c.day
		chosen = {}
		relayout()
		return
	end
	local kept = {}
	for _, id in chosen do
		if indexOf(c.pool, id) and #kept < TEAM_SIZE then
			table.insert(kept, id)
		end
	end
	if #kept ~= #chosen then
		chosen = kept
		relayout()
	end
end

local function rowOf(id: string): string?
	if indexOf(layout.Front, id) then
		return "Front"
	elseif indexOf(layout.Back, id) then
		return "Back"
	end
	return nil
end

local function heroCard(parent: Instance, id: string, props: { [string]: any }): TextButton
	local def = HeroData[id]
	local rarity = def and def.rarity or "Common"
	local color = UIKit.RARITY_COLORS[rarity] or COLORS.panelLight
	props.Text = ""
	props.MaxText = 16
	props.ZIndex = props.ZIndex or 4
	local card = button(props)
	card.Parent = parent
	make("Frame", { Name = "Rarity", Position = UDim2.fromScale(0.025, 0.14), Size = UDim2.fromScale(0.04, 0.66), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = card.ZIndex + 1 }, { UIKit.corner(0.4) :: Instance }).Parent = card
	label({ Position = UDim2.fromScale(0.1, 0.06), Size = UDim2.fromScale(0.86, 0.5), ZIndex = card.ZIndex + 2, MaxText = 18,
		Text = if def then def.name else id }).Parent = card
	label({ Position = UDim2.fromScale(0.1, 0.56), Size = UDim2.fromScale(0.86, 0.36), ZIndex = card.ZIndex + 2, MaxText = if UIKit.isPhone() then 16 else 13, Outline = false,
		TextColor3 = color, Text = rarity .. (if def and def.class then "  " .. def.class else "") }).Parent = card
	return card
end

local function drawChallenge()
	local c = state.challenge
	if not c then
		label({ Position = UDim2.fromScale(0, 0.4), Size = UDim2.fromScale(1, 0.1), ZIndex = 3, MaxText = 22, TextColor3 = COLORS.muted, Outline = false,
			Text = "No Daily Challenge right now." }).Parent = body
		return
	end
	syncPicks(c)
	-- Phones: this window has no tabs, so the page starts higher (see redraw) and the heroes get taller cards.
	local phone = UIKit.isPhone()

	-- Header: the name is the only hint, so it is big.
	label({ Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, if phone then 0.08 else 0.09), ZIndex = 3, MaxText = 34, TextColor3 = COLORS.active,
		Text = c.name }).Parent = body
	local y = if phone then 0.08 else 0.09
	if c.trait then
		label({ Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.055), ZIndex = 3, MaxText = 18, TextColor3 = COLORS.muted, Outline = false, TextWrapped = true,
			Text = string.format("%s: %s", c.trait.name, c.trait.text) }).Parent = body
		y += 0.055
	end
	local enemies = c.enemies or { Front = {}, Back = {} }
	label({ Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.055), ZIndex = 3, MaxText = 18, TextWrapped = true,
		Text = "Enemies  Front: " .. (if #enemies.Front > 0 then names(enemies.Front, EnemyData) else "none")
			.. "   Back: " .. (if #enemies.Back > 0 then names(enemies.Back, EnemyData) else "none") }).Parent = body
	y += 0.055

	if c.solved then
		label({ Position = UDim2.fromScale(0, 0.32), Size = UDim2.fromScale(1, 0.08), ZIndex = 3, MaxText = 22, TextColor3 = COLORS.hp,
			Text = "Done for today. A new Daily Challenge comes tomorrow." }).Parent = body
		label({ Position = UDim2.fromScale(0, 0.42), Size = UDim2.fromScale(1, 0.06), ZIndex = 3, MaxText = 18, TextColor3 = COLORS.muted, Outline = false,
			Text = formatReset(c.resetIn or state.resetIn or 0) }).Parent = body
		return -- locked until the next day once the reward is claimed
	end

	label({ Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.05), ZIndex = 3, MaxText = 17, TextColor3 = COLORS.muted, Outline = false,
		Text = string.format("First win today: %s.  Pick 5 of these 10 heroes.", rewardText(c.reward or {})) }).Parent = body

	-- The pool: two rows of five. Tap to add to the team or take out.
	local poolTop = if phone then 0.25 else 0.27
	local poolStep, poolHeight = if phone then 0.138 else 0.105, if phone then 0.13 else 0.095
	for i, id in c.pool do
		local col, rowIndex = (i - 1) % 5, (i - 1) // 5
		local picked = indexOf(chosen, id) ~= nil
		local card = heroCard(body, id, {
			Position = UDim2.fromScale(col * 0.2 + 0.004, poolTop + rowIndex * poolStep),
			Size = UDim2.fromScale(0.192, poolHeight),
			BackgroundColor3 = if picked then COLORS.green else COLORS.panelLight,
		})
		if picked then
			label({ AnchorPoint = Vector2.new(1, 0), Position = if phone then UDim2.fromScale(1.01, -0.1) else UDim2.fromScale(0.98, 0.02), Size = UDim2.fromScale(if phone then 0.12 else 0.2, 0.45), ZIndex = card.ZIndex + 3, MaxText = 18,
				Text = "✓", TextColor3 = COLORS.hp }).Parent = card
		end
		card.Activated:Connect(function()
			local at = indexOf(chosen, id)
			if at then
				table.remove(chosen, at)
			elseif #chosen >= TEAM_SIZE then
				say("Your team is full. Tap a picked hero to take them out.")
				return
			else
				table.insert(chosen, id)
			end
			relayout()
			redraw()
		end)
	end

	-- The team: Front (2 slots) and Back (3 slots).
	local teamTop = if phone then 0.53 else 0.5
	local full = #chosen == TEAM_SIZE
	local rows = {
		{ key = "Front", slots = Rules.MAX_FRONT, x = 0, width = 0.39 },
		{ key = "Back", slots = Rules.MAX_BACK, x = 0.41, width = 0.59 },
	}
	for _, row in rows do
		label({ Position = UDim2.fromScale(row.x, teamTop), Size = UDim2.fromScale(row.width, 0.05), ZIndex = 3, MaxText = 17,
			Text = string.format("%s row (%d/%d)", row.key, #layout[row.key], row.slots) }).Parent = body
		local slotWidth = row.width / row.slots
		for s = 1, row.slots do
			local id = layout[row.key][s]
			local props = {
				Position = UDim2.fromScale(row.x + (s - 1) * slotWidth + 0.004, teamTop + 0.055),
				Size = UDim2.fromScale(slotWidth - 0.008, if phone then 0.13 else 0.1),
			}
			local slot: TextButton
			if id then
				props.BackgroundColor3 = if selected == id then COLORS.orange else COLORS.blue
				slot = heroCard(body, id, props)
				local stroke = slot:FindFirstChild("Outline")
				if selected == id and stroke and stroke:IsA("UIStroke") then
					stroke.Color = COLORS.active -- the hero waiting to swap rows
					stroke.Thickness = UIKit.px(3)
				end
			else
				props.Text = "Empty"
				props.MaxText = 16
				props.ZIndex = 4
				props.BackgroundColor3 = COLORS.inset
				props.TextColor3 = COLORS.muted
				slot = button(props)
				slot.Parent = body
			end
			-- Swapping rows: tap a placed hero, then a slot in the other row.
			slot.Activated:Connect(function()
				if not full then
					if id then
						say("Pick 5 heroes first, then tap one to swap rows.")
					end
					return
				end
				local from = if selected then rowOf(selected) else nil
				if selected and from and from ~= row.key and id then
					local a = indexOf(layout[from], selected) :: number
					local b = indexOf(layout[row.key], id) :: number
					layout[from][a], layout[row.key][b] = id, selected
					selected = nil
					toast.Text = "" -- done, so the "Now tap" hint goes away at once
				elseif id and selected ~= id then
					selected = id
					say("Now tap a hero in the other row to swap them.")
				else
					selected = nil
					toast.Text = ""
				end
				redraw()
			end)
		end
	end
	label({ Position = UDim2.fromScale(0, teamTop + (if phone then 0.19 else 0.165)), Size = UDim2.fromScale(1, if phone then 0.05 else 0.045), ZIndex = 3, MaxText = 15, TextColor3 = COLORS.muted, Outline = false,
		Text = if full then "To swap rows, tap a hero in the team, then a hero in the other row."
			else string.format("%d/%d picked. Tap a picked hero in the pool to take them out.", #chosen, TEAM_SIZE) }).Parent = body

	-- Fight: only with exactly 2 in front and 3 in back.
	local buttonY, buttonH = if phone then 0.785 else 0.74, if phone then 0.13 else 0.12
	local ready = full and #layout.Front == Rules.MAX_FRONT and #layout.Back == Rules.MAX_BACK
	label({ Position = UDim2.fromScale(0, buttonY + 0.01), Size = UDim2.fromScale(0.36, 0.1), ZIndex = 3, MaxText = 17, TextColor3 = COLORS.muted, Outline = false, TextWrapped = true,
		Text = "The fight plays itself with Smart Auto. Your choice is the team." }).Parent = body
	-- The same Auto-fill as every other mode (Earl, 2026-12-23): the strongest team in general, not this puzzle's
	-- answer. Every challenge is built to beat that team (tests/challenge.luau), so it is only a starting point.
	local fill = button({ Name = "ChallengeFill", Position = UDim2.fromScale(0.38, buttonY), Size = UDim2.fromScale(0.22, buttonH), ZIndex = 3, MaxText = 24,
		Text = "Auto-fill", BackgroundColor3 = COLORS.blue })
	fill.Parent = body
	fill.Activated:Connect(function()
		local owned = {} -- pool heroes all fight at the same power, whatever the player owns
		for _, id in c.pool do
			owned[id] = Rules.newHero()
		end
		local team = Rules.autoFill(owned, TEAM_SIZE)
		chosen = table.clone(team.Front)
		table.move(team.Back, 1, #team.Back, #chosen + 1, chosen)
		relayout()
		layout = team -- its own rows, not the ones relayout guesses
		redraw()
	end)
	local fight = button({ Name = "ChallengeFight", Position = UDim2.fromScale(0.62, buttonY), Size = UDim2.fromScale(0.38, buttonH), ZIndex = 3, MaxText = 24,
		Text = "Fight (auto)", BackgroundColor3 = if ready then COLORS.green else COLORS.cooling, AutoButtonColor = ready })
	fight.Parent = body
	fight.Activated:Connect(function()
		if not ready then
			say(string.format("Pick %d heroes: 2 in front, 3 in back.", TEAM_SIZE))
			return
		end
		if fighting then
			say("Finish your current fight first (Auto retry and Auto next keep it going).")
			return
		end
		battleAction:FireServer("startChallenge", { Front = table.clone(layout.Front), Back = table.clone(layout.Back) })
		close()
	end)
end

function redraw()
	if not gui.Enabled or not state then
		return
	end
	clearBody()
	UIKit.tab(dailyTab, tab == "daily")
	UIKit.tab(calendarTab, tab == "calendar")
	UIKit.tab(weeklyTab, tab == "weekly")
	-- The Daily Challenge opens from Modes as a window of its own: no Rewards tabs there.
	local alone = tab == "challenge"
	for _, o in { dailyTab, calendarTab, weeklyTab, claimAll, resetLabel } :: { GuiObject } do
		o.Visible = not alone
	end
	local bodyTop = if alone and UIKit.isPhone() then 0.135 else 0.25
	body.Position, body.Size = UDim2.fromScale(0.03, bodyTop), UDim2.fromScale(0.94, 0.97 - bodyTop)
	local title = page:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.Text = if alone then "Daily Challenge" else "Rewards"
	end
	local anyWeekly = false
	for _, g in state.weekly or {} do
		anyWeekly = anyWeekly or (g.done and not g.claimed)
	end
	weeklyTab.Text = if anyWeekly then "Weekly !" else "Weekly"
	calendarTab.Text = if state.calReady then "Calendar !" else "Calendar"
	local anyTask = false
	for _, t in state.tasks do
		anyTask = anyTask or (t.done and not t.claimed)
	end
	dailyTab.Text = if anyTask then "Daily !" else "Daily"
	claimAll.BackgroundColor3 = if state.hasClaim then COLORS.green else COLORS.cooling
	resetLabel.Text = formatReset(state.resetIn)
	if tab == "daily" then
		drawDaily()
	elseif tab == "weekly" then
		drawWeekly()
	elseif tab == "challenge" then
		drawChallenge()
	else
		drawCalendar()
	end
end

local function open(which: string?)
	if which == "daily" or which == "calendar" or which == "weekly" or which == "challenge" then
		tab = which :: string
	elseif tab == "challenge" then
		tab = "daily" -- the Rewards button never lands on the challenge, which belongs to Modes
	end
	gui:SetAttribute("Challenge", tab == "challenge") -- the hub lights Modes, not Rewards, for this window
	gui.Enabled = true
	if not state then
		ask("get")
	end
	task.spawn(function()
		refreshHub()
		redraw()
	end)
	redraw()
end

function close() -- declared above, for the Daily Challenge's Fight button
	gui.Enabled = false
end

UIKit.closeButton(page, close) -- the dark background no longer closes the window
dailyTab.Activated:Connect(function()
	tab = "daily"
	redraw()
end)
calendarTab.Activated:Connect(function()
	tab = "calendar"
	redraw()
end)
weeklyTab.Activated:Connect(function()
	tab = "weekly"
	redraw()
end)
claimAll.Activated:Connect(function()
	-- Offline rewards first: collecting them can finish the "Collect offline rewards" task.
	local parts, joined = {}, ""
	if offline and offline.minutes >= 1 and not busy then
		busy = true
		local ok, res = pcall(function()
			return hubRequest:InvokeServer("claimOffline")
		end)
		busy = false
		if ok and typeof(res) == "table" then
			if res.view then
				offline = res.view.offline
			end
			if res.ok and res.result then
				table.insert(parts, rewardText({ gold = res.result.gold }))
				joined = Rules.joinedText(res.result.joined)
			end
		end
	end
	local res = ask("claimAll")
	if res and res.ok then
		table.insert(parts, rewardText(res.result))
	end
	if #parts > 0 then
		say("Collected " .. table.concat(parts, " and ") .. (if joined ~= "" then "  " .. joined else ""))
		refreshHub()
	end
	redraw()
end)

dailyUpdate.OnClientEvent:Connect(function(newState: any)
	setState(newState)
	redraw()
end)

local control = Instance.new("BindableFunction")
control.Name = "OpenRewards"
control.OnInvoke = function(which: string?)
	open(which)
	return true
end
control.Parent = gui
gui.Parent = playerGui

-- Keeps the red dot fresh, and opens the calendar once a day, only when no battle of any mode is
-- running and never during the guided first battle.
local battleGui = playerGui:WaitForChild("RiftfallGui")
local waitingForTurn = false
local maybePopUp: () -> ()
function maybePopUp()
	if not state then
		return
	end
	if not state.calReady then
		poppedToday = false -- claimed: the next new day may pop up again
	elseif state.tutorialDone and not fighting and battleGui:GetAttribute("Tutorial") ~= true and not poppedToday then
		-- Only on the hub's home page with nothing else open, and one pop-up per return (HubPopups).
		if not HubPopups.takeHome() then
			if not waitingForTurn then
				waitingForTurn = true
				task.spawn(function()
					while not HubPopups.homeFree() do
						task.wait(0.5)
					end
					waitingForTurn = false
					maybePopUp()
				end)
			end
			return
		end
		poppedToday = true
		open("calendar")
	end
end
local function check()
	while busy do
		task.wait()
	end
	local res = ask("get")
	if res and state then
		maybePopUp()
		redraw()
	end
end
battleEvent.OnClientEvent:Connect(function(message: any)
	if typeof(message) ~= "table" then
		return
	end
	if message.type == "start" then
		fightToken += 1
		fighting = true
	elseif message.type == "end" then
		fightToken += 1
		if message.replay then
			-- Auto retry or Auto next starts the next fight in a moment: still busy. If it doesn't start, let go.
			local token = fightToken
			task.delay(6, function()
				if fightToken == token then
					fighting = false
				end
			end)
		else
			fighting = false
		end
		task.delay(3, check) -- after the result has shown
	end
end)
battleGui:GetAttributeChangedSignal("Tutorial"):Connect(function()
	if battleGui:GetAttribute("Tutorial") ~= true then
		check() -- right after the guided first battle, not up to a minute later
	end
end)
task.spawn(function()
	while player:GetAttribute("Loading") do -- never pop up over the loading screen
		player:GetAttributeChangedSignal("Loading"):Wait()
	end
	while true do
		check()
		task.wait(60)
	end
end)
