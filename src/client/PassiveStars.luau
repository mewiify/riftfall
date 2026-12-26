--!strict
-- The Passive window: a hero's passive at every star, 1 to 5, with the hero's own stars marked "Yours".
-- Tapping a star shows the passive's text at that star. Opened from the passive on the hero page (HubView) and
-- on the hero card on the Units page (TeamBuilder).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Effects = require(Shared:WaitForChild("Combat"):WaitForChild("Effects"))
local Evolutions = require(Shared.Combat:WaitForChild("Evolutions"))
local Config = require(Shared:WaitForChild("Progression"):WaitForChild("Config"))
local Keywords = require(script.Parent:WaitForChild("Keywords"))

local PassiveStars = {}

PassiveStars.HEIGHT = 680

local GOLD = "FFC968"
local ink = Color3.fromHex("100F29")
local navy = Color3.fromHex("2B3159")

-- The passive's text at that many stars, with the numbers that grow in gold.
local function describe(passive: any, stars: number): string
	local text = Effects.passiveText(passive, stars)
	local from = 1
	for _, number in Effects.starNumbers(passive, stars) do
		local first, last = string.find(text, number, from, true)
		if first and last then
			local gold = `<font color="#{GOLD}"><b>{number}</b></font>`
			text = string.sub(text, 1, first - 1) .. gold .. string.sub(text, last + 1)
			from = first + #gold
		end
	end
	return Keywords.explain(text)
end

-- Fills the window `p`. ui: HubView's drawing helpers. owned: the player's copy of the hero, or nil.
function PassiveStars.paint(p: Frame, ui: any, def: any, owned: any?)
	local mine: number? = owned and owned.stars
	-- An evolution only exists at max stars, so the stars before it show the plain passive.
	local function at(stars: number): any
		local path = if owned and owned.evo and stars == Config.MaxStars then def.id .. "." .. owned.evo else nil
		return Evolutions.def(def, path).passive
	end

	local body = ui.label(p, "", 40, 116, 696, 268, nil, true)
	body.Name = "PassiveText"
	body.Font = Enum.Font.BuilderSansMedium
	body.RichText, body.TextWrapped = true, true
	body.TextYAlignment = Enum.TextYAlignment.Top
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 32
	limit.Parent = body
	Keywords.attach(body)

	local rims: { UIStroke } = {}
	local function show(stars: number)
		body.Text = describe(at(stars), stars)
		for i, rim in rims do
			rim.Color = if i == stars then ui.colors.gold else ink
			rim.Thickness = if i == stars then 4 else 2
		end
	end

	local gap = 12
	local w = (696 - gap * (Config.MaxStars - 1)) / Config.MaxStars
	for stars = 1, Config.MaxStars do
		local b = ui.hit(p, "Star" .. stars, 40 + (stars - 1) * (w + gap), 396, w, 140, function()
			show(stars)
		end)
		b.BackgroundColor3, b.BackgroundTransparency = if stars == mine then navy else ink, 0.1
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 14)
		local rim = Instance.new("UIStroke")
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rim.Parent = b
		rims[stars] = rim
		for i = 1, stars do
			ui.picture(b, "Star", w / 2 + 23 * (i - 1 - stars / 2), 10, 23, 23, 8)
		end
		local numbers = Effects.starNumbers(at(stars), stars)
		local tall = if #numbers > 1 then 33 else 42
		for i, number in numbers do
			local y = if #numbers > 1 then 36 + (i - 1) * 34 else 46
			-- A bonus that only starts at 2 stars would read as a bare "0%" here.
			ui.label(b, if string.match(number, "^0%%?$") then "None yet" else number, 6, y, w - 12, tall, if stars == mine then ui.colors.gold else nil)
		end
		if stars == mine then
			ui.label(b, "Yours", 6, 108, w - 12, 26, ui.colors.gold)
		end
	end
	show(mine or 1)
end

return PassiveStars
