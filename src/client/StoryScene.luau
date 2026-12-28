--!strict
-- Plays a story scene (shared/Progression/Story) over the whole screen. Heroes stand on the left as
-- the same big chibis the tutorial uses, everyone else on the right. A hero or character without
-- art is a lettered circle. Tap to go on, or Skip.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local DialogueUI = require(script.Parent:WaitForChild("DialogueUI"))
local Fields = require(script.Parent:WaitForChild("Battlefields"))
local Sound = require(script.Parent:WaitForChild("Sound"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local Story = require(Shared:WaitForChild("Progression"):WaitForChild("Story"))
local COLORS = UIKit.COLORS
local make = UIKit.make

-- Stand-ins until these characters have art.
local OTHERS: { [string]: { name: string, color: Color3 } } = {
	Morrow = { name = "Morrow", color = Color3.fromRGB(138, 92, 190) },
	["The Memory"] = { name = "Memory", color = Color3.fromRGB(140, 146, 160) },
	["The boy"] = { name = "Boy", color = Color3.fromRGB(226, 180, 84) },
}
-- "Church Bell Single Hits", free on the Creator Store from Pro Sound Effects.
local BELL_SOUND = "rbxassetid://9113804171"
local HIDDEN_Y = 1.6
-- Where the speech box and the speakers go. They never cover each other (Earl, 2026-12-18): on a wide
-- screen the speakers stand beside the box, on a tall one above it. fit() fills this in for the screen.
local Layout = {
	left = 0.145, -- speakers' middles, as a share of the stage's width
	right = 0.855,
	y = 0.8, -- middle of a shown speaker, as a share of the stage's height
	size = 300, -- speakers are square, in pixels
	box = { x = 0.42, y = 0.2, top = 0.66 }, -- the speech box: width, height and top, as shares of the stage
}
local TALL = 1.2 -- screens narrower than this, width to height, put the speakers above the box
local function fit(width: number, height: number)
	if width <= 0 or height <= 0 then
		return
	end
	if width / height < TALL then
		Layout.box = { x = 0.92, y = 0.16, top = 0.7 }
		Layout.left, Layout.right = 0.27, 0.73
		Layout.size = math.min(width * 0.6, height * 0.55)
		-- Standing on the top of the box, clear of the name tag that sticks up out of it.
		Layout.y = (Layout.box.top * height - Layout.box.y * height * 0.18 - 4 - Layout.size / 2) / height
	else
		Layout.box = { x = 0.42, y = 0.2, top = 0.66 }
		local gap = width * (1 - Layout.box.x) / 2 -- room on each side of the box
		Layout.left, Layout.right = 0.145, 0.855
		-- Lettered circles are a third of a speaker and hero art is about 60%: both stay inside the gap.
		Layout.size = math.min(height * 0.85, gap * 1.6)
		Layout.y = (0.44 * height + Layout.size / 2) / height -- tops line up at 44% of the screen
	end
end

local StoryScene = {}
local playing = false
local seen: { [string]: boolean } = {} -- scenes already shown since joining

local function bellPlayer(parent: Instance): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = BELL_SOUND
	player.Volume = 0.5
	player.Parent = parent
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = parent
	local fader = Sound.effectsFader(parent) -- follows the effects slider and Mute
	for _, link in { { player, fader }, { fader, output } } do
		local wire = Instance.new("Wire")
		wire.SourceInstance = link[1]
		wire.TargetInstance = link[2]
		wire.Parent = parent
	end
	return player
end

-- A hero's chibi, or a lettered circle.
local function figure(who: string, parent: Frame): Frame
	local hero = HeroData[who]
	local left = hero ~= nil
	local frame = make("Frame", {
		Name = who,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(if left then Layout.left else Layout.right, HIDDEN_Y),
		Size = UDim2.fromOffset(Layout.size, Layout.size),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	frame.Parent = parent
	local actor = nil
	-- HeroArt has each hero's current art (newer ShortlistArt replaces some old <Hero>Art modules).
	local art = if hero then (require(script.Parent:WaitForChild("HeroArt")) :: any)[who] else nil
	if art then
		local ok, result = pcall(function()
			return art.actor(frame, 1)
		end)
		actor = if ok then result else nil
	end
	if not actor then
		UIKit.token(hero or OTHERS[who], { Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromScale(0.34, 0.34) }).Parent = frame
	end
	return frame
end

-- The giant goggle in the sky at the end of chapter 5: a plain drawing until there is art.
local function drawGoggle(parent: Frame): Frame
	local goggle = make("Frame", {
		Name = "Goggle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromScale(0.56, 0.56),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = Color3.fromRGB(255, 214, 120),
		ZIndex = 2,
	}, {
		UIKit.corner(0.5),
		UIKit.outline(16, Color3.fromRGB(58, 44, 40)),
		make("UIGradient", { Rotation = 60, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 70, 40)) }),
	})
	for _, crack in { { 0.5, 0.36, 0.44, 62 }, { 0.6, 0.6, 0.3, -28 }, { 0.4, 0.58, 0.26, 12 }, { 0.5, 0.74, 0.24, 80 } } do
		make("Frame", {
			Name = "Crack",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(crack[1], crack[2]),
			Size = UDim2.fromScale(crack[3], 0.014),
			Rotation = crack[4],
			BackgroundColor3 = Color3.fromRGB(40, 26, 30),
			BorderSizePixel = 0,
			ZIndex = 3,
		}).Parent = goggle
	end
	goggle.Parent = parent
	return goggle
end

-- Shows the beats and returns when the player has tapped through them or skipped.
local function run(beats: Story.Scene, index: number, when: string)
	local chapter = Fields.chapter(index)
	local gui = make("ScreenGui", { Name = "StoryGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20, ClipToDeviceSafeArea = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local cover = make("TextButton", { Name = "Next", Text = "", AutoButtonColor = false, BackgroundColor3 = COLORS.bg, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) })
	cover.Parent = gui
	local picture = make("ImageLabel", { Name = "Place", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 1 })
	picture.Parent = cover
	task.spawn(function()
		local content = Fields.preview(chapter)
		if content then
			picture.ImageContent = content
		end
	end)
	local tint = make("Frame", { Name = "Tint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.79, BorderSizePixel = 0, ZIndex = 2 })
	tint.Parent = cover
	local stage = UIKit.stage(gui)
	stage.ZIndex = 3

	local bells = make("Frame", { Name = "Bells", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.5, 0.4), BackgroundTransparency = 1, ZIndex = 5 })
	bells.Parent = stage
	local goggle: Frame? = nil
	local shown: { [string]: Frame } = {} -- who stands on each side
	local dialogue: any -- the speech box, made below
	local function place()
		fit(stage.AbsoluteSize.X, stage.AbsoluteSize.Y)
		if dialogue then
			dialogue.place(Layout.box)
		end
		for side, frame in shown do
			frame.Size = UDim2.fromOffset(Layout.size, Layout.size)
			frame.Position = UDim2.fromScale(if side == "left" then Layout.left else Layout.right, Layout.y)
		end
	end
	stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local signal = Instance.new("BindableEvent") -- true = skip
	dialogue = DialogueUI.new(stage, function()
		signal:Fire(true)
	end, false)
	place()
	local shownAt = 0
	cover.Activated:Connect(function()
		-- A tap right as the words change was meant for the line before.
		if not dialogue.modal and os.clock() - shownAt > 0.25 then
			signal:Fire(false)
		end
	end)

	local names: { [string]: string } = {}
	local function leave(side: string)
		local old = shown[side]
		if old then
			shown[side], names[side] = nil :: any, nil :: any
			TweenService:Create(old, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(old.Position.X.Scale, HIDDEN_Y) }):Play()
			task.delay(0.3, old.Destroy, old)
		end
	end
	local function enter(who: string)
		local side = if HeroData[who] then "left" else "right"
		if names[side] ~= who then
			leave(side)
			shown[side], names[side] = figure(who, stage), who
		end
		local frame = shown[side]
		local x = if side == "left" then Layout.left else Layout.right
		TweenService:Create(frame, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.fromScale(x, Layout.y) }):Play()
	end

	-- Save the cut-in for a boss introduction or the voice in the sky.
	local enemies = require(Shared.Progression.Campaign)[index].enemies
	local bossIntro = when == "before" and (table.find(enemies.Front, "Boss") or table.find(enemies.Back, "Boss")) ~= nil
	local firstSpeaker = true
	local function say(who: string, text: string)
		local hero = HeroData[who]
		local dramatic = who == "???" or (firstSpeaker and bossIntro and who ~= "")
		if who ~= "" then firstSpeaker = false end
		if hero or OTHERS[who] then enter(who) end
		dialogue.show({
			name = if hero then hero.name else who, who = who, text = text,
			kind = if dramatic then "Riftbreak" else "Moonfall",
			left = hero ~= nil, tap = true, chapter = Story.place(chapter) or "STORY",
			heading = Story.stageTitle(index),
		})
	end

	local function look(name: string)
		if name == "sky" then
			goggle = goggle or drawGoggle(stage)
			tint.BackgroundColor3, tint.BackgroundTransparency = Color3.fromRGB(34, 14, 54), 0.25
		elseif name == "frozen" then
			tint.BackgroundColor3, tint.BackgroundTransparency = Color3.fromRGB(150, 170, 190), 0.35
		else
			leave("left")
			leave("right")
			if goggle then
				goggle:Destroy()
				goggle = nil
			end
			TweenService:Create(tint, TweenInfo.new(0.8), { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0 }):Play()
		end
	end

	-- One bell for each note, high or low, lighting up in order.
	local function ring(beat: Story.Beat)
		leave("left")
		leave("right")
		say("", if beat.next then "Far off, the Workshop bell rings.\n" .. beat.next .. " appears on the map." else "Far off, the Workshop bell rings.")
		bells:ClearAllChildren()
		local notes = beat.bell
		local icons = {}
		for i, note in notes do
			local spot = make("Frame", { Name = if note == 2 then "High" else "Low", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (i - (#notes + 1) / 2) * 0.26, if note == 2 then 0.28 else 0.72), Size = UDim2.fromScale(0.4, 0.4), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.25, ZIndex = 5 }, { UIKit.corner(0.5), UIKit.outline(3, COLORS.cooling) })
			UIKit.icon("GreatBell", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.76, 0.76), ZIndex = 6 }).Parent = spot
			spot.Parent = bells
			icons[i] = spot
		end
		task.spawn(function()
			local sound = bellPlayer(gui)
			pcall(ContentProvider.PreloadAsync, ContentProvider, { sound })
			for i, spot in icons do
				if not spot.Parent then
					return
				end
				sound.PlaybackSpeed = if notes[i] == 2 then 1.35 else 0.95
				sound.TimePosition = 0
				sound:Play()
				local outline = spot:FindFirstChild("Outline") :: UIStroke
				outline.Color = COLORS.active
				spot.Rotation = 14
				TweenService:Create(spot, TweenInfo.new(0.7, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
				task.wait(0.75)
			end
		end)
	end

	local i = 1
	while i <= #beats do
		local beat = beats[i]
		i += 1
		if beat.look then
			look(beat.look)
		elseif beat.bell or beat[1] then
			bells:ClearAllChildren()
			if beat.bell then
				ring(beat)
			else
				say(beat[1], beat[2])
			end
			shownAt = os.clock()
			if signal.Event:Wait() then -- Skip: on to the next part, or the end
				while i <= #beats and not beats[i].part do
					i += 1
				end
			end
		end
	end
	signal:Destroy()
	gui:Destroy()
end

-- Plays the scene before or after a campaign stage, once per visit. Returns when it is over, right away
-- if there is nothing to show. Auto next skips every scene (Earl, 2026-12-27). A skipped scene doesn't count
-- as seen, and the Codex Archive (replay below) still plays it.
function StoryScene.play(index: number, when: string, team: Story.Layout)
	if Players.LocalPlayer:GetAttribute("AutoNext") == true then
		return
	end
	local key = when .. index
	if playing or seen[key] then
		return
	end
	local beats = Story.scene(index, when, team)
	if not beats then
		return
	end
	seen[key] = true
	playing = true
	local ok, problem = pcall(run, beats, index, when)
	playing = false
	if not ok then
		-- A broken scene must never keep the player from the fight.
		warn("Story scene " .. key .. " stopped", problem)
		local left = Players.LocalPlayer.PlayerGui:FindFirstChild("StoryGui")
		if left then
			left:Destroy()
		end
	end
end

-- Starts the fight on a campaign stage. The story plays first if this is the stage
-- the player has reached and not beaten yet. `view` is the hub data from the server.
function StoryScene.start(view: any, index: number, fight: (number) -> ())
	if not view or playing or #view.team.Front + #view.team.Back == 0 then
		return
	end
	if index == view.stage and not view.campaignDone then
		StoryScene.play(index, "before", view.team)
	end
	fight(index)
end

-- Plays a scene again from the Codex Archive, even if it was already shown this visit.
-- Returns false if the stage has no such scene.
function StoryScene.replay(index: number, when: string, team: Story.Layout): boolean
	if playing then
		return false
	end
	local beats = Story.scene(index, when, team)
	if not beats then
		return false
	end
	playing = true
	local ok, problem = pcall(run, beats, index, when)
	playing = false
	if not ok then
		warn("Story scene " .. when .. index .. " stopped", problem)
		local left = Players.LocalPlayer.PlayerGui:FindFirstChild("StoryGui")
		if left then
			left:Destroy()
		end
	end
	return true
end

function StoryScene.playing(): boolean
	return playing
end

return StoryScene
