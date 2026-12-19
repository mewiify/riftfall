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
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local COLORS = UIKit.COLORS
local make = UIKit.make

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local dailyRequest = remotes:WaitForChild("DailyRequest") :: RemoteFunction
local dailyUpdate = remotes:WaitForChild("DailyUpdate") :: RemoteEvent
local hubRequest = remotes:WaitForChild("HubRequest") :: RemoteFunction
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent
local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local HeroData = require(Combat:WaitForChild("HeroData"))
local EnemyData = require(Combat:WaitForChild("EnemyData"))

local state: any = nil -- the server's Dailies.view
local offline: any = nil -- the hub view's offline rewards
local tab = "daily"
local busy = false
local poppedToday = false
local fighting = false -- a battle of any mode is running; the calendar never pops up over one

local gui = make("ScreenGui", {
	Name = "RewardsGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 14, -- above the hub (2, 12) and notices (13), under summon results and dev tools
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local dim = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.35, BorderSizePixel = 0 })
dim.Parent = gui
local stage = UIKit.stage(gui)

local page = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.fromScale(0.7, 0.8),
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
local closeButton = button({ Position = UDim2.fromScale(0.89, 0.02), Size = UDim2.fromScale(0.09, 0.09), Text = "Close", MaxText = 17 })
closeButton.Parent = page

local dailyTab = button({ Position = UDim2.fromScale(0.03, 0.13), Size = UDim2.fromScale(0.16, 0.09), Text = "Daily", MaxText = 22 })
dailyTab.Parent = page
local calendarTab = button({ Position = UDim2.fromScale(0.2, 0.13), Size = UDim2.fromScale(0.16, 0.09), Text = "Calendar", MaxText = 22 })
calendarTab.Parent = page
local weeklyTab = button({ Position = UDim2.fromScale(0.37, 0.13), Size = UDim2.fromScale(0.16, 0.09), Text = "Weekly", MaxText = 22 })
weeklyTab.Parent = page
local riddleTab = button({ Position = UDim2.fromScale(0.54, 0.13), Size = UDim2.fromScale(0.16, 0.09), Text = "Challenge", MaxText = 22 })
riddleTab.Parent = page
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
	local row = make("Frame", { Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = COLORS.inset, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5) })
	row.Parent = body
	local minutes = if offline then offline.minutes else 0
	label({ Position = UDim2.fromScale(0.03, 0.1), Size = UDim2.fromScale(0.6, 0.8), ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 22,
		Text = if minutes >= 1 then string.format("Offline rewards: %d gold (%d min)", offline.gold, minutes) else "Offline rewards: building up" }).Parent = row
	local collect = button({ Position = UDim2.fromScale(0.74, 0.12), Size = UDim2.fromScale(0.24, 0.76), ZIndex = 4, Text = "Collect", BackgroundColor3 = if minutes >= 1 then COLORS.yellow else COLORS.cooling, MaxText = 20 })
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
		local y = 0.24 + (i - 1) * 0.22
		local card = make("Frame", { Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = COLORS.panelLight, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5), UIKit.shade(0.85) })
		card.Parent = body
		label({ Position = UDim2.fromScale(0.03, 0.06), Size = UDim2.fromScale(0.5, 0.5), ZIndex = 4, Text = item.text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24 }).Parent = card
		local barBack = make("Frame", { Position = UDim2.fromScale(0.03, 0.62), Size = UDim2.fromScale(0.5, 0.26), BackgroundColor3 = COLORS.inset, ZIndex = 4 }, { UIKit.corner(0.4) :: Instance, UIKit.outline(2) })
		barBack.Parent = card
		make("Frame", { Size = UDim2.fromScale(math.clamp(item.progress / item.goal, 0, 1), 1), BackgroundColor3 = if item.done then COLORS.green else COLORS.blue, ZIndex = 5 }, { UIKit.corner(0.4) :: Instance }).Parent = barBack
		label({ Size = UDim2.fromScale(1, 1), ZIndex = 6, Text = string.format("%d/%d", item.progress, item.goal), MaxText = 16 }).Parent = barBack
		UIKit.icon("Gems", { Position = UDim2.fromScale(0.56, 0.2), Size = UDim2.fromScale(0.06, 0.6), ZIndex = 4 }).Parent = card
		label({ Position = UDim2.fromScale(0.62, 0.2), Size = UDim2.fromScale(0.08, 0.6), ZIndex = 4, Text = tostring(item.gems), MaxText = 22 }).Parent = card

		local action = button({ Position = UDim2.fromScale(0.74, 0.15), Size = UDim2.fromScale(0.24, 0.7), ZIndex = 4, MaxText = 20, Text = "" })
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
		label({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, 0.28), ZIndex = 4, Text = "Day " .. day, MaxText = 16 }).Parent = tile
		UIKit.icon(if reward.cores > 0 then "Cores" else "Gems", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.42, 0.36), ZIndex = 4 }).Parent = tile
		label({ Position = UDim2.fromScale(0.05, 0.7), Size = UDim2.fromScale(0.9, 0.26), ZIndex = 4, MaxText = 16,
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
	local left = state.weekResetIn or 0
	label({ Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.06), ZIndex = 3, MaxText = 18, TextColor3 = COLORS.muted, Outline = false,
		Text = string.format("The same goals every week. New week in %dd %dh.", left // 86400, (left % 86400) // 3600) }).Parent = body
	for i, item in state.weekly or {} do
		local y = 0.07 + (i - 1) * 0.185
		local card = make("Frame", { Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.165), BackgroundColor3 = COLORS.panelLight, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5), UIKit.shade(0.85) })
		card.Parent = body
		label({ Position = UDim2.fromScale(0.03, 0.06), Size = UDim2.fromScale(0.5, 0.5), ZIndex = 4, Text = item.text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24 }).Parent = card
		local barBack = make("Frame", { Position = UDim2.fromScale(0.03, 0.62), Size = UDim2.fromScale(0.5, 0.26), BackgroundColor3 = COLORS.inset, ZIndex = 4 }, { UIKit.corner(0.4) :: Instance, UIKit.outline(2) })
		barBack.Parent = card
		make("Frame", { Size = UDim2.fromScale(math.clamp(item.progress / item.goal, 0, 1), 1), BackgroundColor3 = if item.done then COLORS.green else COLORS.blue, ZIndex = 5 }, { UIKit.corner(0.4) :: Instance }).Parent = barBack
		label({ Size = UDim2.fromScale(1, 1), ZIndex = 6, Text = string.format("%d/%d", item.progress, item.goal), MaxText = 16 }).Parent = barBack
		UIKit.icon("Gems", { Position = UDim2.fromScale(0.56, 0.2), Size = UDim2.fromScale(0.06, 0.6), ZIndex = 4 }).Parent = card
		label({ Position = UDim2.fromScale(0.62, 0.2), Size = UDim2.fromScale(0.08, 0.6), ZIndex = 4, Text = tostring(item.gems), MaxText = 22 }).Parent = card
		local action = button({ Position = UDim2.fromScale(0.74, 0.15), Size = UDim2.fromScale(0.24, 0.7), ZIndex = 4, MaxText = 20, Text = "" })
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

-- The Daily Riddle: today's fixed team and enemies, the hint, and a Play button.
local close: () -> ()
local function names(row: { string }, data: any): string
	local out = {}
	for _, id in row do
		table.insert(out, if data[id] then data[id].name else id)
	end
	return table.concat(out, ", ")
end
local function drawRiddle()
	local r = state.riddle
	if not r then
		return
	end
	local lines = {
		{ string.format("Daily Challenge #%d", r.number), COLORS.active, 0, 0.08 },
		{ "Win with this team. Smart Auto can't: the right choices can.", COLORS.muted, 0.09, 0.06 },
		{ "Your team  Front: " .. names(r.team.Front, HeroData) .. "   Back: " .. (if #r.team.Back > 0 then names(r.team.Back, HeroData) else "none"), nil, 0.18, 0.07 },
		{ "Enemies  Front: " .. names(r.enemies.Front, EnemyData) .. "   Back: " .. (if #r.enemies.Back > 0 then names(r.enemies.Back, EnemyData) else "none"), nil, 0.26, 0.07 },
		{ "Hint: " .. r.hint, COLORS.muted, 0.36, 0.1 },
		{ if r.solved then "Done for today. A new challenge comes with the new day."
			else string.format("First win today: +%d Gems, +%d Gold", r.reward.gems, r.reward.gold), if r.solved then COLORS.green else nil, 0.5, 0.07 },
	}
	for _, line in lines do
		label({ Position = UDim2.fromScale(0, line[3]), Size = UDim2.fromScale(1, line[4]), ZIndex = 3, MaxText = 20, Text = line[1],
			TextColor3 = line[2], TextWrapped = true, Outline = line[2] == nil }).Parent = body
	end
	if r.solved then
		return -- locked until the next day once the reward is claimed
	end
	local play = button({ Position = UDim2.fromScale(0.35, 0.66), Size = UDim2.fromScale(0.3, 0.12), ZIndex = 3, MaxText = 24,
		Text = "Play", BackgroundColor3 = COLORS.green })
	play.Parent = body
	play.Activated:Connect(function()
		if fighting then
			return
		end
		battleAction:FireServer("startRiddle")
		close()
	end)
end

local function formatReset(seconds: number): string
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	return string.format("New day in %dh %02dm", h, m)
end

function redraw()
	if not gui.Enabled or not state then
		return
	end
	clearBody()
	UIKit.tab(dailyTab, tab == "daily")
	UIKit.tab(calendarTab, tab == "calendar")
	UIKit.tab(weeklyTab, tab == "weekly")
	UIKit.tab(riddleTab, tab == "riddle")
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
	elseif tab == "riddle" then
		drawRiddle()
	else
		drawCalendar()
	end
end

local function open(which: string?)
	if which == "daily" or which == "calendar" or which == "weekly" or which == "riddle" then
		tab = which
	end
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

function close()
	gui.Enabled = false
end

closeButton.Activated:Connect(close)
dim.Activated:Connect(close)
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
riddleTab.Activated:Connect(function()
	tab = "riddle"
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
local function maybePopUp()
	if not state then
		return
	end
	if not state.calReady then
		poppedToday = false -- claimed: the next new day may pop up again
	elseif state.tutorialDone and not fighting and battleGui:GetAttribute("Tutorial") ~= true and not poppedToday then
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
		fighting = true
	elseif message.type == "end" then
		fighting = false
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
