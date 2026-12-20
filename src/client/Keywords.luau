-- Keyword hints: keywords such as Burn are highlighted in ability text, and hovering
-- (or pressing, on a phone) the highlighted word shows what that keyword does.
-- The explanations live in Shared/Combat/Effects so the rules and the hints stay together.
--
-- Roblox cannot say where a word sits inside a text label, so this module lays the text
-- out itself (same font, size, wrapping and alignment) to find each keyword's box.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Effects = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("Effects"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local Keywords = {}

-- Add a keyword here (and its entry in Effects.Info) to give it a hint.
local ORDER = { "Burn", "Poison", "Regen", "Chill", "Rally", "Shield", "Mark", "Taunt" }
local WIDTH = 300
local MOUSE_PAD = 3 -- extra pixels around a word that still count as hovering it
local TOUCH_PAD = 12 -- fingers are less precise than a mouse
-- Our measurements run a few pixels wide, so a line may pass the edge by this much before wrapping.
local WRAP_SLACKS = { 3, 9, 16 }

local function hex(color: Color3): string
	return color:ToHex()
end

-- Highlights keywords in a piece of rich text. Also catches endings such as Burns or Marked.
-- Hints are found by the underline, so do not underline other text in a label that uses them.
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

-- The same text with the meaning of every keyword in it written underneath, for windows with room.
function Keywords.explain(text: string): string
	local out = Keywords.mark(text)
	for _, key in ORDER do
		if string.find(text, "%f[%a]" .. key) then
			local info = Effects.Info[key]
			out ..= string.format('\n\n<font color="#%s"><b>%s</b></font>: %s', hex(info.color), info.name, info.text)
		end
	end
	return out
end

local function keyFor(word: string): string?
	for _, key in ORDER do
		if string.sub(word, 1, #key) == key then
			return key
		end
	end
	return nil
end

-- Text layout ---------------------------------------------------------------------

type Token = { kind: string, text: string?, bold: boolean?, size: number?, key: string? }

local ENTITIES = { ["&lt;"] = "<", ["&gt;"] = ">", ["&amp;"] = "&", ["&quot;"] = '"', ["&apos;"] = "'" }

-- Splits rich text into words, spaces and line breaks, remembering bold, size and underline.
local function tokenize(text: string): { Token }
	local tokens: { Token } = {}
	local bold, underline = 0, 0
	local sizes: { number | boolean } = {}
	local pos = 1
	while pos <= #text do
		if string.sub(text, pos, pos) == "<" then
			local close = string.find(text, ">", pos, true)
			if not close then
				break
			end
			local tag = string.lower(string.sub(text, pos + 1, close - 1))
			if tag == "b" then
				bold += 1
			elseif tag == "/b" then
				bold -= 1
			elseif tag == "u" then
				underline += 1
			elseif tag == "/u" then
				underline -= 1
			elseif string.sub(tag, 1, 4) == "font" then
				table.insert(sizes, tonumber(string.match(tag, 'size="(%d+)"')) or false)
			elseif tag == "/font" then
				table.remove(sizes)
			elseif tag == "br" or tag == "br/" or tag == "br /" then
				table.insert(tokens, { kind = "newline" })
			end
			pos = close + 1
		else
			local stop = (string.find(text, "<", pos, true) or (#text + 1)) - 1
			local chunk = string.gsub(string.sub(text, pos, stop), "&%a+;", ENTITIES)
			local size: number? = nil
			for i = #sizes, 1, -1 do
				if sizes[i] then
					size = sizes[i] :: number
					break
				end
			end
			local at = 1
			while at <= #chunk do
				local c = string.sub(chunk, at, at)
				if c == "\n" then
					table.insert(tokens, { kind = "newline" })
					at += 1
				elseif c == " " then
					local last = string.match(chunk, "^ +()", at) :: number
					table.insert(tokens, { kind = "space", size = size })
					at = last
				else
					local word = string.match(chunk, "^[^ \n]+", at) :: string
					table.insert(tokens, {
						kind = "word",
						text = word,
						bold = bold > 0,
						size = size,
						key = if underline > 0 then keyFor(word) else nil,
					})
					at += #word
				end
			end
			pos = stop + 1
		end
	end
	return tokens
end

local BOLD_FONT = {
	[Enum.Font.BuilderSans] = Enum.Font.BuilderSansBold,
	[Enum.Font.BuilderSansMedium] = Enum.Font.BuilderSansBold,
	[Enum.Font.SourceSans] = Enum.Font.SourceSansBold,
}
local HUGE = Vector2.new(100000, 100000)
local measured: { [string]: Vector2 } = {}

local function measure(text: string, size: number, font: Enum.Font): Vector2
	local id = font.Name .. size .. text
	local value = measured[id]
	if not value then
		value = TextService:GetTextSize(text, size, font, HUGE)
		measured[id] = value
	end
	return value
end

type Box = { key: string, x: number, y: number, w: number, h: number }
type Line = { w: number, h: number, boxes: { Box } }

-- Wraps the tokens at the given width and font size, the same way the label does.
-- Widths are measured on whole runs of text rather than word by word, because each
-- measurement rounds up and the error would otherwise grow along the line.
local function layout(tokens: { Token }, font: Enum.Font, base: number, width: number, slack: number): ({ Line }, number, number)
	local lines: { Line } = {}
	local baseHeight = measure("Ag", base, font).Y
	local line: Line = { w = 0, h = 0, boxes = {} }
	local total, widest = 0, 0
	-- done: width of finished runs on this line. run: the text of the current run.
	local done, run, runFont, runSize = 0, "", font, base
	local function finish()
		line.h = math.max(line.h, baseHeight)
		total += line.h
		widest = math.max(widest, line.w)
		table.insert(lines, line)
		line = { w = 0, h = 0, boxes = {} }
		done, run = 0, ""
	end
	local function runWidth(text: string, f: Enum.Font, s: number): number
		return if text == "" then 0 else measure(text, s, f).X
	end
	local spaces = ""
	local i = 1
	while i <= #tokens do
		local token = tokens[i]
		if token.kind == "newline" then
			finish()
			spaces = ""
			i += 1
		elseif token.kind == "space" then
			spaces = " "
			i += 1
		else
			-- Words with no space between them (such as a keyword and its full stop) wrap together.
			local unit = {}
			while i <= #tokens and tokens[i].kind == "word" do
				table.insert(unit, tokens[i])
				i += 1
			end
			-- Places the unit after the given line state and reports where each part lands.
			local function place(d: number, r: string, rf: Enum.Font, rs: number, lead: string)
				local parts = {}
				local height = 0
				for index, word in unit do
					local f = if word.bold then BOLD_FONT[font] or font else font
					local s = word.size or base
					if f ~= rf or s ~= rs then
						d += runWidth(r, rf, rs)
						r, rf, rs = "", f, s
					end
					local text = word.text :: string
					local own = measure(text, s, f)
					r ..= (if index == 1 then lead else "") .. text
					local right = d + runWidth(r, rf, rs)
					table.insert(parts, { key = word.key, x = right - own.X, w = own.X, h = own.Y })
					height = math.max(height, own.Y)
				end
				return d, r, rf, rs, d + runWidth(r, rf, rs), parts, height
			end
			local lead = if line.w > 0 then spaces else ""
			local d, r, rf, rs, right, parts, height = place(done, run, runFont, runSize, lead)
			if line.w > 0 and right > width + slack then
				finish()
				d, r, rf, rs, right, parts, height = place(0, "", runFont, runSize, "")
			end
			done, run, runFont, runSize = d, r, rf, rs
			for _, part in parts do
				if part.key then
					table.insert(line.boxes, { key = part.key, x = part.x, y = 0, w = part.w, h = part.h })
				end
			end
			line.w = right
			line.h = math.max(line.h, height)
			spaces = ""
		end
	end
	finish()
	return lines, total, widest
end

-- Where each highlighted keyword sits inside the label, in pixels from its top-left corner.
function Keywords.regions(target: TextLabel | TextButton): { Box }
	local tokens = tokenize(target.Text)
	local hasKey = false
	for _, token in tokens do
		if token.key then
			hasKey = true
			break
		end
	end
	if not hasKey then
		return {}
	end
	local font = target.Font
	local area = target.AbsoluteSize
	local wrapWidth = if target.TextWrapped or target.TextScaled then area.X else 100000

	-- The label does not say which font size scaling picked or exactly where it wrapped,
	-- so try the possible sizes and keep the layout that best matches the text's real bounds.
	local sizes = { target.TextSize }
	if target.TextScaled then
		local limit = target:FindFirstChildOfClass("UITextSizeConstraint")
		local top = math.min(if limit then limit.MaxTextSize else 100, 100)
		local floor = if limit then math.max(limit.MinTextSize, 1) else 1
		sizes = {}
		for size = top, floor, -1 do
			table.insert(sizes, size)
		end
	end
	local real = target.TextBounds
	local lines: { Line } = {}
	local total = 0
	local best = math.huge
	for _, size in sizes do
		for _, slack in WRAP_SLACKS do
			local tryLines, tryTotal, tryWidest = layout(tokens, font, size, wrapWidth, slack)
			local score = math.abs(tryTotal - real.Y) * 2 + math.abs(tryWidest - real.X)
			if score < best then
				best, lines, total = score, tryLines, tryTotal
			end
		end
		if best <= 3 then
			break
		end
	end

	local out: { Box } = {}
	local y = 0
	if target.TextYAlignment == Enum.TextYAlignment.Center then
		y = (area.Y - total) / 2
	elseif target.TextYAlignment == Enum.TextYAlignment.Bottom then
		y = area.Y - total
	end
	for _, line in lines do
		local x = 0
		if target.TextXAlignment == Enum.TextXAlignment.Center then
			x = (area.X - line.w) / 2
		elseif target.TextXAlignment == Enum.TextXAlignment.Right then
			x = area.X - line.w
		end
		for _, box in line.boxes do
			table.insert(out, { key = box.key, x = x + box.x, y = y + line.h - box.h, w = box.w, h = box.h })
		end
		y += line.h
	end
	return out
end

local cache: { [Instance]: { text: string, size: Vector2, boxes: { Box } } } = setmetatable({}, { __mode = "k" }) :: any

-- Labels that are one keyword as a whole, like the effect badges in battle: what they stand for now.
local whole: { [Instance]: () -> string } = setmetatable({}, { __mode = "k" }) :: any

local function keyAt(target: any, point: Vector2, pad: number): string?
	if whole[target] then
		local at, size = point - target.AbsolutePosition, target.AbsoluteSize
		local inside = at.X >= -pad and at.Y >= -pad and at.X <= size.X + pad and at.Y <= size.Y + pad
		return if inside then whole[target]() else nil
	end
	local entry = cache[target]
	if not entry or entry.text ~= target.Text or entry.size ~= target.AbsoluteSize then
		entry = { text = target.Text, size = target.AbsoluteSize, boxes = Keywords.regions(target) }
		cache[target] = entry
	end
	local rel = point - target.AbsolutePosition
	for _, box in entry.boxes do
		if rel.X >= box.x - pad and rel.X <= box.x + box.w + pad and rel.Y >= box.y - pad and rel.Y <= box.y + box.h + pad then
			return box.key
		end
	end
	return nil
end

-- The pointer in the same coordinates as GuiObject.AbsolutePosition.
local function pointer(): Vector2
	return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
end

-- The hint box ----------------------------------------------------------------------

local tip: Frame? = nil
local tipText: TextLabel? = nil
local owner: GuiObject? = nil
local ownerKey: string? = nil
local byTouch = false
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
		Font = Enum.Font.BuilderSansMedium,
		TextSize = 15,
		TextColor3 = UIKit.COLORS.text,
		TextWrapped = true,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	-- The Text size setting (Settings window) makes hints bigger, right away.
	local function scale()
		text.TextSize = math.round(15 * UIKit.textScale())
		frame.Size = UDim2.fromOffset(math.round(WIDTH * UIKit.textScale()), 0) -- a wider box, so lines stay short
	end
	scale()
	local settingsModule = script.Parent:FindFirstChild("Settings")
	if settingsModule then
		(require(settingsModule) :: any).changed:Connect(function(key)
			if key == "textSize" then
				scale()
			end
		end)
	end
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
	owner, ownerKey = nil, nil
	if watch then
		watch:Disconnect()
		watch = nil
	end
end

-- point is in AbsolutePosition coordinates; the hint's own screen ignores the top inset.
local function place(point: Vector2)
	if not tip then
		return
	end
	point += GuiService:GetGuiInset()
	local screen = (tip.Parent :: ScreenGui).AbsoluteSize
	local size = tip.AbsoluteSize
	local x = math.clamp(point.X + 16, 8, math.max(8, screen.X - size.X - 8))
	local y = point.Y + 22
	if y + size.Y + 8 > screen.Y then
		y = math.max(8, point.Y - size.Y - 14)
	end
	tip.Position = UDim2.fromOffset(x, y)
end

local function show(target: GuiObject, key: string, point: Vector2, touch: boolean)
	if not tip then
		build()
	end
	if owner ~= target or ownerKey ~= key then
		local info = Effects.Info[key];
		(tipText :: TextLabel).Text = string.format('<font color="#%s"><b>%s</b></font>: %s', hex(info.color), info.name, info.text)
	end
	(tip :: Frame).Visible = true
	owner, ownerKey, byTouch = target, key, touch
	place(point)
	if not watch then
		-- Leaving the word is checked every frame: the label's own leave event is unreliable,
		-- and the text can be hidden without the pointer moving (a popup closing).
		watch = RunService.Heartbeat:Connect(function()
			if not owner or not onScreen(owner) then
				hide()
			elseif not byTouch then
				local at = pointer()
				local now = keyAt(owner, at, MOUSE_PAD)
				if now then
					show(owner, now, at, false)
				else
					hide()
				end
			end
		end)
	end
end

-- Call once on any text label or button whose text was passed through Keywords.mark.
function Keywords.attach(target: GuiObject)
	local function hover()
		local at = pointer()
		local key = keyAt(target, at, MOUSE_PAD)
		if key then
			show(target, key, at, false)
		elseif owner == target and not byTouch then
			hide()
		end
	end
	target.MouseEnter:Connect(hover)
	target.MouseMoved:Connect(hover)
	target.MouseLeave:Connect(function()
		if owner == target and not byTouch then
			hide()
		end
	end)
	target.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			local key = keyAt(target, at, TOUCH_PAD)
			if key then
				show(target, key, at, true)
			end
		end
	end)
	target.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and owner == target then
			hide()
		end
	end)
end

-- Call once on a label that stands for one effect. key returns its name in Effects.Info.
function Keywords.hint(target: GuiObject, key: () -> string)
	whole[target] = key
	Keywords.attach(target)
end

return Keywords
