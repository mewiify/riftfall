--!strict
-- Shared look and small GUI helpers for the client screens.

-- Copies of this module outside the game client may not have the pictures beside them.
local artModule = script.Parent:WaitForChild("InterfaceArt", 5)
local InterfaceArt = if artModule then require(artModule) :: any else nil

local CollectionService = game:GetService("CollectionService")
local UIKit = {}

-- Bright buttons and cards with thick dark outlines, over a dark violet base.
UIKit.COLORS = {
	bg = Color3.fromRGB(24, 17, 48),
	panel = Color3.fromRGB(51, 40, 98),
	panelLight = Color3.fromRGB(99, 82, 174),
	inset = Color3.fromRGB(34, 26, 68),
	outline = Color3.fromRGB(20, 12, 38),
	text = Color3.fromRGB(255, 255, 255),
	muted = Color3.fromRGB(196, 186, 232),
	hp = Color3.fromRGB(118, 222, 62),
	hpEnemy = Color3.fromRGB(240, 72, 84),
	ready = Color3.fromRGB(255, 200, 46),
	cooling = Color3.fromRGB(72, 64, 108),
	active = Color3.fromRGB(255, 226, 92),
	heal = Color3.fromRGB(128, 246, 120),
	damage = Color3.fromRGB(255, 255, 255),
	green = Color3.fromRGB(96, 194, 40),
	blue = Color3.fromRGB(46, 146, 240),
	red = Color3.fromRGB(226, 58, 66),
	purple = Color3.fromRGB(148, 66, 232),
	yellow = Color3.fromRGB(246, 172, 24),
	orange = Color3.fromRGB(238, 118, 36),
	pink = Color3.fromRGB(222, 58, 156),
}

UIKit.RARITY_COLORS = {
	Common = Color3.fromRGB(180, 180, 180),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 170, 40),
	Mythic = Color3.fromRGB(255, 80, 120),
}

UIKit.CLASS_COLORS = {
	DPS = Color3.fromRGB(226, 78, 66),
	Tank = Color3.fromRGB(62, 130, 226),
	Support = Color3.fromRGB(206, 146, 30),
	Healer = Color3.fromRGB(58, 160, 84),
}

-- The middle of the screen. The battlefield, hero cards and every tab share this exact spot,
-- and only one of them shows at a time, so they can never overlap.
UIKit.CENTER_POSITION = UDim2.fromScale(0.13, 0.165)
UIKit.CENTER_SIZE = UDim2.fromScale(0.74, 0.56)

function UIKit.make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	return inst
end

function UIKit.corner(radius: number?): UICorner
	return UIKit.make("UICorner", { CornerRadius = UDim.new(radius or 0.15, 0) })
end

-- Borders are drawn in pixels, so they get thinner on small screens.
-- The screen size is not known for the first moments after joining.
local camera = workspace.CurrentCamera
local waited = 0
while camera.ViewportSize.Y < 100 and waited < 3 do
	waited += task.wait()
end

function UIKit.px(size: number): number
	return size * math.clamp(workspace.CurrentCamera.ViewportSize.Y / 800, 0.5, 1)
end

-- Where a screen's controls go. Controls are placed as shares of the screen, so on an ultrawide
-- monitor they would stretch. The stage stays centered and never gets wider than 16:9 (a little
-- wider on phones), while the picture behind it still fills the whole screen.
local WIDEST, WIDEST_PHONE, PHONE_HEIGHT = 16 / 9, 2.2, 600
function UIKit.stage(parent: any): Frame
	local stage = UIKit.make("Frame", {
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	})
	local function fit()
		local size = parent.AbsoluteSize
		local widest = size.Y * (if size.Y < PHONE_HEIGHT then WIDEST_PHONE else WIDEST)
		stage.Size = UDim2.fromScale(if size.X > widest and widest > 0 then widest / size.X else 1, 1)
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	stage.Parent = parent
	return stage
end

-- The largest size a text may reach. It grows with the screen above 900 pixels tall, so text stays readable
-- on large monitors.
local function textSize(size: number): number
	return math.min(100, math.round(size * math.max(1, workspace.CurrentCamera.ViewportSize.Y / 900)))
end
function UIKit.textCap(size: number): UITextSizeConstraint
	local cap = UIKit.make("UITextSizeConstraint", { MaxTextSize = textSize(size) })
	cap:SetAttribute("Base", size)
	CollectionService:AddTag(cap, "TextCap")
	return cap
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	for _, cap in CollectionService:GetTagged("TextCap") do
		(cap :: UITextSizeConstraint).MaxTextSize = textSize(cap:GetAttribute("Base") :: number)
	end
end)

-- A dark border around a panel, card or bar.
function UIKit.outline(thickness: number?, color: Color3?): UIStroke
	return UIKit.make("UIStroke", {
		Name = "Outline",
		Color = color or UIKit.COLORS.outline,
		Thickness = UIKit.px(thickness or 3),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Lighter at the top, darker at the bottom.
function UIKit.shade(bottom: number?): UIGradient
	local b = bottom or 0.78
	return UIKit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(b, b, b)) })
end

function UIKit.icon(name: string, props: { [string]: any }?): GuiObject
	if InterfaceArt then
		return InterfaceArt.icon(name, props)
	end
	return UIKit.make("Frame", { Name = "Icon", BackgroundTransparency = 1 })
end

function UIKit.hasIcon(name: string): boolean
	return InterfaceArt ~= nil and InterfaceArt.hasIcon(name)
end

-- The Warden's active spell has a separate drawing from the Taunt debuff.
function UIKit.abilityKey(id: string): string
	return if id == "Taunt" then "TauntSkill" else id
end

-- Reuse one strip per open card. Keep the order of the accompanying skill text.
function UIKit.skillStrip(parent: GuiObject, def: any, position: UDim2, size: UDim2, depth: number)
	local prev = parent:FindFirstChild("SkillStrip")
	if prev then prev:Destroy() end
	if not def then return end
	local ids = { def.passive.id or "Passive" }
	for _, skill in def.abilities do
		table.insert(ids, UIKit.abilityKey(skill.id))
	end
	local strip = UIKit.make("Frame", { Name = "SkillStrip", BackgroundTransparency = 1,
		Position = position, Size = size, ZIndex = depth })
	strip.Parent = parent
	for i, key in ids do
		local used = if UIKit.hasIcon(key) then key elseif i == 1 then "Passive" else "Ability"
		UIKit.icon(used, { Size = UDim2.fromScale(0.24, 1), Position = UDim2.fromScale(0.5 + (i - 1 - #ids / 2) * 0.25, 0), ZIndex = depth }).Parent = strip
	end
end

function UIKit.battlefield(parent: Instance)
	if InterfaceArt then
		InterfaceArt.battlefield(parent)
	end
end

-- Outline = false turns the dark text outline off, for long text and dark text.
function UIKit.label(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		TextColor3 = UIKit.COLORS.text,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
	}
	for k, v in props do
		if k ~= "MaxText" and k ~= "Outline" then
			base[k] = v
		end
	end
	local maxText = props.MaxText or 22
	local result = UIKit.make("TextLabel", base, { UIKit.textCap(maxText) })
	if props.Outline ~= false then
		UIKit.make("UIStroke", {
			Name = "TextOutline",
			Color = UIKit.COLORS.outline,
			Thickness = UIKit.px(if maxText >= 20 then 2.2 else 1.6),
		}).Parent = result
	end
	return result
end

-- A raised button. Text, TextColor3 and BackgroundColor3 can be set on it as usual.
-- Icon = one of the InterfaceArt names. IconSide = "Top" (default), "Left" or "Only".
-- Continuous navigation panels shared by the hub and the battle screen.
function UIKit.ribbon(parent: Instance, name: string, at: UDim2, size: UDim2, count: number, horizontal: boolean, z: number): Frame
	local gold = Color3.fromHex("EFCE8B")
	local panel = UIKit.make("Frame", {
		Name = name, Position = at, Size = size, BorderSizePixel = 0,
		BackgroundColor3 = Color3.new(1,1,1), ZIndex = z, Active = false,
	}, {
		UIKit.corner(0.085),
		UIKit.make("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.fromHex("141E34"),Color3.fromHex("0A172E")),
			Transparency = NumberSequence.new(0.14, 0.21),
		}),
		UIKit.make("UIStroke", {
			Color = Color3.fromHex("D8C9A6"), Thickness = UIKit.px(1.35), Transparency = 0.45,
		}),
	})
	panel.Parent = parent
	local function mark(x: number, y: number, side: number)
		UIKit.make("Frame", {
			Name = "Diamond", AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(x,y),
			Size = UDim2.fromOffset(side,side), BackgroundColor3 = gold,
			BorderSizePixel = 0, Rotation = 45, ZIndex = 2,
		}).Parent = panel
	end
	for i=0,count do
		local fraction = i/count
		local x,y = if horizontal then fraction else 0.5, if horizontal then 0.5 else fraction
		if i>0 and i<count then
			UIKit.make("Frame", {
				Name = "Divider", AnchorPoint = Vector2.new(0.5,0.5),
				Position = UDim2.fromScale(x,y), BorderSizePixel = 0,
				Size = if horizontal then UDim2.new(0,1.5,0.63,0) else UDim2.new(0.63,0,0,1.5),
				BackgroundColor3 = gold, BackgroundTransparency = 0.5,
			}).Parent = panel
			mark(x,y,7)
		else
			mark(x,y,11)
		end
	end
	return panel
end

-- The small colored tag that says what a hero is for.
function UIKit.classTag(class: string, props: { [string]: any }): TextLabel
	props.Name = "Class"
	props.Text = class
	props.BackgroundTransparency = 0
	props.BackgroundColor3 = UIKit.CLASS_COLORS[class]
	props.MaxText = props.MaxText or 18
	local tag = UIKit.label(props)
	UIKit.corner(0.35).Parent = tag
	UIKit.make("UIPadding", { PaddingLeft = UDim.new(0.08, 0), PaddingRight = UDim.new(0.08, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.08, 0) }).Parent = tag
	return tag
end

local menuKeys: {[string]:boolean} = {Modes=true, Social=true, Units=true, Events=true, Campaign=true, Summon=true, Rewards=true}
function UIKit.button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = UIKit.COLORS.panelLight,
		TextColor3 = UIKit.COLORS.text,
		Font = Enum.Font.FredokaOne,
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}
	for k, v in props do
		if k ~= "MaxText" and k ~= "Icon" and k ~= "IconSide" and k ~= "TextWrapped" then
			base[k] = v
		end
	end
	-- The button itself is the darker lower edge. The face sits on it, a few pixels shorter.
	local b = UIKit.make("TextButton", base, {
		UIKit.corner(0.2),
		UIKit.outline(2.5),
		UIKit.make("UIGradient", { Color = ColorSequence.new(Color3.new(0.6, 0.6, 0.6)) }),
	})
	b.TextTransparency = 1 -- the caption below draws the text, so it can have its own outline
	local face = UIKit.make("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -math.ceil(UIKit.px(5))),
		BorderSizePixel = 0,
		ZIndex = 0,
	}, { UIKit.corner(0.2), UIKit.shade(0.86) })
	face.Parent = b

	local side = if props.Icon then props.IconSide or "Top" else nil
	local caption = UIKit.label({
		Name = "Caption",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = if side == "Top" then UDim2.fromScale(0.5, 0.79) elseif side == "Left" then UDim2.fromScale(0.63, 0.5) else UDim2.fromScale(0.5, 0.5),
		Size = if side == "Top" then UDim2.fromScale(0.94, 0.34) elseif side == "Left" then UDim2.fromScale(0.62, 0.74) else UDim2.fromScale(0.9, 0.8),
		Font = base.Font,
		TextWrapped = props.TextWrapped == true,
		MaxText = props.MaxText or 22,
		ZIndex = 3,
	})
	caption.Parent = b
	if props.Icon then
		UIKit.icon(props.Icon, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = if side == "Top" then UDim2.fromScale(0.5, 0.34) elseif side == "Left" then UDim2.fromScale(0.19, 0.5) else UDim2.fromScale(0.5, 0.5),
			Size = if side == "Top" then UDim2.fromScale(0.9, 0.62) elseif side == "Left" then UDim2.fromScale(0.3, 0.8) else UDim2.fromScale(0.8, 0.8),
			ZIndex = 2,
		}).Parent = b
	end

	local function sync()
		-- Scaled text wraps when it can, so keep one-line captions on one line.
		caption.Text = if props.TextWrapped then b.Text else (string.gsub(b.Text, " ", "\u{a0}"))
		caption.TextColor3 = b.TextColor3
		face.BackgroundColor3 = b.BackgroundColor3
		face.BackgroundTransparency = b.BackgroundTransparency
	end
	for _, name in { "Text", "TextColor3", "BackgroundColor3", "BackgroundTransparency" } do
		b:GetPropertyChangedSignal(name):Connect(sync)
	end
	sync()
	if side == "Top" and menuKeys[props.Icon] then
		b.BackgroundTransparency = 1
		b.AutoButtonColor = false
		face.Visible = false
		b.Outline.Enabled = false
		b.TextColor3 = Color3.fromHex("FFF3D8")
		caption.Font = Enum.Font.GothamMedium
		caption.Position = UDim2.fromScale(0.5, 0.81)
		caption.Size = UDim2.fromScale(0.93, 0.21)
		for _,child in caption:GetChildren() do
			if child:IsA("UIStroke") then child.Enabled = false end
		end
		b.MouseEnter:Connect(function() b.TextColor3 = Color3.fromHex("FFD488") end)
		b.MouseLeave:Connect(function() b.TextColor3 = Color3.fromHex("FFF3D8") end)
	end
	return b
end

-- The round stand-in for a hero or enemy whose art is not approved yet.
function UIKit.token(def: any, props: { [string]: any }?): Frame
	local disc = UIKit.make("Frame", {
		Name = "Token",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = def.color,
	}, { UIKit.corner(0.5), UIKit.outline(3), UIKit.shade(0.7), UIKit.make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	for k, v in props or {} do
		disc[k] = v
	end
	UIKit.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.6, 0.6),
		Text = string.sub(def.name, 1, 1),
		MaxText = 60,
		ZIndex = 2,
	}).Parent = disc
	return disc
end

return UIKit
