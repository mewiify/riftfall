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
	local row = make("Frame", { Size = UDim2.fromScale(1, ROW), BackgroundColor3 = COLORS.inset, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5) })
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
		local y = TOP + (i - 1) * STEP
		local card = make("Frame", { Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, ROW), BackgroundColor3 = COLORS.panelLight, ZIndex = 3 }, { UIKit.corner(0.2) :: Instance, UIKit.outline(2.5), UIKit.shade(0.85) })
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
		local action = button({ Position = UDim2.fromScale(0.74, 0.12), Size = UDim2.fromScale(0.24, 0.76), ZIndex = 4, MaxText = 20, Text = "" })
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
	else
		drawCalendar()
	end
end

local function open(which: string?)
	if which == "daily" or which == "calendar" or which == "weekly" then
		tab = which :: string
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

local function close()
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
