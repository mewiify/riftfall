--!strict
-- Placeholder winter look for the Christmas Banner, drawn in code until Earl or Astra make the final art:
-- the banner's colors, a string of lights along its top, and falling snow.
local TweenService = game:GetService("TweenService")

local WinterTheme = {}

WinterTheme.colors = {
	banner = Color3.fromRGB(38, 74, 122), -- night blue
	frame = Color3.fromRGB(214, 176, 74), -- gold trim
	note = Color3.fromRGB(214, 236, 255),
	lights = { Color3.fromRGB(226, 72, 72), Color3.fromRGB(86, 188, 104), Color3.fromRGB(246, 206, 86), Color3.fromRGB(110, 170, 240) },
}

local function dot(parent: GuiObject, x: number, y: number, size: number, color: Color3, z: number): Frame
	local d = Instance.new("Frame")
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromScale(x, y)
	d.Size = UDim2.fromScale(size, size)
	d.SizeConstraint = Enum.SizeConstraint.RelativeYY
	d.BackgroundColor3 = color
	d.BorderSizePixel = 0
	d.ZIndex = z
	Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
	d.Parent = parent
	return d
end

-- Adds lights and snow to `frame`, under its other contents (z is the frame's own ZIndex).
function WinterTheme.decorate(frame: GuiObject, z: number)
	local snow = Instance.new("Frame")
	snow.Name = "Snow"
	snow.Size = UDim2.fromScale(1, 1)
	snow.BackgroundTransparency = 1
	snow.ClipsDescendants = true
	snow.ZIndex = z
	snow.Parent = frame
	local rng = Random.new(25)
	for _ = 1, 18 do
		local x, size = rng:NextNumber(0.03, 0.97), rng:NextNumber(0.012, 0.025)
		local flake = dot(snow, x, -0.05, size, Color3.new(1, 1, 1), z)
		flake.BackgroundTransparency = 0.35
		local fall = TweenService:Create(flake, TweenInfo.new(rng:NextNumber(7, 12), Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Position = UDim2.fromScale(x + rng:NextNumber(-0.05, 0.05), 1.05) })
		task.delay(rng:NextNumber(0, 8), function()
			fall:Play()
		end)
	end
	local n = 13
	for i = 1, n do
		local x = (i - 0.5) / n
		dot(frame, x, 0.012 + 0.018 * math.sin(i * 1.3) ^ 2, 0.035, WinterTheme.colors.lights[(i - 1) % #WinterTheme.colors.lights + 1], z + 4)
	end
end

return WinterTheme
