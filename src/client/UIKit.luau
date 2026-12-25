--!strict
-- Shared look and small GUI helpers for the client screens.

-- Copies of this module outside the game client may not have the pictures beside them.
local artModule = script.Parent:WaitForChild("InterfaceArt", 5)
local InterfaceArt = if artModule then require(artModule) :: any else nil

local CollectionService = game:GetService("CollectionService")
local UIKit = {}

-- Navy menu surfaces with ivory text. Keep combat and rarity indicators distinct.
UIKit.COLORS = {
	bg = Color3.fromHex("091124"),
	panel = Color3.fromHex("1C2B46"),
	panelLight = Color3.fromHex("344969"),
	inset = Color3.fromHex("101C35"),
	outline = Color3.fromHex("080F23"),
	text = Color3.fromHex("FFF6E5"),
	muted = Color3.fromHex("C8D7EB"),
	hp = Color3.fromRGB(118, 222, 62),
	hpEnemy = Color3.fromRGB(240, 72, 84),
	ready = Color3.fromRGB(255, 200, 46),
	cooling = Color3.fromHex("37445D"),
	active = Color3.fromHex("FFDB91"),
	heal = Color3.fromRGB(128, 246, 120),
	damage = Color3.fromRGB(255, 255, 255),
	green = Color3.fromHex("22776C"),
	blue = Color3.fromHex("355F90"),
	red = Color3.fromHex("994153"),
	purple = Color3.fromHex("66518E"),
	yellow = Color3.fromRGB(246, 172, 24),
	orange = Color3.fromHex("955936"),
	pink = Color3.fromHex("874872"),
}

-- The hub's rarity colours (HubView: mist, mint, lilac, gold, rose), used on every screen.
UIKit.RARITY_COLORS = {
	Common = Color3.fromHex("CEDDF4"),
	Rare = Color3.fromHex("92FFF1"),
	Epic = Color3.fromHex("E4B5FF"),
	Legendary = Color3.fromHex("FFDE93"),
	Mythic = Color3.fromHex("FFB1C1"),
}

-- The two window sizes (share of the 16:9 stage). Big: Shop, Codex, Rewards, News, Social.
-- Small: Settings, Welcome back, tips and other short notes.
UIKit.WINDOW_BIG = UDim2.fromScale(0.66, 0.76)
UIKit.WINDOW_SMALL = UDim2.fromScale(0.5, 0.6)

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

-- The two fonts of the launch plan page (Gabr: "use the same fonts that the roadmap uses"): its titles are
-- Cinzel bold, which Roblox doesn't have, so titles use Garamond bold, the closest serif; its body text is a
-- plain system sans, so body text uses Builder Sans (BuilderSans, BuilderSansMedium, BuilderSansBold).
UIKit.TITLE_FONT = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Bold)

function UIKit.make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "FontFace" then
			(inst :: any)[k] = v
		end
	end
	if props.FontFace then -- after Font, which would replace it
		(inst :: any).FontFace = props.FontFace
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
-- A phone-sized screen, where small text and buttons need more room.
function UIKit.isPhone(): boolean
	return workspace.CurrentCamera.ViewportSize.Y < PHONE_HEIGHT
end
-- The dark cover behind a window. It reaches past the safe area, so notches and bars are dark too.
function UIKit.dim(gui: ScreenGui, color: Color3, transparency: number): TextButton
	gui.ClipToDeviceSafeArea = false
	local cover = Instance.new("TextButton")
	cover.Name = "Shade"
	cover.Text = ""
	cover.AutoButtonColor = false
	cover.BorderSizePixel = 0
	cover.BackgroundColor3 = color
	cover.BackgroundTransparency = transparency
	cover.Position = UDim2.fromOffset(-200, -200)
	cover.Size = UDim2.new(1, 400, 1, 400)
	cover.Parent = gui
	return cover
end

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
-- on large monitors, and with the player's Text size setting (Normal, Large, Larger).
local settingsModule = script.Parent:WaitForChild("Settings", 5)
local Settings = if settingsModule then require(settingsModule) :: any else nil
function UIKit.textScale(): number
	return if Settings then Settings.textScale() else 1
end
local function textSize(size: number, shrunk: number?): number
	return math.min(100, math.round(size / (shrunk or 1) * UIKit.textScale() * math.max(1, workspace.CurrentCamera.ViewportSize.Y / 900)))
end
function UIKit.textCap(size: number): UITextSizeConstraint
	local cap = UIKit.make("UITextSizeConstraint", { MaxTextSize = textSize(size) })
	cap:SetAttribute("Base", size)
	CollectionService:AddTag(cap, "TextCap")
	return cap
end
local function refreshCaps()
	for _, cap in CollectionService:GetTagged("TextCap") do
		(cap :: UITextSizeConstraint).MaxTextSize = textSize(cap:GetAttribute("Base") :: number, cap:GetAttribute("Shrunk") :: number?)
	end
end
-- A panel drawn inside a shrunken canvas (the hub on a phone) has its text limits shrunk with it, which leaves tiny
-- text in roomy boxes. This raises the limits in it to what they would be outside. scale = the canvas's; 1 = off.
function UIKit.growCaps(panel: GuiObject, scale: number)
	local function fit(o: Instance)
		if o:IsA("UITextSizeConstraint") and o:GetAttribute("Base") then
			local now = panel:GetAttribute("TextShrunk") :: number?
			o:SetAttribute("Shrunk", now)
			o.MaxTextSize = textSize(o:GetAttribute("Base") :: number, now)
		end
	end
	local before = panel:GetAttribute("TextShrunk")
	local now = if scale < 1 then scale else nil
	if before == now then
		return
	end
	panel:SetAttribute("TextShrunk", now)
	for _, o in panel:GetDescendants() do
		fit(o)
	end
	if not panel:GetAttribute("TextWatched") then
		panel:SetAttribute("TextWatched", true)
		panel.DescendantAdded:Connect(function(o)
			if panel:GetAttribute("TextShrunk") then
				fit(o)
			end
		end)
	end
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshCaps)
if Settings then
	Settings.changed:Connect(function(key)
		if key == "textSize" then
			refreshCaps()
		end
	end)
end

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
		Font = Enum.Font.BuilderSansBold,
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
			Thickness = UIKit.px(if maxText >= 20 then 1.4 else 1), Transparency = 0.32,
		}).Parent = result
	end
	return result
end

-- A raised button. Text, TextColor3 and BackgroundColor3 can be set on it as usual.
-- Icon = one of the InterfaceArt names. IconSide = "Top" (default), "Left" or "Only".
-- The navy surface with a fine gold rim that the hub's sidebars use. Also the battle screen's hero bar.
function UIKit.plate(frame: GuiObject)
	frame.BackgroundColor3 = Color3.new(1,1,1)
	frame.BackgroundTransparency = 0
	UIKit.make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHex("141E34"),Color3.fromHex("0A172E")),
		Transparency = NumberSequence.new(0.14, 0.21),
	}).Parent = frame
	UIKit.make("UIStroke", {
		Color = Color3.fromHex("D8C9A6"), Thickness = UIKit.px(1.35), Transparency = 0.45,
	}).Parent = frame
end

-- Continuous navigation panels shared by the hub and the battle screen.
function UIKit.ribbon(parent: Instance, name: string, at: UDim2, size: UDim2, count: number, horizontal: boolean, z: number): Frame
	local gold = Color3.fromHex("EFCE8B")
	local panel = UIKit.make("Frame", {
		Name = name, Position = at, Size = size, BorderSizePixel = 0, ZIndex = z, Active = false,
	}, { UIKit.corner(0.085) :: Instance })
	UIKit.plate(panel)
	panel.Parent = parent
	local function mark(x: number, y: number, side: number)
		UIKit.make("Frame", {
			Name = "Diamond", AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(x,y),
			Size = UDim2.fromOffset(side,side), BackgroundColor3 = gold,
			BorderSizePixel = 0, Rotation = 45, ZIndex = 2,
		}).Parent = panel
	end
	local lines: { Frame } = {}
	-- Inside a scaled canvas (the hub) a fixed offset can shrink below one pixel and vanish, so the
	-- dividers are resized to a whole screen pixel whenever the ribbon changes size.
	local function fit()
		local length = if horizontal then panel.Size.Y else panel.Size.X
		local across = if horizontal then panel.AbsoluteSize.Y else panel.AbsoluteSize.X
		local scale = if length.Offset > 0 and across > 0 then across / (length.Offset + length.Scale * across) else 1
		local t = UIKit.hairline(scale)
		for _, d in lines do
			d.Size = if horizontal then UDim2.new(0,t,0.63,0) else UDim2.new(0.63,0,0,t)
		end
	end
	for i=0,count do
		local fraction = i/count
		local x,y = if horizontal then fraction else 0.5, if horizontal then 0.5 else fraction
		if i>0 and i<count then
			local d: Frame = UIKit.make("Frame", {
				Name = "Divider", AnchorPoint = Vector2.new(0.5,0.5),
				Position = UDim2.fromScale(x,y), BorderSizePixel = 0,
				BackgroundColor3 = gold, BackgroundTransparency = 0.5,
			})
			d.Parent = panel
			table.insert(lines, d)
			mark(x,y,7)
		else
			mark(x,y,11)
		end
	end
	fit()
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	return panel
end

-- A line's thickness in a frame drawn at `scale` (screen pixels per unit): one or two whole screen pixels.
function UIKit.hairline(scale: number): number
	local s = if scale > 0 then scale else 1
	return math.max(1, math.floor(UIKit.px(2))) / s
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
-- The same navy surfaces, fine rules, and gold glints as the navigation ribbons.
function UIKit.trim(o: GuiObject, color: Color3?, fade: number?): UIStroke
	local edge = o:FindFirstChildOfClass("UIStroke") or UIKit.outline(1.4)
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = color or Color3.fromHex("B6C7E4")
	edge.Thickness = UIKit.px(1.45)
	edge.Transparency = fade or 0.53
	edge.Parent = o
	return edge
end

function UIKit.rule(o: GuiObject, y: number, width: number?)
	local line = UIKit.make("Frame", {
		Name = "Rule", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5,0.5),
		Position = UDim2.fromScale(0.5,y), Size = UDim2.new(width or 0.94,0,0,UIKit.px(1.5)),
		BackgroundColor3 = UIKit.COLORS.active, BackgroundTransparency = 0.55, ZIndex = o.ZIndex+1,
	})
	line.Parent = o
	local d = UIKit.px(8)
	UIKit.make("Frame", {
		Name = "Diamond", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5,0.5),
		Position = UDim2.fromScale(0.5,0.5), Size = UDim2.fromOffset(d,d),
		Rotation = 45, BackgroundColor3 = UIKit.COLORS.active,
	}).Parent = line
end

function UIKit.panel(o: GuiObject)
	o.BorderSizePixel = 0
	o.BackgroundTransparency = 0
	o.BackgroundColor3 = Color3.new(1,1,1)
	local wash = o:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	wash.Rotation = 90
	wash.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("283658")),
		ColorSequenceKeypoint.new(0.32, Color3.fromHex("172641")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("0B152C")),
	})
	wash.Parent = o
	UIKit.trim(o, UIKit.COLORS.active, 0.23)
end

function UIKit.tab(b: TextButton, selected: boolean)
	b.BackgroundColor3 = if selected then Color3.fromHex("574938") else UIKit.COLORS.panel
	b.TextColor3 = if selected then UIKit.COLORS.active else UIKit.COLORS.muted
	UIKit.trim(b, if selected then UIKit.COLORS.active else UIKit.COLORS.muted, if selected then 0.05 else 0.78)
end

-- Follow the hub canvas instead of the physical screen on ultrawide displays.
-- In a fight the navigation lives on the 16:9 stage itself.
function UIKit.dock(b: TextButton, stage: Frame, dev: boolean)
	local parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	task.spawn(function()
		local hub = parent:WaitForChild("RiftfallHubView",30) :: ScreenGui?
		if not hub then return end
		local content = hub:WaitForChild("Content") :: Frame
		local function align()
			local size = stage.AbsoluteSize
			local canvas = content.AbsoluteSize
			if size.X < 1 or size.Y < 1 then return end
			if hub.Enabled and canvas.X > canvas.Y then
				local sx = canvas.X / 2080 -- the canvas is shorter than 1200 on phones, at the same scale both ways
				local sy = sx
				b.Position = UDim2.fromOffset((size.X-canvas.X)/2+31*sx,(size.Y-canvas.Y)/2+(if dev then 1001 else 882)*sy)
				b.Size = UDim2.fromOffset(170*sx,(if dev then 77 else 99)*sy)
			else
				b.Position = UDim2.fromScale(0.01,if dev then 0.792 else 0.674)
				b.Size = UDim2.fromScale(0.1,if dev then 0.067 else 0.095)
			end
		end
		hub:GetPropertyChangedSignal("Enabled"):Connect(align)
		stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(align)
		content:GetPropertyChangedSignal("AbsoluteSize"):Connect(align)
		align()
	end)
end

function UIKit.heading(o: GuiObject, key: string, title: string, height: number)
	UIKit.icon(key, {
		Position = UDim2.fromScale(0.025, height*0.12), Size = UDim2.fromScale(0.078, height*0.76), ZIndex = o.ZIndex+2,
	}).Parent = o
	UIKit.label({
		Name = "Title", Position = UDim2.fromScale(0.116,height*0.12), Size = UDim2.fromScale(0.36,height*0.76),
		FontFace = UIKit.TITLE_FONT, Text = title, TextColor3 = UIKit.COLORS.active, TextXAlignment = Enum.TextXAlignment.Left,
		MaxText = 34, Outline = false, ZIndex = o.ZIndex+2,
	}).Parent = o
	UIKit.rule(o,height)
end

function UIKit.button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = UIKit.COLORS.panelLight,
		TextColor3 = UIKit.COLORS.text,
		Font = Enum.Font.BuilderSansBold,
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
		UIKit.corner(0.14),
		UIKit.outline(1.4),
		UIKit.make("UIGradient", { Color = ColorSequence.new(Color3.new(0.6, 0.6, 0.6)) }),
	})
	b.TextTransparency = 1 -- the caption below draws the text, so it can have its own outline
	local face = UIKit.make("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -math.ceil(UIKit.px(3))),
		BorderSizePixel = 0,
		ZIndex = 0,
	}, { UIKit.corner(0.14), UIKit.shade(0.76) })
	face.Parent = b

	local side = if props.Icon then props.IconSide or "Top" else nil
	local caption = UIKit.label({
		Name = "Caption",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = if side == "Top" then UDim2.fromScale(0.5, 0.79) elseif side == "Left" then UDim2.fromScale(0.63, 0.5) else UDim2.fromScale(0.5, 0.5),
		Size = if side == "Top" then UDim2.fromScale(0.94, 0.34) elseif side == "Left" then UDim2.fromScale(0.62, 0.74) else UDim2.fromScale(0.9, 0.8),
		Font = base.Font,
		Outline = false,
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
		local primary = b.BackgroundColor3 == UIKit.COLORS.yellow
		caption.TextColor3 = if primary then UIKit.COLORS.bg else b.TextColor3
		face.BackgroundColor3 = if primary then UIKit.COLORS.active else b.BackgroundColor3
		face.BackgroundTransparency = b.BackgroundTransparency
	end
	for _, name in { "Text", "TextColor3", "BackgroundColor3", "BackgroundTransparency" } do
		b:GetPropertyChangedSignal(name):Connect(sync)
	end
	sync()
	UIKit.trim(b, UIKit.COLORS.active, 0.59)
	if side == "Top" and menuKeys[props.Icon] then
		b.BackgroundTransparency = 1
		b.AutoButtonColor = false
		face.Visible = false
		b.Outline.Enabled = false
		b.TextColor3 = Color3.fromHex("FFF3D8")
		caption.Font = Enum.Font.BuilderSansMedium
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

-- The one close button every window uses: the Close icon, in the window's top-right corner.
-- Windows close only with it (or their own Cancel), never by a tap outside.
function UIKit.closeButton(parent: GuiObject, onClose: () -> ()): TextButton
	local b = UIKit.make("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -UIKit.px(6), 0, UIKit.px(6)),
		Size = UDim2.fromScale(0.07, 0.07),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = parent.ZIndex + 5,
	}, { UIKit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }) :: Instance })
	-- Keep it a comfortable tap target on small screens.
	UIKit.make("UISizeConstraint", { MinSize = Vector2.new(36, 36) }).Parent = b
	UIKit.icon("Close", { Size = UDim2.fromScale(1, 1), ZIndex = b.ZIndex + 1 }).Parent = b
	b.Activated:Connect(onClose)
	b.Parent = parent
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
