--!strict
-- First-time tip pop-ups (Earl, 2026-12-18). Tips.show("tower") brings up the "tower" tip from
-- Shared/Progression/Tips once per player, ever: the server keeps the list (TipsService).
-- Tips queue up and show one at a time, and wait while a story scene, the guided first battle or a summon
-- reveal is on screen. In a solo fight the fight holds while the player reads (BattleService "tipHold").
-- TipsWatcher.client.luau decides when each tip comes up; other scripts can call Tips.show too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local TipData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Tips"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local make, label, button, COLORS = UIKit.make, UIKit.label, UIKit.button, UIKit.COLORS

local Tips = {}
Tips.inFight = false -- TipsWatcher keeps this up to date: a solo fight is running, so a tip holds it

local seen: { [string]: boolean } = {}
local loaded = false
local queue: { string } = {}
local queued: { [string]: boolean } = {}
local showing = false
local unsent: { string } = {} -- seen tips not saved on the server yet

-- Saves seen tips on the server; tries again later if the server can't be reached.
local function flush()
	if #unsent == 0 then
		return
	end
	local request = remotes:FindFirstChild("TipsRequest")
	if not request then
		return
	end
	local batch = unsent
	unsent = {}
	local ok, res = pcall(function()
		return (request :: RemoteFunction):InvokeServer("seen", batch)
	end)
	if not ok or res ~= true then
		for _, id in batch do
			table.insert(unsent, id)
		end
		task.delay(10, flush)
	end
end

local function markSeen(id: string)
	if seen[id] then
		return
	end
	seen[id] = true
	table.insert(unsent, id)
end

-- Something else is on screen that a tip must not cover.
local function busy(): boolean
	local riftGui = playerGui:FindFirstChild("RiftfallGui")
	if riftGui and riftGui:GetAttribute("Tutorial") == true then
		return true
	end
	local tutorial = playerGui:FindFirstChild("TutorialGui")
	if tutorial and (tutorial :: ScreenGui).Enabled then
		return true
	end
	-- "Summoning": a summon is waiting on the server, just before its reveal screen (SummonRewards) opens.
	return playerGui:FindFirstChild("StoryGui") ~= nil
		or playerGui:FindFirstChild("FallIn") ~= nil
		or playerGui:FindFirstChild("SummonRewards") ~= nil
		or (riftGui ~= nil and riftGui:GetAttribute("Summoning") == true)
end

local function holdFight(on: boolean)
	local action = remotes:FindFirstChild("BattleAction")
	if action then
		(action :: RemoteEvent):FireServer("tipHold", on)
	end
end

-- Draws one tip and waits until the player closes it.
local function present(id: string, tip: TipData.Tip)
	local gui = make("ScreenGui", {
		Name = "RiftfallTip",
		DisplayOrder = 30, -- above the hub, notices and fight results; under settings, social and summon reveals
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local veil = UIKit.dim(gui, COLORS.bg, 1)
	local stage = UIKit.stage(gui)
	local panel = make("Frame", {
		Name = "Tip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UIKit.WINDOW_SMALL,
		BackgroundColor3 = COLORS.panel,
		ZIndex = 2,
	}, { UIKit.corner(0.06), UIKit.outline(4), UIKit.shade(0.75), make("UISizeConstraint", { MinSize = Vector2.new(300, 190) }) })
	UIKit.panel(panel)

	local hasIcon = tip.icon ~= nil and UIKit.hasIcon(tip.icon)
	local textLeft = if hasIcon then 0.2 else 0.06
	if hasIcon then
		local icon = UIKit.icon(tip.icon :: string, { Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.13, 0.35), ZIndex = 3 })
		make("UIAspectRatioConstraint", { AspectRatio = 1 }).Parent = icon
		icon.Parent = panel
	end
	label({ Name = "New", Position = UDim2.fromScale(textLeft, 0.06), Size = UDim2.fromScale(0.5, 0.1), Text = "NEW", TextColor3 = COLORS.ready, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 16, ZIndex = 3 }).Parent = panel
	label({
		Name = "Title",
		Position = UDim2.fromScale(textLeft, 0.15),
		Size = UDim2.fromScale(0.94 - textLeft, 0.17),
		FontFace = UIKit.TITLE_FONT,
		Text = tip.title,
		TextColor3 = tip.color or COLORS.active,
		TextXAlignment = Enum.TextXAlignment.Left,
		Outline = false,
		MaxText = 34,
		ZIndex = 3,
	}).Parent = panel
	label({
		Name = "Text",
		Position = UDim2.fromScale(textLeft, 0.35),
		Size = UDim2.fromScale(0.94 - textLeft, 0.38),
		Text = tip.text,
		Font = Enum.Font.BuilderSansMedium,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Outline = false,
		MaxText = 26,
		ZIndex = 3,
	}).Parent = panel
	local ok = button({ Name = "GotIt", Text = "Got it", Position = UDim2.fromScale(0.35, 0.77), Size = UDim2.fromScale(0.3, 0.16), BackgroundColor3 = COLORS.yellow, MaxText = 26, ZIndex = 3 })
	ok.Parent = panel
	panel.Parent = stage

	local done = Instance.new("BindableEvent")
	-- A tap meant for whatever was on screen before (a story line, a button) must not close the tip unread.
	-- Got it stays dimmed until it accepts taps, so the wait is visible.
	local readyAt = os.clock() + 1.2
	ok.BackgroundColor3 = COLORS.cooling
	task.delay(1.2, function()
		if ok.Parent then
			ok.BackgroundColor3 = COLORS.yellow
		end
	end)
	local function close()
		if os.clock() >= readyAt then
			done:Fire()
		end
	end
	ok.Activated:Connect(close)
	UIKit.closeButton(panel, close) -- the shared X; it waits like Got it does
	markSeen(id)
	task.spawn(flush)

	local scale = make("UIScale", { Scale = 0.85 })
	scale.Parent = panel
	gui.Parent = playerGui
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(veil, TweenInfo.new(0.18), { BackgroundTransparency = 0.45 }):Play()
	done.Event:Wait()
	gui:Destroy()
	done:Destroy()
end

local function pump()
	if showing then
		return
	end
	showing = true
	-- In a solo fight the fight holds from the first tip until the last one in line is closed, so no turn
	-- slips through between two tips. The hold runs out on the server after a while: keep renewing it.
	local held = false
	local renewing = false
	local function hold()
		-- A tip about a page opened mid-fight doesn't hold it: menus never pause a fight (Gabr).
		local riftGui = playerGui:FindFirstChild("RiftfallGui")
		if held or not Tips.inFight or (riftGui and riftGui:GetAttribute("Center") == "panel") then
			return
		end
		held = true
		holdFight(true)
		if not renewing then
			renewing = true
			task.spawn(function()
				while held do
					task.wait(30)
					if held then
						holdFight(true)
					end
				end
				renewing = false
			end)
		end
	end
	while #queue > 0 do
		while not loaded or busy() do
			task.wait(0.25)
		end
		local id = table.remove(queue, 1) :: string
		queued[id] = nil
		local tip = TipData.LIST[id]
		if tip and not seen[id] then
			hold()
			present(id, tip)
			task.wait(0.15)
		end
	end
	if held then
		held = false
		holdFight(false)
	end
	showing = false
end

-- Shows the tip once per player. Safe to call as often as you like.
function Tips.show(id: string)
	if seen[id] or queued[id] or not TipData.LIST[id] then
		return
	end
	queued[id] = true
	table.insert(queue, id)
	task.spawn(pump)
end

-- Marks tips as seen without showing them (the guided first battle already taught them).
function Tips.markSeen(ids: { string })
	for _, id in ids do
		markSeen(id)
	end
	task.spawn(flush)
end

-- True once the list of seen tips has arrived.
function Tips.ready(): boolean
	return loaded
end

function Tips.seen(id: string): boolean
	return seen[id] == true
end

-- Loads the list of seen tips. Until it arrives, tips wait in the queue.
task.spawn(function()
	local request = remotes:WaitForChild("TipsRequest", 30) :: RemoteFunction?
	for _ = 1, 5 do
		if not request then
			break
		end
		local ok, res = pcall(function()
			return request:InvokeServer("get")
		end)
		if ok and typeof(res) == "table" then
			for id, value in res do
				if value == true then
					seen[id] = true
				end
			end
			break
		end
		task.wait(3)
	end
	loaded = true
end)

return Tips
