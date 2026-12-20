--!strict
-- The News window: what changed in recent updates (src/shared/UpdateLog.luau), and a box to enter codes.
-- The hub's News icon (top left, beside Settings) opens it through the OpenNews event in PlayerGui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Config"))
local UpdateLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UpdateLog"))

local COLORS = UIKit.COLORS
local make = UIKit.make
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local battleGui = playerGui:WaitForChild("RiftfallGui")

local gui = make("ScreenGui", {
	Name = "NewsGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 13, -- above the hub (12), below the fight results screen (14)
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local stage = UIKit.stage(gui)

-- Window --------------------------------------------------------------------------------

local shade = make("TextButton", {
	Name = "Shade",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = COLORS.bg,
	BackgroundTransparency = 0.35,
	Text = "",
	AutoButtonColor = false,
	Visible = false,
})
shade.Parent = gui
stage.ZIndex = 2
local window = make("Frame", {
	Name = "News",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UIKit.WINDOW_BIG,
	BackgroundColor3 = COLORS.panel,
	Active = true,
	Visible = false,
}, { UIKit.corner(0.04) })
UIKit.panel(window)
UIKit.heading(window, "Events", "News", 0.13)
window.Parent = stage


-- Update log ------------------------------------------------------------------------------

local log = make("ScrollingFrame", {
	Name = "UpdateLog",
	Position = UDim2.fromScale(0.04, 0.27),
	Size = UDim2.fromScale(0.92, 0.69),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
}, { make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }) })
log.Parent = window

local texts: { [TextLabel]: number } = {}
local function line(text: string, size: number, color: Color3, font: Enum.Font | Font)
	local t = make("TextLabel", {
		Size = UDim2.new(1, -14, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = if typeof(font) == "EnumItem" then font else nil,
		FontFace = if typeof(font) == "Font" then font else nil,
		Text = text,
		TextColor3 = color,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = #log:GetChildren(),
	})
	texts[t] = size
	t.Parent = log
end
for _, entry in UpdateLog do
	line(entry.date, 0.024, COLORS.muted, Enum.Font.BuilderSansMedium)
	line(entry.title, 0.036, COLORS.active, UIKit.TITLE_FONT)
	for _, text in entry.lines do
		line("•  " .. text, 0.027, COLORS.text, Enum.Font.BuilderSansMedium)
	end
	line(" ", 0.02, COLORS.text, Enum.Font.BuilderSansMedium)
end
-- Text grows with the screen, but stays readable on phones.
local function fit()
	local portrait = stage.AbsoluteSize.X < stage.AbsoluteSize.Y
	window.Size = if portrait then UDim2.fromScale(0.94, 0.5) else UDim2.fromScale(0.6, 0.8)
	for t, size in texts do
		t.TextSize = math.max(13, math.round(stage.AbsoluteSize.Y * size * (if portrait then 0.72 else 1)))
	end
end
stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

-- Codes -------------------------------------------------------------------------------------

local codePage = make("Frame", {
	Name = "Codes",
	Position = log.Position,
	Size = log.Size,
	BackgroundTransparency = 1,
	Visible = false,
})
codePage.Parent = window
UIKit.label({
	Position = UDim2.fromScale(0, 0.06),
	Size = UDim2.fromScale(1, 0.1),
	Text = "Have a code? Each one works once.",
	MaxText = 24,
}).Parent = codePage
local box = make("TextBox", {
	Name = "CodeBox",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.22),
	Size = UDim2.fromScale(0.7, 0.16),
	BackgroundColor3 = COLORS.inset,
	BorderSizePixel = 0,
	Font = Enum.Font.BuilderSansBold,
	PlaceholderText = "Type your code",
	PlaceholderColor3 = COLORS.muted,
	Text = "",
	TextColor3 = COLORS.text,
	TextScaled = true,
	ClearTextOnFocus = false,
}, {
	UIKit.corner(0.2),
	UIKit.textCap(28),
	make("UIPadding", { PaddingTop = UDim.new(0.2, 0), PaddingBottom = UDim.new(0.2, 0), PaddingLeft = UDim.new(0.04, 0), PaddingRight = UDim.new(0.04, 0) }),
})
UIKit.trim(box, COLORS.active, 0.4)
box.Parent = codePage
local redeemButton = UIKit.button({
	Name = "Redeem",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromScale(0.36, 0.16),
	Text = "Redeem",
	BackgroundColor3 = COLORS.yellow,
	MaxText = 24,
})
redeemButton.Parent = codePage
local answer = UIKit.label({
	Name = "Answer",
	Position = UDim2.fromScale(0, 0.68),
	Size = UDim2.fromScale(1, 0.12),
	Text = "",
	MaxText = 24,
})
answer.Parent = codePage

local sending = false
local function redeem()
	if sending or string.find(box.Text, "%S") == nil then
		return
	end
	sending = true
	answer.Text = "Checking..."
	answer.TextColor3 = COLORS.muted
	local remote = ReplicatedStorage:WaitForChild("RiftfallRemotes"):WaitForChild("CodeRequest", 10) :: RemoteFunction?
	local ok, res = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(box.Text)
	end)
	sending = false
	if not ok or typeof(res) ~= "table" then
		answer.Text = "Couldn't reach the server"
		answer.TextColor3 = COLORS.hpEnemy
		return
	end
	if not res.ok then
		answer.Text = res.message or "That code doesn't work"
		answer.TextColor3 = COLORS.hpEnemy
		return
	end
	local parts = {}
	for _, key in { "gold", "gems", "cores" } do
		if res.pay[key] > 0 then
			table.insert(parts, string.format("+%d %s", res.pay[key], Config.CurrencyNames[key]))
		end
	end
	answer.Text = if #parts > 0 then "Code redeemed!  " .. table.concat(parts, "  ") else "Code redeemed!"
	answer.TextColor3 = COLORS.active
	box.Text = ""
	-- The hub fetches fresh data, so the new amounts show.
	local control = playerGui:FindFirstChild("DevControl", true)
	if control and control:IsA("BindableFunction") then
		task.spawn(function()
			control:Invoke("get")
		end)
	end
end
redeemButton.Activated:Connect(redeem)
box.FocusLost:Connect(function(enter)
	if enter then
		redeem()
	end
end)

-- The two tabs
local pages: { [string]: GuiObject } = { Updates = log, Codes = codePage }
local tabs: { [string]: TextButton } = {}
local function openPage(name: string)
	for page, object in pages do
		object.Visible = page == name
		UIKit.tab(tabs[page], page == name)
	end
end
for i, name in { "Updates", "Codes" } do
	local b = UIKit.button({
		Name = name .. "Tab",
		Position = UDim2.fromScale(0.04 + (i - 1) * 0.25, 0.155),
		Size = UDim2.fromScale(0.23, 0.085),
		Text = name,
		MaxText = 22,
	})
	b.Parent = window
	tabs[name] = b
	b.Activated:Connect(function()
		openPage(name)
	end)
end
openPage("Updates")

-- Opening and closing -----------------------------------------------------------------------

local function setOpen(open: boolean)
	window.Visible = open
	shade.Visible = open
end
UIKit.closeButton(window, function()
	setOpen(false)
end)
battleGui:GetAttributeChangedSignal("Center"):Connect(function()
	if battleGui:GetAttribute("Center") ~= "panel" then
		setOpen(false) -- a fight started
	end
end)

-- The hub's News icon fires this (HubView menu()).
local openEvent = make("BindableEvent", { Name = "OpenNews" })
openEvent.Event:Connect(function()
	setOpen(not window.Visible)
end)
openEvent.Parent = playerGui

gui.Parent = playerGui
