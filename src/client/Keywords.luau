-- Keyword hints: keywords such as Burn are highlighted in ability text, and hovering
-- (or pressing, on a phone) the text shows what each highlighted keyword does.
-- The explanations live in Shared/Combat/Effects so the rules and the hints stay together.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Effects = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("Effects"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local Keywords = {}

-- Add a keyword here (and its entry in Effects.Info) to give it a hint.
local ORDER = { "Burn", "Shield", "Mark" }
local WIDTH = 300

local function hex(color: Color3): string
	return color:ToHex()
end

-- Highlights keywords in a piece of rich text. Also catches endings such as Burns or Marked.
function Keywords.mark(text: string): string
	for _, key in ORDER do
		local info = Effects.Info[key]
		local marked = string.gsub(text, "%f[%a](" .. key .. "%a*)", function(word)
			return string.format('<font color="#%s"><u>%s</u></font>', hex(info.color), word)
		end)
		text = marked
	end
	return text
end

local function found(text: string): { string }
	local plain = string.gsub(text, "<[^>]+>", "")
	local out = {}
	for _, key in ORDER do
		if string.find(plain, "%f[%a]" .. key) then
			table.insert(out, key)
		end
	end
	return out
end

local tip: Frame? = nil
local tipText: TextLabel? = nil
local owner: GuiObject? = nil
local watch: RBXScriptConnection? = nil

local function build()
	local gui = UIKit.make("ScreenGui", {
		Name = "KeywordHints",
		DisplayOrder = 100,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	})
	local frame = UIKit.make("Frame", {
		Name = "Hint",
		Visible = false,
		Size = UDim2.fromOffset(WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = UIKit.COLORS.bg,
	}, {
		UIKit.make("UICorner", { CornerRadius = UDim.new(0, 8) }),
		UIKit.make("UIStroke", { Color = UIKit.COLORS.muted, Thickness = 2 }),
		UIKit.make("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
	})
	local text = UIKit.make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = UIKit.COLORS.text,
		TextWrapped = true,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	text.Parent = frame
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	tip, tipText = frame, text
end

local function onScreen(target: GuiObject): boolean
	if not target:IsDescendantOf(game) then
		return false
	end
	local node: Instance? = target
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: LayerCollector).Enabled
end

local function hide()
	if tip then
		tip.Visible = false
	end
	owner = nil
	if watch then
		watch:Disconnect()
		watch = nil
	end
end

local function place(point: Vector2)
	if not tip then
		return
	end
	local screen = (tip.Parent :: ScreenGui).AbsoluteSize
	local size = tip.AbsoluteSize
	local x = math.clamp(point.X + 16, 8, math.max(8, screen.X - size.X - 8))
	local y = point.Y + 22
	if y + size.Y + 8 > screen.Y then
		y = math.max(8, point.Y - size.Y - 14)
	end
	tip.Position = UDim2.fromOffset(x, y)
end

local function show(target: GuiObject, point: Vector2)
	local keys = found((target :: any).Text)
	if #keys == 0 then
		return
	end
	if not tip then
		build()
	end
	local lines = {}
	for _, key in keys do
		local info = Effects.Info[key]
		table.insert(lines, string.format('<font color="#%s"><b>%s</b></font>: %s', hex(info.color), info.name, info.text))
	end
	(tipText :: TextLabel).Text = table.concat(lines, "\n");
	(tip :: Frame).Visible = true
	owner = target
	place(point)
	if not watch then
		-- The text can be hidden without the pointer leaving it, for example when a popup closes.
		watch = RunService.Heartbeat:Connect(function()
			if not owner or not onScreen(owner) then
				hide()
			end
		end)
	end
end

-- Call once on any text label or button whose text was passed through Keywords.mark.
function Keywords.attach(target: GuiObject)
	target.MouseEnter:Connect(function()
		show(target, UserInputService:GetMouseLocation())
	end)
	target.MouseMoved:Connect(function()
		if owner == target then
			place(UserInputService:GetMouseLocation())
		end
	end)
	target.MouseLeave:Connect(function()
		if owner == target then
			hide()
		end
	end)
	target.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			local inset = GuiService:GetGuiInset()
			show(target, Vector2.new(input.Position.X, input.Position.Y) + inset)
		end
	end)
	target.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and owner == target then
			hide()
		end
	end)
end

return Keywords
