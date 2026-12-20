--!strict
-- A pencil-sketch stand-in for heroes that have no art yet: a soft chibi silhouette on
-- paper, tinted by rarity, with an "Art coming" tag. Drawn from GUI shapes only, so there
-- is nothing to upload. When a hero's real art lands (HeroArt / the sheets), screens stop
-- calling this for that hero by themselves.

local SketchCard = {}

local RARITY = {
	Common = Color3.fromRGB(180, 180, 180),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 170, 40),
	Mythic = Color3.fromRGB(255, 80, 120),
}
local PAPER = Color3.fromRGB(238, 230, 212)
local GRAPHITE = Color3.fromRGB(62, 60, 74)
local INK = Color3.fromRGB(16, 25, 51)

export type Options = {
	x: number?, y: number?, w: number, h: number, z: number?,
	tag: boolean?, -- show the "Art coming" tag (default true)
	paper: boolean?, -- draw the paper card behind the figure (default true)
	corner: number?, -- corner radius in pixels
}

function SketchCard.color(rarity: string): Color3
	return RARITY[rarity] or RARITY.Common
end

local function shape(parent: Instance, name: string, z: number, x: number, y: number, w: number, h: number, round: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(round, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

-- One body part: a soft graphite fill, a pencil outline, and a second offset outline
-- that makes it look drawn by hand.
local function part(fig: Frame, name: string, z: number, x: number, y: number, w: number, h: number, round: number, tone: Color3, line: number)
	local fill = shape(fig, name, z, x, y, w, h, round)
	fill.BackgroundColor3 = tone
	fill.BackgroundTransparency = 0.04
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 70
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.35) })
	gradient.Parent = fill
	local stroke = Instance.new("UIStroke")
	stroke.Color = GRAPHITE
	stroke.Thickness = line
	stroke.Transparency = 0.15
	stroke.Parent = fill
	local ghost = shape(fig, name .. "Line", z + 1, x + line * 1.5, y - line, w, h, round)
	ghost.BackgroundTransparency = 1
	local again = Instance.new("UIStroke")
	again.Color = GRAPHITE
	again.Thickness = math.max(1, line * 0.6)
	again.Transparency = 0.6
	again.Parent = ghost
end

-- Draws the sketch into parent, in a w x h box at (x, y). Returns the holder frame.
function SketchCard.draw(parent: Instance, rarity: string, o: Options): Frame
	local w, h, z = o.w, o.h, o.z or 1
	local tint = SketchCard.color(rarity)
	local holder = shape(parent, "Sketch", z, o.x or 0, o.y or 0, w, h)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	local corner = o.corner or math.floor(math.min(w, h) * 0.08)

	if o.paper ~= false then
		-- Inset by the border, so the holder's clipping never cuts the rounded edge.
		local edgeSize = math.max(2, math.floor(w * 0.025))
		local paper = shape(holder, "Paper", z, edgeSize, edgeSize, w - edgeSize * 2, h - edgeSize * 2)
		paper.BackgroundColor3 = PAPER:Lerp(tint, 0.08)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, corner)
		c.Parent = paper
		local grain = Instance.new("UIGradient")
		grain.Rotation = 90
		grain.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(214, 204, 184))
		grain.Parent = paper
		local edge = Instance.new("UIStroke")
		edge.Color = tint
		edge.Thickness = edgeSize
		edge.Parent = paper
		-- Faint ruled lines, like a page in a sketchbook (no rotation, so clipping holds).
		local gap = math.max(7, math.floor(h / 14))
		for i = 1, math.floor(h / gap) - 1 do
			local inset = w * (0.06 + 0.03 * (i % 3))
			local line = shape(paper, "Line" .. i, z, inset, i * gap, w - inset * 2, 1)
			line.BackgroundColor3 = GRAPHITE
			line.BackgroundTransparency = 0.9
		end
	end

	-- The figure keeps a chibi shape (big head, small body) and stays inside the box.
	local size = math.min(w * 0.82, h * 0.88 / 1.21)
	local top = (h - size * 1.21) / 2
	-- A soft rarity glow behind the figure.
	local glow = shape(holder, "Glow", z + 1, (w - size * 0.95) / 2, top + size * 0.05, size * 0.95, size * 0.95, 0.5)
	glow.BackgroundColor3 = tint
	glow.BackgroundTransparency = 0.55
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.9) })
	fade.Rotation = 90
	fade.Parent = glow
	local fig = shape(holder, "Figure", z + 1, (w - size) / 2, top, size, size * 1.25)
	fig.BackgroundTransparency = 1
	local line = math.max(1.5, size / 45)
	local tone = Color3.fromRGB(78, 74, 92):Lerp(tint, 0.4)
	local s = size
	-- Shadow on the ground.
	local floor = shape(fig, "Shadow", z + 1, s * 0.22, s * 1.13, s * 0.56, s * 0.08, 0.5)
	floor.BackgroundColor3 = GRAPHITE
	floor.BackgroundTransparency = 0.82
	part(fig, "LegL", z + 2, s * 0.34, s * 0.95, s * 0.13, s * 0.2, 0.4, tone, line)
	part(fig, "LegR", z + 2, s * 0.53, s * 0.95, s * 0.13, s * 0.2, 0.4, tone, line)
	part(fig, "ArmL", z + 2, s * 0.17, s * 0.66, s * 0.14, s * 0.28, 0.5, tone, line)
	part(fig, "ArmR", z + 2, s * 0.69, s * 0.66, s * 0.14, s * 0.28, 0.5, tone, line)
	part(fig, "Body", z + 4, s * 0.29, s * 0.6, s * 0.42, s * 0.42, 0.3, tone, line)
	part(fig, "Head", z + 6, s * 0.18, s * 0.02, s * 0.64, s * 0.62, 0.5, tone, line)
	-- A hair tuft and a question mark where the face will go.
	part(fig, "Tuft", z + 8, s * 0.44, -s * 0.04, s * 0.16, s * 0.14, 0.5, tone, line)
	local mark = Instance.new("TextLabel")
	mark.Name = "Unknown"
	mark.BackgroundTransparency = 1
	mark.ZIndex = z + 9
	mark.Position = UDim2.fromOffset(s * 0.18, s * 0.08)
	mark.Size = UDim2.fromOffset(s * 0.64, s * 0.52)
	mark.Font = Enum.Font.BuilderSansExtraBold
	mark.Text = "?"
	mark.TextScaled = true
	mark.TextColor3 = Color3.fromRGB(255, 248, 233)
	mark.TextTransparency = 0.25
	mark.Parent = fig

	if o.tag ~= false then
		local tw, th = math.max(48, w * 0.62), math.max(14, math.min(h * 0.09, w * 0.16))
		local tag = shape(holder, "ArtComing", z + 12, (w - tw) / 2, math.min(h - th - 2, top + size * 1.14), tw, th, 0.5)
		tag.BackgroundColor3 = INK
		tag.BackgroundTransparency = 0.12
		local ring = Instance.new("UIStroke")
		ring.Color = tint
		ring.Thickness = 1.5
		ring.Parent = tag
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.ZIndex = z + 13
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.BuilderSansBold
		text.Text = "Art coming"
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(255, 248, 233)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.18, 0)
		pad.PaddingBottom = UDim.new(0.18, 0)
		pad.Parent = text
		text.Parent = tag
	end
	return holder
end

return SketchCard
