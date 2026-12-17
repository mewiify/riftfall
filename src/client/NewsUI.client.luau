--!strict
-- The News window: what changed in recent updates (src/shared/UpdateLog.luau), and a box to enter codes.
-- Its button sits under the hub's left side menu. It is hidden in battle and during the tutorial.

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
	Size = UDim2.fromScale(0.6, 0.8),
	BackgroundColor3 = COLORS.panel,
	Active = true,
	Visible = false,
}, { UIKit.corner(0.04) })
UIKit.panel(window)
UIKit.heading(window, "Events", "News", 0.13)
window.Parent = stage

local closeButton = UIKit.button({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(0.975, 0.025),
	Size = UDim2.fromScale(0.16, 0.08),
	Text = "Close",
	MaxText = 20,
	ZIndex = 3,
})
closeButton.Parent = window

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
local function line(text: string, size: number, color: Color3, font: Enum.Font)
	local t = make("TextLabel", {
		Size = UDim2.new(1, -14, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = font,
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
	line(entry.date, 0.024, COLORS.muted, Enum.Font.GothamMedium)
	line(entry.title, 0.036, COLORS.active, Enum.Font.Merriweather)
	for _, text in entry.lines do
		line("•  " .. text, 0.027, COLORS.text, Enum.Font.GothamMedium)
	end
	line(" ", 0.02, COLORS.text, Enum.Font.GothamMedium)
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
	Font = Enum.Font.GothamBold,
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
closeButton.Activated:Connect(function()
	setOpen(false)
end)
shade.Activated:Connect(function()
	setOpen(false)
end)
battleGui:GetAttributeChangedSignal("Center"):Connect(function()
	if battleGui:GetAttribute("Center") ~= "panel" then
		setOpen(false) -- a fight started
	end
end)

-- The button follows the hub's side menu wherever it is drawn, like the Codex button does.
local openButton = UIKit.button({
	Name = "OpenNews",
	Text = "News",
	BackgroundColor3 = COLORS.blue,
	MaxText = 22,
	Visible = false,
	ZIndex = 20,
})
local function follow()
	local hub = playerGui:FindFirstChild("RiftfallHubView")
	local show = hub ~= nil and hub:IsA("ScreenGui") and hub.Enabled and battleGui:GetAttribute("Tutorial") ~= true
	if show then
		local layer = hub :: ScreenGui
		local portrait = layer.AbsoluteSize.X < layer.AbsoluteSize.Y
		local target = layer:FindFirstChild(if portrait then "GoModes" else "GoUnits", true)
		if target and target:IsA("GuiObject") then
			if openButton.Parent ~= layer then
				openButton.Parent = layer
			end
			local at, size = target.AbsolutePosition - layer.AbsolutePosition, target.AbsoluteSize
			local w, h = math.max(if portrait then 90 else 60, math.floor(size.X)), math.max(36, math.floor(size.Y * 0.35))
			openButton.Size = UDim2.fromOffset(w, h)
			openButton.Position = UDim2.fromOffset(at.X, if portrait then at.Y - h - 6 else at.Y + size.Y + 8)
		else
			show = false
		end
	end
	openButton.Visible = show
end
task.spawn(function()
	while true do
		follow()
		task.wait(0.2)
	end
end)
openButton.Activated:Connect(function()
	setOpen(not window.Visible)
end)

gui.Parent = playerGui
