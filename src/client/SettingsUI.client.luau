--!strict
-- The Settings window, opened by the gear buttons on the hub and the battle screen.
-- Four pages: Battle (campaign Auto retry and Auto next), Sound (volumes, mute),
-- Display (text size, reduced motion, reduced effects) and Controls. The pages scroll.
-- Every change is saved by the Settings module and applies right away.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Sound = require(script.Parent:WaitForChild("Sound"))

local make = UIKit.make
local COLORS = UIKit.COLORS
local player = Players.LocalPlayer

-- Other scripts open the window by firing this. Fire("Controls") opens that page.
local openEvent = Instance.new("BindableEvent")
openEvent.Name = "OpenSettings"
openEvent.Parent = script.Parent

local gui = make("ScreenGui", {
	Name = "RiftfallSettings",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 40,
	Enabled = false,
})

-- Dark cover behind the window. It only blocks the screen behind: the X closes the window.
UIKit.dim(gui, Color3.new(0, 0, 0), 0.45)

local stage = UIKit.stage(gui)
local window = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UIKit.WINDOW_SMALL,
	BackgroundColor3 = COLORS.panel,
	Active = true, -- taps inside the window don't reach the cover
}, { UIKit.corner(0.06) :: Instance, UIKit.outline(3) })
make("UISizeConstraint", { MinSize = Vector2.new(330, 280) }).Parent = window
window.Parent = stage

-- Phones are short: the window takes almost the whole height there.
local function fitWindow()
	local phone = gui.AbsoluteSize.Y > 0 and gui.AbsoluteSize.Y < 600
	window.Size = if phone then UDim2.fromScale(0.7, 0.92) else UIKit.WINDOW_SMALL
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitWindow)
fitWindow()

UIKit.panel(window)
UIKit.heading(window, "Settings", "Settings", 0.14)

local function close()
	gui.Enabled = false
end
UIKit.closeButton(window, close)
-- Esc opens Roblox's own menu, so close the window when that menu opens.
GuiService.MenuOpened:Connect(close)

-- Pages and the tabs that switch them ------------------------------------------------------

local PAGE_NAMES = { "Battle", "Sound", "Display", "Controls" }
local pages: { [string]: Frame } = {}
local tabs: { [string]: TextButton } = {}
local current = "Battle"

local function showPage(name: string)
	current = name
	for key, page in pages do
		page.Visible = key == name
		UIKit.tab(tabs[key], key == name)
	end
end

for i, name in PAGE_NAMES do
	local b = UIKit.button({
		Position = UDim2.fromScale(0.04 + (i - 1) * 0.235, 0.16),
		Size = UDim2.fromScale(0.215, 0.09),
		Text = name,
		MaxText = 22,
	})
	b.Parent = window
	b.Activated:Connect(function()
		showPage(name)
	end)
	tabs[name] = b
	-- Rows stack in a scrolling list, so a page can hold more rows than fit. Controls has its own list.
	local page = make(if name == "Controls" then "Frame" else "ScrollingFrame", {
		Name = name,
		Position = UDim2.fromScale(0, 0.27),
		Size = UDim2.fromScale(1, 0.71),
		BackgroundTransparency = 1,
		Visible = false,
	})
	if page:IsA("ScrollingFrame") then
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 6
		page.CanvasSize = UDim2.new()
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.ScrollingDirection = Enum.ScrollingDirection.Y
		make("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
		}).Parent = page
		make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }).Parent = page
	end
	page.Parent = window
	pages[name] = page
end

openEvent.Event:Connect(function(pageName: string?)
	showPage(if pageName and pages[pageName] then pageName else current)
	gui.Enabled = true
end)

-- One row: a name (and an optional hint below it) on the left, a control on the right.
-- Rows keep their shape (width to height) so the list can scroll.
-- ScaleWithParentSize sets the height from the width; the default type fits inside the zero height and hides the row.
local function row(page: Frame, index: number, name: string, hint: string?): Frame
	local r = make("Frame", {
		LayoutOrder = index,
		Size = UDim2.fromScale(0.92, 0),
		BackgroundColor3 = COLORS.inset,
	}, { UIKit.corner(0.25) :: Instance, make("UIAspectRatioConstraint", { AspectRatio = 7.5, AspectType = Enum.AspectType.ScaleWithParentSize }) })
	UIKit.label({
		Text = name,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromScale(0.04, if hint then 0.08 else 0.15),
		Size = UDim2.fromScale(0.36, if hint then 0.5 else 0.7),
		MaxText = 24,
	}).Parent = r
	if hint then
		UIKit.label({
			Text = hint,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = COLORS.muted,
			Position = UDim2.fromScale(0.04, 0.58),
			Size = UDim2.fromScale(0.36, 0.32),
			MaxText = 16,
			Outline = false,
		}).Parent = r
	end
	UIKit.trim(r, COLORS.muted, 0.78)
	r.Parent = page
	return r
end

-- Sound page ---------------------------------------------------------------------------------

-- A slider from 0 to 100 for one setting. Drag or tap anywhere on the bar.
local function slider(page: Frame, index: number, name: string, key: string, preview: string)
	local r = row(page, index, name)
	local bar = make("Frame", {
		Position = UDim2.fromScale(0.42, 0.4),
		Size = UDim2.fromScale(0.42, 0.2),
		BackgroundColor3 = COLORS.outline,
	}, { UIKit.corner(1) :: Instance })
	bar.Parent = r
	-- The bar is thin, so the area that takes a press is the full height of the row.
	local grab = make("TextButton", {
		Position = UDim2.fromScale(0.4, 0),
		Size = UDim2.fromScale(0.46, 1),
		BackgroundTransparency = 1,
		Text = "",
		Selectable = false, -- no button click: the slider plays its own preview
		ZIndex = 3,
	})
	grab.Parent = r
	local fill = make("Frame", {
		Size = UDim2.fromScale(Settings.get(key), 1),
		BackgroundColor3 = COLORS.active,
	}, { UIKit.corner(1) :: Instance })
	fill.Parent = bar
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(Settings.get(key), 0.5),
		Size = UDim2.fromScale(1.9, 1.9),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = COLORS.text,
		ZIndex = 2,
	}, { UIKit.corner(1) :: Instance, UIKit.outline(2) })
	knob.Parent = bar
	local number = UIKit.label({
		Position = UDim2.fromScale(0.87, 0.2),
		Size = UDim2.fromScale(0.12, 0.6),
		MaxText = 22,
	})
	number.Parent = r

	local function show(value: number)
		fill.Size = UDim2.fromScale(value, 1)
		knob.Position = UDim2.fromScale(value, 0.5)
		number.Text = tostring(math.round(value * 100))
	end
	show(Settings.get(key))
	Settings.changed:Connect(function(k, value)
		if k == key then
			show(value)
		end
	end)

	local dragging: InputObject? = nil
	local function setFrom(x: number)
		local value = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		Settings.set(key, math.round(value * 20) / 20) -- steps of 5
	end
	grab.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or rawequal(input, dragging)) then
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (rawequal(input, dragging) or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			Sound.play(preview) -- let the player hear the new level
		end
	end)
end

-- A row of buttons, one per choice; the chosen one is highlighted.
local function choices(page: Frame, index: number, name: string, hint: string?, key: string, list: { { any } })
	local r = row(page, index, name, hint)
	local buttons: { [any]: TextButton } = {}
	local width = 0.56 / #list
	for i, pair in list do
		local value, caption = pair[1], pair[2]
		local b = UIKit.button({
			Position = UDim2.fromScale(0.42 + (i - 1) * width, 0.14),
			Size = UDim2.fromScale(width - 0.015, 0.72),
			Text = caption,
			MaxText = 20,
		})
		b.Parent = r
		b.Activated:Connect(function()
			Settings.set(key, value)
		end)
		buttons[value] = b
	end
	local function show()
		for value, b in buttons do
			UIKit.tab(b, Settings.get(key) == value)
		end
	end
	show()
	Settings.changed:Connect(function(k)
		if k == key then
			show()
		end
	end)
end

do
	local page = pages.Sound
	slider(page, 1, "Music", "music", "click")
	slider(page, 2, "Sound effects", "effects", "hit")
	local r = row(page, 3, "Mute all")
	local toggle = UIKit.button({
		Position = UDim2.fromScale(0.42, 0.14),
		Size = UDim2.fromScale(0.27, 0.72),
		Text = "",
		MaxText = 20,
	})
	toggle.Parent = r
	local function show()
		local muted = Settings.get("muted")
		toggle.Text = if muted then "Muted" else "Sound on"
		toggle.BackgroundColor3 = if muted then COLORS.red else COLORS.green
	end
	show()
	toggle.Activated:Connect(function()
		Settings.set("muted", not Settings.get("muted"))
	end)
	Settings.changed:Connect(function(k)
		if k == "muted" then
			show()
		end
	end)
	-- Back to the starting volumes.
	local reset = UIKit.button({
		Position = UDim2.fromScale(0.71, 0.14),
		Size = UDim2.fromScale(0.27, 0.72),
		Text = "Reset",
		BackgroundColor3 = COLORS.panelLight,
		MaxText = 20,
	})
	reset.Parent = r
	reset.Activated:Connect(Settings.reset)
end

-- Battle page --------------------------------------------------------------------------------
-- Campaign Auto retry and Auto next. They are player attributes that CampaignAuto.client.luau sends to
-- the server. They live only here (Gabr). Both can be on.

do
	local page = pages.Battle
	local function switch(index: number, name: string, hint: string, attribute: string)
		local r = row(page, index, name, hint)
		local toggle = UIKit.button({
			Position = UDim2.fromScale(0.42, 0.14),
			Size = UDim2.fromScale(0.27, 0.72),
			Text = "",
			MaxText = 20,
		})
		toggle.Parent = r
		local function show()
			local on = player:GetAttribute(attribute) == true
			toggle.Text = if on then "On" else "Off"
			UIKit.tab(toggle, on)
		end
		show()
		toggle.Activated:Connect(function()
			player:SetAttribute(attribute, player:GetAttribute(attribute) ~= true)
		end)
		player:GetAttributeChangedSignal(attribute):Connect(show)
	end
	switch(1, "Auto retry", "Campaign: play the stage again", "AutoReplay")
	switch(2, "Auto next", "Next stage or floor after a win", "AutoNext")
	local note = make("Frame", { LayoutOrder = 3, Size = UDim2.fromScale(0.92, 0), BackgroundTransparency = 1 },
		{ make("UIAspectRatioConstraint", { AspectRatio = 7.5, AspectType = Enum.AspectType.ScaleWithParentSize }) })
	UIKit.label({
		Name = "AutoExplained",
		Text = "With both on, a win moves on and a loss tries again.",
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Position = UDim2.fromScale(0.04, 0.1),
		Size = UDim2.fromScale(0.92, 0.8),
		MaxText = 18,
		Outline = false,
	}).Parent = note
	note.Parent = page
end

-- Display page -------------------------------------------------------------------------------

do
	local page = pages.Display
	choices(page, 1, "Text size", nil, "textSize", { { 1, "Normal" }, { 2, "Large" }, { 3, "Larger" } })
	choices(page, 2, "Reduce motion", "Stops sliding and bouncing", "reducedMotion", {
		{ "device", "Device" },
		{ "on", "On" },
		{ "off", "Off" },
	})
	choices(page, 3, "Reduce effects", "For slower phones", "reducedEffects", { { false, "Off" }, { true, "On" } })
end

-- Controls page ------------------------------------------------------------------------------

do
	local page = pages.Controls
	local list = make("ScrollingFrame", {
		Position = UDim2.fromScale(0.04, 0.03),
		Size = UDim2.fromScale(0.92, 0.9),
		BackgroundColor3 = COLORS.inset,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, { UIKit.corner(0.04) :: Instance })
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = list
	make("UIPadding", {
		PaddingLeft = UDim.new(0.03, 0),
		PaddingRight = UDim.new(0.03, 0),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}).Parent = list
	list.Parent = page

	local order = 0
	local labels: { { label: TextLabel, base: number } } = {}
	local function line(text: string, heading: boolean)
		order += 1
		local base = if heading then 20 else 16
		local l = make("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = text,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = if heading then Enum.Font.BuilderSansBold else Enum.Font.BuilderSansMedium,
			TextColor3 = if heading then COLORS.active else COLORS.text,
			TextSize = base,
		})
		l.Parent = list
		table.insert(labels, { label = l, base = base })
	end

	local CONTROLS: { { title: string, lines: { string } } } = {
		{ title = "Battles", lines = {
			"Tap or click a ready ability on a hero's card, or press Attack.",
			"Auto lets your heroes choose for themselves. Speed makes the fight play faster.",
			"Surrender leaves the fight.",
		} },
		{ title = "Words and heroes", lines = {
			"Tap or hover over a coloured word, like Burn, to see what it does.",
			"Tap a hero to open their card.",
		} },
		{ title = "Menus", lines = {
			"The buttons on the sides move between Campaign, Modes, Units, Summon and the rest.",
			"The X in a window's top-right corner closes it. Esc opens Roblox's menu.",
		} },
		{ title = "Keyboard (in battle)", lines = {
			"Space: Attack",
			"1, 2, 3, 4: the hero's first to fourth ability (the 4th comes with an evolution), when ready",
			"A: switch Auto on or off",
			"S: change the battle speed",
		} },
		{ title = "Controller", lines = {
			"Move between buttons with the left stick or the d-pad, and press A to choose.",
		} },
	}
	for _, group in CONTROLS do
		line(group.title, true)
		for _, text in group.lines do
			line(text, false)
		end
	end

	-- This page uses fixed text sizes, so it follows the Text size setting directly.
	local function scaleText()
		local scale = Settings.textScale()
		for _, item in labels do
			item.label.TextSize = math.round(item.base * scale)
		end
	end
	scaleText()
	Settings.changed:Connect(function(k)
		if k == "textSize" then
			scaleText()
		end
	end)
end

showPage("Battle")
gui.Parent = player:WaitForChild("PlayerGui")
