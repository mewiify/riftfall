--!strict
-- A hero's screen-darkening move (Riftwalker's wash): the dark covers the whole screen at any size and shape,
-- above the hub's frame and every button, and the hero using it stays lit above the dark with a halo (Gabr).
-- Each move calls Spotlight.begin, then wash every frame, then finish. Only the real battle screen gets it.
local Players = game:GetService("Players")

local Spotlight = {}

local gui: ScreenGui? = nil
local dark: Frame
local lit: Frame -- sits exactly over the battlefield; the hero's card and the move's layers move in here
local halo: Frame
local active = 0
local lifted: { [Instance]: { count: number, field: Instance } } = {}

local function build(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "RiftfallSpotlight"
	g.DisplayOrder = 14 -- above the hub (12) and its veil and notices (13); under story scenes and tips
	g.IgnoreGuiInset = true
	g.ClipToDeviceSafeArea = false
	g.ResetOnSpawn = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Enabled = false
	dark = Instance.new("Frame")
	dark.Name = "Dark"
	dark.BorderSizePixel = 0
	dark.Position = UDim2.fromOffset(-400, -400) -- past the safe area, so notches and bars are dark too
	dark.Size = UDim2.new(1, 800, 1, 800)
	dark.BackgroundTransparency = 1
	dark.ZIndex = 1
	dark.Parent = g
	lit = Instance.new("Frame")
	lit.Name = "Lit"
	lit.BackgroundTransparency = 1
	lit.ZIndex = 2
	lit.Parent = g
	halo = Instance.new("Frame")
	halo.Name = "Halo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.BackgroundColor3 = Color3.fromHex("FFE3A3")
	halo.BorderSizePixel = 0
	halo.ZIndex = -1
	halo.Visible = false
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = halo
	local glow = Instance.new("UIGradient")
	glow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 0.95) })
	glow.Parent = halo
	halo.Parent = lit
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	return g
end

-- The battle screen's field, shown in a fight: anything else (a practice fight, reduced effects) keeps its own wash.
function Spotlight.usable(field: GuiObject): boolean
	local battle = field:FindFirstAncestor("RiftfallGui")
	return battle ~= nil and field.Visible and field.Name ~= "HiddenEffects" and battle:GetAttribute("Center") == "battle"
end

export type Handle = { wash: (Color3, number) -> (), finish: () -> () }

-- source: the hero's body (a child of its card on the field). layers: the move's own frames, lifted with it.
function Spotlight.begin(field: GuiObject, source: GuiObject?, layers: { GuiObject }): Handle
	local g = build()
	local battle = field:FindFirstAncestor("RiftfallGui")
	active += 1
	local origin = g.AbsolutePosition
	lit.Position = UDim2.fromOffset(field.AbsolutePosition.X - origin.X, field.AbsolutePosition.Y - origin.Y)
	lit.Size = UDim2.fromOffset(field.AbsoluteSize.X, field.AbsoluteSize.Y)
	local parent = source and source.Parent
	local card = if parent and (parent.Parent == field or lifted[parent]) then parent else nil
	if card and source then
		local held = lifted[card]
		if held then
			held.count += 1
		else
			lifted[card] = { count = 1, field = field }
			card.Parent = lit
		end
		local size = math.max(source.AbsoluteSize.X, source.AbsoluteSize.Y) * 1.7
		local middle = source.AbsolutePosition + source.AbsoluteSize * 0.5 - field.AbsolutePosition
		halo.Position = UDim2.fromOffset(middle.X, middle.Y)
		halo.Size = UDim2.fromOffset(size, size)
	end
	for _, layer in layers do
		layer.Parent = lit
	end
	local done = false
	local handle = {}
	function handle.wash(color: Color3, transparency: number)
		if done then
			return
		end
		dark.BackgroundColor3 = color
		dark.BackgroundTransparency = transparency
		halo.Visible = card ~= nil and transparency < 1
		g.Enabled = battle == nil or (battle:GetAttribute("Center") ~= "panel" and battle:GetAttribute("Window") ~= true) -- menus and windows opened mid-move stay bright
	end
	function handle.finish()
		if done then
			return
		end
		done = true
		active -= 1
		local held = card and lifted[card]
		if card and held then
			held.count -= 1
			if held.count <= 0 then
				lifted[card] = nil
				if card.Parent == lit then
					card.Parent = if held.field.Parent then held.field else nil
				end
			end
		end
		if active <= 0 then
			active = 0
			dark.BackgroundTransparency = 1
			halo.Visible = false
			g.Enabled = false
		end
	end
	return handle
end

return Spotlight
