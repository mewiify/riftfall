-- Where every GUI object lands on a phone screen, and how tall its text comes out. Used when a universe is made with
-- device = "phone" (Universe.screen), so scenarios can check that text is readable and buttons are big enough to tap.
-- It follows Roblox's rules for Size, Position, AnchorPoint, UIScale, size and aspect limits, padding, list and grid
-- layouts and scrolling frames. Text widths are estimates, so treat text sizes as close, not exact.

local roblox = require("@lune/roblox")
local Instance = require("./Instance")
local Vector2 = roblox.Vector2

local Layout = {}

type Box = { x: number, y: number, w: number, h: number, k: number } -- k = every UIScale from the screen down to here

local function kids(inst: any): { any }
	return Instance.state[inst].children
end
local function class(inst: any): string
	return Instance.className(inst)
end
local function first(inst: any, name: string): any
	for _, child in kids(inst) do
		if class(child) == name then
			return child
		end
	end
	return nil
end

-- While a cache is set, positions are remembered: only for reading a screen that isn't changing (Layout.read).
local cache: { [any]: Box }? = nil

local function screenOf(inst: any): any
	return Instance.state[inst].world.universe.screen
end

local function layerBox(gui: any): Box
	local s = screenOf(gui)
	local full, notch = gui.IgnoreGuiInset, s.notch
	local insets = tostring(gui.ScreenInsets)
	if insets:find("None") then
		return { x = 0, y = 0, w = s.width, h = s.height, k = 1 }
	end
	local top = if full or insets:find("DeviceSafe") then 0 else s.topbar
	return { x = notch, y = top, w = s.width - 2 * notch, h = s.height - top - s.home, k = 1 }
end

local boxOf: (any) -> Box

local function limited(inst: any, w: number, h: number, k: number): (number, number)
	local limit = first(inst, "UISizeConstraint")
	if limit then
		w = math.clamp(w, limit.MinSize.X * k, math.max(limit.MinSize.X, limit.MaxSize.X) * k)
		h = math.clamp(h, limit.MinSize.Y * k, math.max(limit.MinSize.Y, limit.MaxSize.Y) * k)
	end
	local aspect = first(inst, "UIAspectRatioConstraint")
	if aspect then
		local r = aspect.AspectRatio
		if tostring(aspect.AspectType):find("ScaleWithParentSize") then
			if tostring(aspect.DominantAxis):find("Height") then
				w = h * r
			else
				h = w / r
			end
		elseif w / math.max(h, 0.001) > r then
			w = h * r
		else
			h = w / r
		end
	end
	return w, h
end

-- The space children are measured in.
local function inner(inst: any): Box
	local box = boxOf(inst)
	local x, y, w, h = box.x, box.y, box.w, box.h
	if inst:IsA("ScrollingFrame") then
		local canvas = inst.CanvasSize
		w = math.max(w, w * canvas.X.Scale + canvas.X.Offset * box.k)
		h = math.max(h, h * canvas.Y.Scale + canvas.Y.Offset * box.k)
		x -= inst.CanvasPosition.X
		y -= inst.CanvasPosition.Y
	end
	local pad = first(inst, "UIPadding")
	if pad then
		local function side(d: any, along: number): number
			return d.Scale * along + d.Offset * box.k
		end
		local l, r = side(pad.PaddingLeft, w), side(pad.PaddingRight, w)
		local t, b = side(pad.PaddingTop, h), side(pad.PaddingBottom, h)
		x, y, w, h = x + l, y + t, w - l - r, h - t - b
	end
	return { x = x, y = y, w = w, h = h, k = box.k }
end

local function plain(text: string): string
	return (text:gsub("<[^>]->", ""))
end

-- Rough width of a text, in shares of its size: narrow letters count less, capitals more.
local function widthOf(text: string): number
	local total = 0
	for _, code in utf8.codes(plain(text)) do
		local c = if code < 128 then string.char(code) else "n"
		total += if c:find("[%.,:;'!|ilIj]") then 0.26 elseif c == " " or code == 0xA0 then 0.24 elseif c:find("[mwMW]") then 0.8 elseif c:find("%u") then 0.6 else 0.5
	end
	return total
end
local function linesAt(text: string, size: number, width: number, wraps: boolean): (number, number)
	local lines, widest = 0, 0
	for line in (text .. "\n"):gmatch("(.-)\n") do
		local at = 0
		lines += 1
		if wraps then
			for word in line:gmatch("%S+") do
				local w = widthOf(word) * size
				if at > 0 and at + 0.24 * size + w > width then
					lines += 1
					at = w
				else
					at += (if at > 0 then 0.24 * size else 0) + w
				end
				widest = math.max(widest, at)
			end
		else
			widest = math.max(widest, widthOf(line) * size)
		end
	end
	return lines, widest
end

-- The size, in screen pixels, a text object is drawn at.
function Layout.textSize(inst: any): number
	local box = inner(inst)
	if not inst.TextScaled then
		return inst.TextSize * box.k
	end
	local cap = first(inst, "UITextSizeConstraint")
	local most, least = 100 * box.k, 1
	if cap then
		most, least = math.min(100, cap.MaxTextSize) * box.k, cap.MinTextSize * box.k
	end
	local size = math.min(most, box.h)
	while size > least do
		local lines, widest = linesAt(plain(inst.Text), size, box.w, true) -- scaled text always wraps between words
		if lines * size <= box.h + 0.01 and widest <= box.w + 0.01 then
			break
		end
		size -= 0.25
	end
	return math.max(size, least)
end

local function sizeIn(inst: any, area: Box): (number, number, number)
	local own = first(inst, "UIScale")
	local s = if own then own.Scale else 1
	local k = area.k * s
	local size = inst.Size
	local w, h = (area.w * size.X.Scale) * s + size.X.Offset * k, (area.h * size.Y.Scale) * s + size.Y.Offset * k
	w, h = limited(inst, w, h, k)
	local auto = tostring(inst.AutomaticSize)
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		if auto:find("Y") and not inst.TextScaled then
			local lines = linesAt(plain(inst.Text), inst.TextSize * k, w, inst.TextWrapped)
			h = math.max(h, lines * inst.TextSize * k)
		end
		if auto:find("X") and not inst.TextScaled then
			local _, widest = linesAt(plain(inst.Text), inst.TextSize * k, 1e9, false)
			w = math.max(w, widest)
		end
	elseif auto:find("Y") then
		local list = first(inst, "UIListLayout")
		if list then
			local total, shown = 0, 0
			for _, child in kids(inst) do
				if child:IsA("GuiObject") and child.Visible then
					local _, ch = sizeIn(child, { x = 0, y = 0, w = w, h = h, k = k })
					total += ch
					shown += 1
				end
			end
			h = math.max(h, total + math.max(0, shown - 1) * list.Padding.Offset * k)
		end
	end
	return w, h, k
end

local function ordered(parent: any, layout: any): { any }
	local list = {}
	for i, child in kids(parent) do
		if child:IsA("GuiObject") and child.Visible then
			table.insert(list, { o = child, i = i })
		end
	end
	local byName = tostring(layout.SortOrder):find("Name") ~= nil
	table.sort(list, function(a, b)
		local ka, kb = if byName then a.o.Name else a.o.LayoutOrder, if byName then b.o.Name else b.o.LayoutOrder
		if ka == kb then
			return a.i < b.i
		end
		return ka < kb
	end)
	local out = {}
	for i, e in list do
		out[i] = e.o
	end
	return out
end

local function start(align: string, room: number, used: number): number
	if align:find("Center") then
		return (room - used) / 2
	elseif align:find("Right") or align:find("Bottom") then
		return room - used
	end
	return 0
end

local function inList(inst: any, layout: any, area: Box): Box
	local parent = Instance.state[inst].parent
	local flat = tostring(layout.FillDirection):find("Horizontal") ~= nil
	local gap = layout.Padding.Scale * (if flat then area.w else area.h) + layout.Padding.Offset * area.k
	if flat and layout.Wraps then -- rows from the top left, which is all the game uses
		local x, y, tallest = 0, 0, 0
		for _, child in ordered(parent, layout) do
			local cw, ch, ck = sizeIn(child, area)
			if x > 0 and x + cw > area.w + 0.01 then
				x, y, tallest = 0, y + tallest + gap, 0
			end
			if child == inst then
				return { x = area.x + x, y = area.y + y, w = cw, h = ch, k = ck }
			end
			x += cw + gap
			tallest = math.max(tallest, ch)
		end
	end
	local total, mine, w, h, k = -gap, 0, 0, 0, 1
	for _, child in ordered(parent, layout) do
		local cw, ch, ck = sizeIn(child, area)
		if child == inst then
			mine, w, h, k = total + gap, cw, ch, ck
		end
		total += gap + (if flat then cw else ch)
	end
	local ha, va = tostring(layout.HorizontalAlignment), tostring(layout.VerticalAlignment)
	return {
		x = area.x + (if flat then start(ha, area.w, total) + mine else start(ha, area.w, w)),
		y = area.y + (if flat then start(va, area.h, h) else start(va, area.h, total) + mine),
		w = w,
		h = h,
		k = k,
	}
end

local function inGrid(inst: any, layout: any, area: Box): Box
	local parent = Instance.state[inst].parent
	local cell, pad = layout.CellSize, layout.CellPadding
	local w, h = area.w * cell.X.Scale + cell.X.Offset * area.k, area.h * cell.Y.Scale + cell.Y.Offset * area.k
	w, h = limited(layout, w, h, area.k)
	local gx, gy = area.w * pad.X.Scale + pad.X.Offset * area.k, area.h * pad.Y.Scale + pad.Y.Offset * area.k
	local list = ordered(parent, layout)
	local across = math.max(1, math.floor((area.w + gx + 0.01) / (w + gx)))
	if layout.FillDirectionMaxCells > 0 then
		across = math.min(across, layout.FillDirectionMaxCells)
	end
	local at = (table.find(list, inst) or 1) - 1
	local left = start(tostring(layout.HorizontalAlignment), area.w, math.min(across, #list) * (w + gx) - gx)
	return { x = area.x + left + (at % across) * (w + gx), y = area.y + math.floor(at / across) * (h + gy), w = w, h = h, k = area.k }
end

function boxOf(inst: any): Box
	if cache and cache[inst] then
		return cache[inst]
	end
	local box: Box
	if inst:IsA("LayerCollector") then
		box = layerBox(inst)
	else
		local parent = Instance.state[inst].parent
		if not parent or not (parent:IsA("GuiObject") or parent:IsA("LayerCollector")) then
			local s = screenOf(inst)
			return { x = 0, y = 0, w = s.width, h = s.height, k = 1 }
		end
		local area = if parent:IsA("LayerCollector") then boxOf(parent) else inner(parent)
		local list, grid = first(parent, "UIListLayout"), first(parent, "UIGridLayout")
		if list then
			box = inList(inst, list, area)
		elseif grid then
			box = inGrid(inst, grid, area)
		else
			local w, h, k = sizeIn(inst, area)
			local at, anchor = inst.Position, inst.AnchorPoint
			box = {
				x = area.x + area.w * at.X.Scale + at.X.Offset * area.k - w * anchor.X,
				y = area.y + area.h * at.Y.Scale + at.Y.Offset * area.k - h * anchor.Y,
				w = w,
				h = h,
				k = k,
			}
		end
	end
	if cache then
		cache[inst] = box
	end
	return box
end
Layout.box = boxOf

function Layout.size(inst: any): any
	local b = boxOf(inst)
	return Vector2.new(b.w, b.h)
end
function Layout.position(inst: any): any
	local b = boxOf(inst)
	return Vector2.new(b.x, b.y)
end
function Layout.viewport(inst: any): any
	local s = screenOf(inst)
	return Vector2.new(s.width, s.height)
end

-- Everything drawn on a player's screen right now, back to front:
-- { o, name, path, x, y, w, h, clip = {x0, y0, x1, y1}, text (px size, only for objects that show text) }.
function Layout.read(playerGui: any): { any }
	cache = {}
	local out = {}
	local function walk(inst: any, clip: any, path: string)
		local list = {}
		for i, child in kids(inst) do
			if child:IsA("GuiObject") and child.Visible then
				table.insert(list, { o = child, z = child.ZIndex, i = i })
			end
		end
		table.sort(list, function(a, b)
			return if a.z == b.z then a.i < b.i else a.z < b.z
		end)
		for _, e in list do
			local o = e.o
			local b = boxOf(o)
			local here = path .. "." .. o.Name
			local entry: any = { o = o, name = o.Name, path = here, x = b.x, y = b.y, w = b.w, h = b.h, clip = clip }
			if (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox")) and o.TextTransparency < 0.95 then
				local text = plain(if o.Text == "" and o:IsA("TextBox") then o.PlaceholderText else o.Text)
				if text:find("%S") then
					entry.content = text
					entry.text = Layout.textSize(o)
				end
			end
			table.insert(out, entry)
			local inside = clip
			if o.ClipsDescendants or o:IsA("ScrollingFrame") then
				inside = { math.max(clip[1], b.x), math.max(clip[2], b.y), math.min(clip[3], b.x + b.w), math.min(clip[4], b.y + b.h) }
			end
			walk(o, inside, here)
		end
	end
	local layers = {}
	for i, gui in kids(playerGui) do
		if gui:IsA("ScreenGui") and gui.Enabled then
			table.insert(layers, { o = gui, z = gui.DisplayOrder, i = i })
		end
	end
	table.sort(layers, function(a, b)
		return if a.z == b.z then a.i < b.i else a.z < b.z
	end)
	local s = screenOf(playerGui)
	for _, layer in layers do
		walk(layer.o, { 0, 0, s.width, s.height }, layer.o.Name)
	end
	cache = nil
	return out
end

return Layout
