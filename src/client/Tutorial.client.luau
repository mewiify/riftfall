--!strict
-- New player start: Guard leans in from the bottom right and walks a new player through one short
-- battle, then points at their first 10-summon. The server runs the fight and says which step
-- it is on; this script draws Guard, his speech bubble and the spotlight.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local guideModule = script.Parent:WaitForChild("GuardArt", 5)
local GuideArt: any = if guideModule then require(guideModule) else nil -- a plain circle stands in without it
local HeroData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("HeroData"))
local COLORS = UIKit.COLORS
local make = UIKit.make

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local gameGui = playerGui:WaitForChild("RiftfallGui") :: ScreenGui

-- look = the control to light up. tap = the player taps anywhere to go on.
-- Otherwise only the lit control works until it is used. open = the player fights freely.
type Step = { text: string, look: string?, tap: boolean?, open: boolean?, move: string?, low: boolean? }
local STEPS: { [string]: Step } = {
	hello = { text = "Hey, I'm Guard! Let me show you how to fight.", tap = true, move = "Protect" },
	turns = { text = "This bar shows whose turn is next. The fastest go first.", look = "TurnOrder", tap = true },
	attack = { text = "It's my turn! Tap Attack to hit the enemy.", look = "AttackButton" },
	flare = { text = "Meet Pyre! She's helping us for this fight. Tap Flare to Burn every enemy.", look = "Flare" },
	combo = { text = "See that? Pyre's Burn made Stoker hit twice as hard. That's a synergy!", tap = true },
	synergy = { text = "Every hero has a passive. Pick heroes that help each other, and your team gets much stronger.", tap = true },
	detonate = { text = "Stoker adds Burn too, so they help each other. Tap Detonate to turn it into one big hit!", look = "Detonate" },
	protect = { text = "I'm getting hurt. Tap my ability, Protect, to Shield whoever is weakest.", look = "Protect" },
	finish = { text = "The Shield takes part of each hit. Next time I can choose a move, you pick!", open = true },
	pick = { text = "Your pick! Tap Attack or a ready ability.", open = true },
	summon = { text = "Nice work! Pyre has to go now, but you can find heroes like her. Tap Summon 10.", look = "SummonTen", low = true, move = "Protect" },
}

local gui = make("ScreenGui", { Name = "TutorialGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ClipToDeviceSafeArea = false, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
root.Parent = gui

-- Four covers around the lit spot. They darken the rest of the screen and stop taps on it.
local covers: { TextButton } = {}
for i = 1, 4 do
	local cover = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = COLORS.bg, BorderSizePixel = 0 })
	cover.Parent = root
	covers[i] = cover
end
-- Over the lit spot itself, for steps where a tap anywhere goes on.
local lens = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1 })
lens.Parent = root
local glow = make("Frame", { BackgroundTransparency = 1, ZIndex = 2 }, { UIKit.corner(0.15), UIKit.outline(5, COLORS.active) })
glow.Parent = root

-- Guard and his bubble
-- He is sized by the screen's height, and the bottom of the screen cuts him off at mid-thigh.
local GUIDE_SIZE = 0.85
local standing = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.85, 0.8),
	Size = UDim2.fromScale(GUIDE_SIZE, GUIDE_SIZE),
	SizeConstraint = Enum.SizeConstraint.RelativeYY,
	BackgroundTransparency = 1,
	ZIndex = 3,
})
standing.Parent = root
local bubble = make("Frame", { Size = UDim2.fromScale(0.34, 0.13), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4 }, { UIKit.corner(0.2), UIKit.outline(3) })
bubble.Parent = root
local line = UIKit.label({ Position = UDim2.fromScale(0.04, 0.08), Size = UDim2.fromScale(0.92, 0.62), Text = "", TextColor3 = COLORS.outline, Outline = false, TextWrapped = true, MaxText = 28, ZIndex = 5 })
line.Parent = bubble
local hint = UIKit.label({ Position = UDim2.fromScale(0.04, 0.72), Size = UDim2.fromScale(0.92, 0.22), Text = "Tap to go on", TextColor3 = COLORS.purple, Outline = false, MaxText = 18, ZIndex = 5 })
hint.Parent = bubble
local skip = UIKit.button({ Position = UDim2.fromScale(0.5475, 0.905), Size = UDim2.fromScale(0.085, 0.07), Text = "Skip", ZIndex = 4 })
skip.Parent = root

local step: Step? = nil
local stepName = ""
local shownAt = 0
local guide: any = nil

-- The art faces right, but the guide has to face the middle of the screen. The real actor plays
-- just outside the screen, and `standing` shows a mirrored copy of each of its layers.
local mirrored: { [ImageLabel]: ImageLabel } = {}
local function mirroredActor(): any
	local source = make("Frame", { Name = "Source", Position = UDim2.fromScale(4, 0), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	source.Parent = standing
	local actor = GuideArt.actor(source, 1)
	mirrored = {}
	for _, layer in source:GetDescendants() do
		if layer:IsA("ImageLabel") then
			local copy = layer:Clone()
			copy.Parent = standing
			mirrored[layer] = copy
		end
	end
	return actor
end
local function mirrorLayers()
	for layer, copy in mirrored do
		local at, size, offset = layer.Position, layer.ImageRectSize, layer.ImageRectOffset
		copy.Visible = layer.Visible
		copy.Position = UDim2.fromScale(1 - at.X.Scale, at.Y.Scale)
		copy.Size = layer.Size
		copy.Rotation = -layer.Rotation
		-- A negative width draws the picture back to front.
		copy.ImageRectOffset = Vector2.new(offset.X + size.X, offset.Y)
		copy.ImageRectSize = Vector2.new(-size.X, size.Y)
	end
end

local function close()
	step = nil
	stepName = ""
	gui.Enabled = false
	mirrored = {}
	standing:ClearAllChildren()
	guide = nil
	gameGui:SetAttribute("Tutorial", false) -- gives Auto and Speed their corner back
end

local function show(name: string)
	local new = STEPS[name]
	if not new then
		return
	end
	if not guide then
		guide = if GuideArt then mirroredActor() else nil
		if not guide then -- the art could not load
			UIKit.token(HeroData.Guard, { Size = UDim2.fromScale(0.5, 0.5) }).Parent = standing
			guide = { play = function() end }
		end
	end
	step = new
	stepName = name
	shownAt = os.clock()
	line.Text = new.text
	line.Size = UDim2.fromScale(0.92, if new.tap then 0.62 else 0.84)
	hint.Visible = new.tap == true
	-- Above the hero bar during a fight; under the open tab at the end.
	bubble.Position = if new.low then UDim2.fromScale(0.345, 0.745) else UDim2.fromScale(0.345, 0.65)
	gui.Enabled = true
	if new.move then
		guide.play(new.move)
	end
end

-- The control may not exist yet or may be hidden, so look for it every frame.
local lookCache: GuiObject? = nil
local function findLook(name: string): GuiObject?
	if not lookCache or lookCache.Name ~= name or not lookCache:IsDescendantOf(playerGui) then
		lookCache = playerGui:FindFirstChild(name, true) :: GuiObject?
	end
	return if lookCache and lookCache.Visible then lookCache else nil
end

local function place(object: GuiObject, x0: number, y0: number, x1: number, y1: number)
	object.Position = UDim2.fromOffset(x0, y0)
	object.Size = UDim2.fromOffset(math.max(0, x1 - x0), math.max(0, y1 - y0))
end

RunService.PreRender:Connect(function()
	local now = step
	if not now then
		return
	end
	mirrorLayers()
	local w, h = root.AbsoluteSize.X, root.AbsoluteSize.Y
	local x0, y0, x1, y1 = 0, 0, 0, 0
	local target = if now.look then findLook(now.look) else nil
	if target then
		local at = target.AbsolutePosition - root.AbsolutePosition
		local pad = h * 0.008
		x0, y0 = at.X - pad, at.Y - pad
		x1, y1 = at.X + target.AbsoluteSize.X + pad, at.Y + target.AbsoluteSize.Y + pad
	elseif now.open then
		-- The battlefield and the fight's controls work.
		x0, y0, x1, y1 = 0, h * 0.1, w * 0.69, h
	end
	x0, y0, x1, y1 = math.round(x0), math.round(y0), math.round(x1), math.round(y1)
	local over = math.round(w * 0.2) -- reaches past the notch on phones
	place(covers[1], -over, -over, w + over, y0)
	place(covers[2], -over, y1, w + over, h + over)
	place(covers[3], -over, y0, x0, y1)
	place(covers[4], x1, y0, w + over, y1)
	for _, cover in covers do
		cover.BackgroundTransparency = if now.look then 0.45 else 1
	end
	place(lens, x0, y0, x1, y1)
	lens.Visible = now.tap == true
	place(glow, x0, y0, x1, y1)
	glow.Visible = target ~= nil
	local stroke = glow:FindFirstChild("Outline") :: UIStroke
	stroke.Transparency = 0.25 + 0.25 * math.sin(os.clock() * 5)
end)

local function goOn()
	-- A tap right as the words change was meant for something else, so it does not skip them.
	if step and step.tap and os.clock() - shownAt > 0.6 then
		battleAction:FireServer("guideNext", stepName)
	end
end
for _, cover in covers do
	cover.Activated:Connect(goOn)
end
lens.Activated:Connect(goOn)
bubble.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		goOn()
	end
end)

skip.Activated:Connect(function()
	if stepName ~= "summon" then
		battleAction:FireServer("endBattle")
	end
	close()
end)

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "guide" then
		show(message.step)
	elseif message.type == "end" and message.mode == "tutorial" then
		if message.result ~= "win" then
			close()
			return
		end
		step = nil
		gui.Enabled = false
		local button = playerGui:FindFirstChild("SummonTen", true)
		local started = os.clock()
		while gameGui:GetAttribute("Center") ~= "panel" and os.clock() - started < 8 do
			task.wait(0.1)
		end
		if not button then
			close()
			return
		end
		(button :: TextButton).Activated:Once(close)
		show("summon")
	end
end)

gui.Parent = playerGui
