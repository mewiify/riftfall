--!strict
-- Placeholder winter look for the Frostfall Banner page, drawn in code until Earl or Astra make the final art:
-- falling snow, a ring of ice round the summon circle, a snowflake for the currency, and the page's colors.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local WinterTheme = {}

WinterTheme.colors = {
	core = Color3.fromRGB(22, 44, 78), -- night blue inside the summon circle
	ring = Color3.fromRGB(92, 148, 206), -- ice blue
	flake = Color3.fromRGB(214, 238, 255), -- pale ice
	lights = { Color3.fromRGB(240, 248, 255), Color3.fromRGB(176, 220, 250), Color3.fromRGB(206, 200, 250) },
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

-- A ring of ice and pale lights around the point (cx, cy).
function WinterTheme.ring(root: Instance, cx: number, cy: number, radius: number, z: number)
	local n = 28
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2
		local x, y = cx + math.cos(a) * radius, cy + math.sin(a) * radius
		dot(root, x, y, 34, WinterTheme.colors.ring, z)
		dot(root, x + math.cos(a) * 6, y + math.sin(a) * 6, 14, WinterTheme.colors.lights[(i - 1) % #WinterTheme.colors.lights + 1], z + 1)
	end
end

-- The event currency's icon: a snowflake on a night-blue coin (so it reads on the gold button too), s x s at (x, y).
function WinterTheme.money(parent: Instance, x: number, y: number, s: number, z: number)
	local cx, cy = x + s / 2, y + s / 2
	local color = WinterTheme.colors.flake
	dot(parent, cx, cy, s, WinterTheme.colors.core, z)
	s *= 0.82
	z += 1
	local function bar(px: number, py: number, long: number, turn: number)
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromOffset(px, py)
		b.Size = UDim2.fromOffset(s * 0.09, long)
		b.Rotation = turn
		b.BackgroundColor3 = color
		b.BorderSizePixel = 0
		b.ZIndex = z
		Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
		b.Parent = parent
	end
	for i = 0, 2 do
		bar(cx, cy, s * 0.9, i * 60)
	end
	for i = 0, 5 do -- two short twigs near the end of each arm
		local a = math.rad(i * 60)
		local out = Vector2.new(math.sin(a), -math.cos(a))
		local tip = Vector2.new(cx, cy) + out * s * 0.29
		for _, side in { -1, 1 } do
			local lean = a + side * math.rad(45)
			local twig = tip + Vector2.new(math.sin(lean), -math.cos(lean)) * s * 0.08
			bar(twig.X, twig.Y, s * 0.2, math.deg(lean))
		end
	end
	dot(parent, cx, cy, s * 0.2, Color3.new(1, 1, 1), z + 1)
end

return WinterTheme
