--!strict
-- New player start: Guard leans in from the bottom right and walks a new player through one short
-- battle, then points at their first 10-summon. The server runs the fight and says which step
-- it is on; this script draws Guard, the speech bubble and the spotlight. Pyre drops in on the
-- left partway through to offer her help.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local Config = require(Shared:WaitForChild("Progression"):WaitForChild("Config"))
local Featured = require(Shared:WaitForChild("Progression"):WaitForChild("Featured"))
local DialogueUI = require(script.Parent:WaitForChild("DialogueUI"))
local PlayerAvatarView = require(script.Parent:WaitForChild("PlayerAvatarView"))
local COLORS = UIKit.COLORS
local make = UIKit.make

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local gameGui = playerGui:WaitForChild("RiftfallGui") :: ScreenGui

-- look = the control to light up. tap = the player taps anywhere to go on.
-- Otherwise only the lit control works until it is used. open = the player fights freely.
-- who = the speaker, Guard unless it says Pyre or Player (the player's own avatar, on the left). face = Guard's expression.
-- next = the step a tap leads to, for steps after the fight (the server is not involved in those).
type Step = { text: string, look: string?, tap: boolean?, open: boolean?, move: string?, low: boolean?, who: string?, face: string?, next: string? }
local pyreOdds = 0
for _, odds in Config.RarityOdds do
	if odds.rarity == HeroData.Pyre.rarity then
		pyreOdds = odds.chance
	end
end
-- Guard's line after Pyre leaves. The odds are for her whole rarity, so it says so, and it adds when
-- the rotating banner features her right now (Featured.luau).
local function oddsLine(): string
	local rarity = HeroData.Pyre.rarity
	local line = string.format("Pyre is a %s hero. %s heroes come in %s%% of summons, so keep summoning to find her!", rarity, rarity, tostring(pyreOdds))
	if Featured.current(workspace:GetServerTimeNow())[rarity] == "Pyre" then
		line ..= " She's featured right now, so she's the most likely " .. rarity .. "."
	end
	return line
end
local STEPS: { [string]: Step } = {
	-- The player has just fallen into this fight (Earl, 2026-12-18). The "outsider" line is Earl's,
	-- "mess" is from the Chapter 1 script, the rest follow on from them.
	fallen = { text = "You shouldn't be here. Where'd you come from?", tap = true, face = "Hit" },
	reply = { text = "I... I don't know. There was a light, and then I was falling.", tap = true, who = "Player" },
	outsider = { text = "You definitely don't look like you're from around here.", tap = true },
	where = { text = "Where is here? Who are they? Why are they attacking?", tap = true, who = "Player" },
	mess = { text = "Hired swords. Someone's paying them to keep the Strays spreading, and they hit hard.", tap = true, face = "Hit" },
	easy = { text = "Easy. I've got you. Stand behind me.", tap = true, move = "Protect" },
	hello = { text = "I'm Guard. Let me show you how to fight.", tap = true, face = "Smile" },
	turns = { text = "This bar shows whose turn is next. The fastest go first.", look = "TurnOrder", tap = true },
	attack = { text = "It's my turn! Tap Attack to hit the enemy.", look = "AttackButton" },
	teams = { text = "Now for the best part: synergies! That's when heroes make each other stronger.", tap = true, face = "Smile" },
	sad = { text = "But our team doesn't have any synergies...", tap = true, face = "Blink" },
	pyre = { text = "Hi, I'm Pyre! Need a synergy? I can help!", tap = true, who = "Pyre", move = "Flare", face = "Cast" },
	offer = { text = "Stoker hits twice as hard when an enemy is on fire. And I love fire!", tap = true, who = "Pyre", face = "Smile" },
	join = { text = "Pyre joined the team!", face = "Smile" },
	flare = { text = "It's Pyre's turn! Tap Flare to Burn every enemy.", look = "Flare", face = "Smile" },
	combo = { text = "See that? Pyre's Burn made Stoker hit twice as hard. That's a synergy!", tap = true, face = "Smile" },
	synergy = { text = "Every hero has a passive. Pick heroes that help each other, and your team gets much stronger.", tap = true, face = "Smile" },
	detonate = { text = "Stoker added more Burn. Tap Detonate to set it all off at once and finish the last one!", look = "Detonate" },
	boom = { text = "Boom! Burn piles up, and Detonate sets it all off. We won!", tap = true, who = "Pyre", face = "Smile" },
	protect = { text = "I'm getting hurt. Tap my ability, Protect, to Shield whoever is weakest.", look = "Protect" },
	finish = { text = "The Shield takes part of each hit. Let's finish this!", open = true },
	pick = { text = "Your pick! Tap Attack or a ready ability.", open = true },
	-- Pyre is not given back for free; players are told she is a Legendary they can summon (D-149).
	-- She says goodbye herself, then Guard gives the odds (oddsLine) and points at Summon 10.
	legend = { text = string.format("Nice work! I have to go now. I'm a %s hero, so summon me to get me back!", HeroData.Pyre.rarity), tap = true, low = true, who = "Pyre", face = "Smile", next = "odds" },
	odds = { text = "", tap = true, low = true, face = "Smile", move = "Protect", next = "summon" },
	summon = { text = "You have enough gems for your first 10 heroes. Tap Summon 10.", look = "Pull10", low = true, face = "Smile" },
}

local gui = make("ScreenGui", { Name = "TutorialGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ClipToDeviceSafeArea = false, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
root.Parent = gui
-- The speakers, the bubble and Skip line up with the battle screen, which never stretches.
local stage = UIKit.stage(gui)
stage.ZIndex = 2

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

-- The speakers. They are sized by the screen's height, and the bottom of the screen cuts them off
-- at mid-thigh.
local GUIDE_SIZE = 0.85
local HIDDEN_Y = 1.6
local shownY = 0.8 -- the middle of a shown speaker; fitSpeakers changes it on an upright phone
local tall = false
type Chibi = { hero: string, x: number, home: number, flip: boolean, frame: Frame, copies: { [ImageLabel]: ImageLabel }, face: string?, actor: any, regions: any, shown: boolean }
local function chibi(hero: string, x: number, flip: boolean): Chibi
	local frame = make("Frame", {
		Name = hero,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, HIDDEN_Y),
		Size = UDim2.fromScale(GUIDE_SIZE, GUIDE_SIZE),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	frame.Parent = stage
	return { hero = hero, x = x, home = x, flip = flip, frame = frame, copies = {}, face = nil, actor = nil, regions = nil, shown = false }
end
-- The art faces right, so Guard is flipped to face the middle of the screen.
local guard = chibi("Guard", 0.85, true)
local pyre = chibi("Pyre", 0.16, false)
-- The player answers from the left as their own avatar.
local you = chibi("Player", 0.2, false)
local dialogue: any
local pointer = UIKit.label({Name="TargetPointer", AnchorPoint=Vector2.new(.5,1), Text="▼", TextColor3=COLORS.active, MaxText=34, ZIndex=8})
pointer.Parent = root

local step: Step? = nil
local stepName = ""
local shownAt = 0

-- The real actor plays just outside the screen, and the chibi's frame shows a copy of each of its
-- layers, flipped or with another face where needed.
local function load(who: Chibi)
	if who.actor then
		return
	end
	if who == you then
		-- The player's own avatar in 3D, head to toe, the one 3D thing in the game (Earl, 2026-12-18).
		-- It shows their 2D headshot until it loads, and keeps it on slow or low-end devices.
		-- About the height of the heroes' bodies, kept left so the arms never reach the speech box.
		-- A wide, see-through view that reaches the top and both sides of the screen, so nothing cuts the
		-- avatar but the bottom edge (Earl, 2026-12-18: "dont limit the space that the avatar takes up").
		-- Head to toe it fills the speaker's spot like Guard: head high, the screen cutting it at the legs.
		local holder = make("Frame", { Name = "Avatar", Position = UDim2.fromScale(-0.6, -1), Size = UDim2.fromScale(2.2, 2), BackgroundTransparency = 1, ZIndex = 3 })
		holder.Parent = who.frame
		local view = PlayerAvatarView.new(holder, { full = true, span = { top = 0.555, bottom = 1 } })
		view:play("land") -- dropping in through the Rift
		who.actor = {
			view = view,
			play = function(_name: string)
				view:play("talk")
			end,
		}
		return
	end
	-- HeroArt has each hero's current art (newer ShortlistArt replaces some old <Hero>Art modules).
	local art: any = (require(script.Parent:WaitForChild("HeroArt")) :: any)[who.hero]
	local source = make("Frame", { Name = "Source", Position = UDim2.fromScale(4, 0), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	source.Parent = who.frame
	who.actor = if art then art.actor(source, 1) else nil
	if not who.actor then -- the art could not load, so a plain circle stands in
		UIKit.token(HeroData[who.hero], { Size = UDim2.fromScale(0.5, 0.5) }).Parent = who.frame
		who.actor = { play = function() end }
		return
	end
	-- Face swaps come from a hand-made <Hero>Art module's Motion; newer art has none, so the face stays as drawn.
	local module = script.Parent:FindFirstChild(who.hero .. "Art")
	local motion = if module and require(module) == art then module:FindFirstChild("Motion") else nil
	who.regions = if motion then (require(motion) :: any).regions or {} else {}
	for _, layer in source:GetDescendants() do
		if layer:IsA("ImageLabel") then
			local copy = layer:Clone()
			copy.Parent = who.frame
			who.copies[layer] = copy
		end
	end
end
local function drawChibi(who: Chibi)
	for layer, copy in who.copies do
		local at, size, offset = layer.Position, layer.ImageRectSize, layer.ImageRectOffset
		local face = if who.face and layer.Name == "Head" then who.regions[who.face] else nil
		if face then
			offset, size = Vector2.new(face[1], face[2]), Vector2.new(face[3], face[4])
		end
		copy.Visible = layer.Visible
		copy.Size = layer.Size
		if who.flip then
			copy.Position = UDim2.fromScale(1 - at.X.Scale, at.Y.Scale)
			copy.Rotation = -layer.Rotation
			-- A negative width draws the picture back to front.
			copy.ImageRectOffset = Vector2.new(offset.X + size.X, offset.Y)
			copy.ImageRectSize = Vector2.new(-size.X, size.Y)
		else
			copy.Position = at
			copy.Rotation = layer.Rotation
			copy.ImageRectOffset = offset
			copy.ImageRectSize = size
		end
	end
end

-- Pops a chibi up from below the screen, or drops it back down.
local function setShown(who: Chibi, shown: boolean)
	if who.shown == shown then
		return
	end
	who.shown = shown
	if shown then
		load(who)
	end
	local info = if shown then TweenInfo.new(0.45, Enum.EasingStyle.Back) else TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(who.frame, info, { Position = UDim2.fromScale(who.x, if shown then shownY else HIDDEN_Y) }):Play()
end

-- An upright phone has no room beside the speech box, so there the box spans the width and the
-- speakers stand on top of it, smaller (Earl, 2026-12-18: nothing may overlap).
local TALL = 1.2
local BOX_TALL = { x = 0.92, y = 0.16, top = 0.72 }
-- Where the speech box goes for the current step. Returns true when it moved up out of the way.
local function placeBox(): boolean
	local now = step
	if not now or not dialogue then
		return false
	end
	local guided = now.look ~= nil or now.open == true
	local up = tall and (guided or now.low == true)
	-- A line to read (not a move to make, not the summon tab) slides the team bar away, so the box
	-- has the bottom of the screen to itself (Earl, 2026-12-18: the box over the team bar looked janky).
	gameGui:SetAttribute("TutorialTalk", not guided and now.low ~= true)
	if tall then
		dialogue.place({ x = BOX_TALL.x, y = BOX_TALL.y, top = if up then 0.31 else BOX_TALL.top })
	elseif now.low and guided then
		-- The first summon: above the hub's Summon 10 button, which sits at the bottom.
		dialogue.place({ left = 0.655, x = 0.335, y = 0.19, top = 0.57 })
	elseif guided then
		-- Bottom right, where Auto and Speed sit outside the tutorial: clear of the units and the team bar.
		dialogue.place({ left = 0.655, x = 0.335, y = 0.19, top = 0.79 })
	elseif now.low then
		dialogue.place(nil)
	else
		-- Low enough that the name tag stays under the units' badges, beside the speaker.
		local who = if now.who == "Pyre" or now.who == "Player" then "left" else "right"
		local riftbreak = stepName == "pyre"
		local width = if riftbreak then 0.644 else 0.683
		local left = if who == "left" then (if riftbreak then 0.31 else 0.262) else (if riftbreak then 0.047 else 0.054)
		dialogue.place({ left = left, x = width, y = 0.2, top = 0.78 })
	end
	return up
end

local function fitSpeakers()
	-- The screen, not the stage: a hidden ScreenGui does not update its frames' sizes.
	local size = workspace.CurrentCamera.ViewportSize
	if size.Y <= 0 then
		return
	end
	tall = size.X / size.Y < TALL
	local scale = if tall then math.min(size.X * 0.6, size.Y * 0.42) / size.Y else GUIDE_SIZE
	shownY = if tall then BOX_TALL.top - BOX_TALL.y * 0.18 - 4 / size.Y - scale / 2 else 0.8
	for _, who in { guard, pyre, you } do
		who.x = if tall then (if who == guard then 0.7 else 0.3) else who.home
		who.frame.Size = UDim2.fromScale(scale, scale)
		if who.shown then
			who.frame.Position = UDim2.fromScale(who.x, shownY)
		end
	end
	if step and gui.Enabled then
		-- Turned the phone mid-line: put the box back in the right place now.
		local wasTall = (dialogue and dialogue.box) ~= nil
		placeBox()
		if wasTall ~= tall then
			dialogue.reshow()
		end
	end
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitSpeakers)
fitSpeakers()

local function close()
	step = nil
	stepName = ""
	dialogue.clear()
	gui.Enabled = false
	for _, who in { guard, pyre, you } do
		who.shown = false
		who.copies = {}
		if who.actor and who.actor.view then
			who.actor.view:destroy()
		end
		who.actor = nil
		who.frame:ClearAllChildren()
		who.frame.Position = UDim2.fromScale(who.x, HIDDEN_Y)
	end
	gameGui:SetAttribute("Tutorial", false) -- gives Auto and Speed their corner back
	gameGui:SetAttribute("TutorialTalk", false)
end

local function show(name: string)
	local new = STEPS[name]
	if not new then
		return
	end
	step = new
	stepName = name
	shownAt = os.clock()
	gui.Enabled = true
	fitSpeakers()
	local talking = if new.who == "Pyre" then pyre elseif new.who == "Player" then you else guard
	local compact = new.look ~= nil or new.open == true
	-- On an upright phone a guided move or the summon tab needs the bottom of the screen, so the box
	-- moves up and the speakers stay off screen; its name tag still says who is talking.
	local up = placeBox()
	local kind = if compact then "FieldGuide" elseif name == "pyre" then "Riftbreak" else "Moonfall"
	local lesson = if new.low then "First summon" elseif compact then "Your move" else "First battle"
	if name == "turns" then lesson = "Turn order" end
	dialogue.show({
		name = if talking == you then Players.LocalPlayer.DisplayName else talking.hero,
		who = talking.hero, text = if name == "odds" then oddsLine() else new.text, left = talking ~= guard,
		tap = new.tap, look = new.look, kind = kind, low = new.low,
		chapter = "TUTORIAL", heading = lesson,
	})
	-- Keep the input area clear on guided moves. The compact card owns its portrait.
	setShown(guard, not up and not compact and talking == guard)
	setShown(pyre, not up and talking == pyre)
	setShown(you, not up and talking == you)
	talking.face = new.face
	if talking == you then
		guard.face = nil
	elseif talking == pyre then
		guard.face = "Smile" -- glad to see her
	end
	if new.move and talking.actor then
		talking.actor.play(new.move)
	elseif talking == you and you.actor then
		you.actor.play("talk")
	end
end

-- The control may not exist yet or may be hidden, so look for it every frame.
local lookCache: GuiObject? = nil
local function findLook(name: string): GuiObject?
	if not lookCache or lookCache.Name ~= name or not lookCache:IsDescendantOf(playerGui) then
		lookCache = playerGui:FindFirstChild(name, true) :: GuiObject?
	end
	local target = lookCache
	local node: Instance? = target
	while node and node ~= playerGui do
		if (node:IsA("GuiObject") and not node.Visible) or (node:IsA("ScreenGui") and not node.Enabled) then
			target = nil
			break
		end
		node = node.Parent
	end
	-- Pull10 is the styled hub's Summon 10 button, SummonTen the backup panel's.
	return target or (if name == "Pull10" then findLook("SummonTen") else nil)
end

local function place(object: GuiObject, x0: number, y0: number, x1: number, y1: number)
	object.Position = UDim2.fromOffset(x0, y0)
	object.Size = UDim2.fromOffset(math.max(0, x1 - x0), math.max(0, y1 - y0))
end

local lastSummon: GuiObject? = nil -- the Summon 10 button that ends the tutorial; the hub makes a new one on each redraw
RunService.PreRender:Connect(function()
	local now = step
	if not now then
		return
	end
	drawChibi(guard)
	drawChibi(pyre)
	local w, h = root.AbsoluteSize.X, root.AbsoluteSize.Y
	local x0, y0, x1, y1 = 0, 0, 0, 0
	local target = if now.look then findLook(now.look) else nil
	if stepName == "summon" and target and target ~= lastSummon then
		lastSummon = target
		local button = target :: TextButton
		button.Activated:Once(function()
			task.defer(close) -- after the hub has read that this is the guided summon
		end)
	end
	if target then
		local at = target.AbsolutePosition - root.AbsolutePosition
		local pad = h * 0.008
		x0, y0 = at.X - pad, at.Y - pad
		x1, y1 = at.X + target.AbsoluteSize.X + pad, at.Y + target.AbsoluteSize.Y + pad
	elseif now.open then
		-- The battlefield and the fight's controls work.
		local left = stage.AbsolutePosition.X - root.AbsolutePosition.X
		x0, y0, x1, y1 = left, h * 0.1, left + stage.AbsoluteSize.X * 0.69, h
	end
	x0, y0, x1, y1 = math.round(x0), math.round(y0), math.round(x1), math.round(y1)
	local over = math.round(w * 0.2) -- reaches past the notch on phones
	place(covers[1], -over, -over, w + over, y0)
	place(covers[2], -over, y1, w + over, h + over)
	place(covers[3], -over, y0, x0, y1)
	place(covers[4], x1, y0, w + over, y1)
	for _, cover in covers do
		cover.BackgroundTransparency = if now.look then 0.57 elseif now.tap then 0.83 else 1
	end
	place(lens, x0, y0, x1, y1)
	lens.Visible = now.tap == true
	place(glow, x0, y0, x1, y1)
	glow.Visible = target ~= nil
	local stroke = glow:FindFirstChild("Outline") :: UIStroke
	local phase = math.sin(os.clock() * 5)
	stroke.Transparency = 0.18 + 0.17 * phase
	pointer.Visible = target ~= nil
	if target then
		local below = y0 < h * .35
		pointer.Rotation = if below then 180 else 0
		pointer.Size = UDim2.fromOffset(h * .057, h * .045)
		local gap = h * (.005 + .004 * phase)
		local y = if below then y1 + gap + h * .045 else y0 - gap
		pointer.Position = UDim2.fromOffset((x0 + x1) / 2, y)
	end
end)

local function goOn()
	-- A tap right as the words change was meant for something else, so it does not skip them.
	if not dialogue.modal and step and step.tap and os.clock() - shownAt > 0.6 then
		if step.next then
			show(step.next)
			return
		end
		battleAction:FireServer("guideNext", stepName)
	end
end
for _, cover in covers do
	cover.Activated:Connect(goOn)
end
lens.Activated:Connect(goOn)
-- Only the original covers and lens advance dialogue. The display card is passive.
dialogue = DialogueUI.new(stage, function()
	if stepName ~= "summon" and stepName ~= "legend" and stepName ~= "odds" then
		battleAction:FireServer("endBattle")
	end
	close()
end, true)

-- The player falls into the fight: a crack of light opens, the screen flashes white and clears.
local function fallIn()
	local fall = make("ScreenGui", { Name = "FallIn", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20, ScreenInsets = Enum.ScreenInsets.None })
	local white = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 })
	white.Parent = fall
	local crack = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.004, 0), BackgroundColor3 = Color3.fromRGB(255, 248, 225), BorderSizePixel = 0 }, { UIKit.corner(1) })
	crack.Parent = fall
	local dark = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 5, 20), BorderSizePixel = 0, ZIndex = 0 })
	dark.Parent = fall
	fall.Parent = playerGui
	TweenService:Create(crack, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(0.012, 1.1) }):Play()
	task.wait(0.4)
	TweenService:Create(crack, TweenInfo.new(0.15), { Size = UDim2.fromScale(1.2, 1.1) }):Play()
	task.wait(0.12)
	dark:Destroy()
	white.BackgroundTransparency = 0
	crack.Visible = false
	local clear = TweenService:Create(white, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	clear.Completed:Once(function()
		fall:Destroy()
	end)
	clear:Play()
end

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "start" and message.mode == "tutorial" then
		dialogue.clear()
		task.spawn(fallIn)
	elseif message.type == "guide" then
		show(message.step)
	elseif message.type == "end" and message.mode == "tutorial" then
		if message.result ~= "win" then
			close()
			return
		end
		step = nil
		gui.Enabled = false
		local started = os.clock()
		while gameGui:GetAttribute("Center") ~= "panel" and os.clock() - started < 8 do
			task.wait(0.1)
		end
		gui.DisplayOrder = 14 -- above the hub (12) and its veil (13)
		show("legend")
	end
end)

gui.Parent = playerGui
