--!strict
-- Placeholder winter look for the Christmas Banner page, drawn in code until Earl or Astra make the final art:
-- falling snow, a wreath of lights round the summon circle, a bell for the currency, and the page's colors.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local WinterTheme = {}

WinterTheme.colors = {
	core = Color3.fromRGB(22, 44, 78), -- night blue inside the summon circle
	wreath = Color3.fromRGB(38, 102, 62), -- pine green
	bell = Color3.fromRGB(240, 196, 84), -- gold
	lights = { Color3.fromRGB(226, 72, 72), Color3.fromRGB(246, 206, 86), Color3.fromRGB(110, 170, 240), Color3.fromRGB(240, 240, 255) },
}

local function dot(parent: Instance, x: number, y: number, size: number, color: Color3, z: number): Frame
	local d = Instance.new("Frame")
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromOffset(x, y)
	d.Size = UDim2.fromOffset(size, size)
	d.BackgroundColor3 = color
	d.BorderSizePixel = 0
	d.ZIndex = z
	Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
	d.Parent = parent
	return d
end

-- Snow falling over a w x h page. Still when the player asks for reduced motion.
function WinterTheme.snow(root: Instance, w: number, h: number, z: number, still: boolean?)
	local rng = Random.new(25)
	for _ = 1, 40 do
		local x, size = rng:NextNumber(0, w), rng:NextInteger(6, 14)
		local flake = dot(root, x, rng:NextNumber(0, h), size, Color3.new(1, 1, 1), z)
		flake.BackgroundTransparency = rng:NextNumber(0.25, 0.6)
		if not still and not GuiService.ReducedMotionEnabled then
			local fall = TweenService:Create(flake, TweenInfo.new(rng:NextNumber(9, 16), Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Position = UDim2.fromOffset(x + rng:NextNumber(-60, 60), h + 20) })
			flake.Position = UDim2.fromOffset(x, -20)
			flake.Destroying:Once(function()
				fall:Cancel()
			end)
			task.delay(rng:NextNumber(0, 12), function()
				if flake.Parent then
					fall:Play()
				end
			end)
		end
	end
end

-- A ring of pine and colored lights around the point (cx, cy).
function WinterTheme.wreath(root: Instance, cx: number, cy: number, radius: number, z: number)
	local n = 28
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2
		local x, y = cx + math.cos(a) * radius, cy + math.sin(a) * radius
		dot(root, x, y, 34, WinterTheme.colors.wreath, z)
		dot(root, x + math.cos(a) * 6, y + math.sin(a) * 6, 14, WinterTheme.colors.lights[(i - 1) % #WinterTheme.colors.lights + 1], z + 1)
	end
end

-- The event currency's icon: a gold bell in an s x s square at (x, y).
function WinterTheme.bell(parent: Instance, x: number, y: number, s: number, z: number)
	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(x + s * 0.2, y + s * 0.12)
	body.Size = UDim2.fromOffset(s * 0.6, s * 0.66)
	body.BackgroundColor3 = WinterTheme.colors.bell
	body.BorderSizePixel = 0
	body.ZIndex = z
	local round = Instance.new("UICorner", body)
	round.CornerRadius = UDim.new(0.5, 0)
	body.Parent = parent
	local rim = Instance.new("Frame")
	rim.Position = UDim2.fromOffset(x + s * 0.1, y + s * 0.66)
	rim.Size = UDim2.fromOffset(s * 0.8, s * 0.14)
	rim.BackgroundColor3 = WinterTheme.colors.bell
	rim.BorderSizePixel = 0
	rim.ZIndex = z
	Instance.new("UICorner", rim).CornerRadius = UDim.new(0.5, 0)
	rim.Parent = parent
	dot(parent, x + s / 2, y + s * 0.86, s * 0.18, Color3.fromRGB(150, 110, 40), z + 1)
end

return WinterTheme
