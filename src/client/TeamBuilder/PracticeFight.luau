--!strict
-- The practice fight on the Units page: the party stands as it would in battle and hits two
-- training dummies (front and back row), so players can see which effects and combos their heroes set up for each other.
-- The toolbar under the fight restarts it or picks an enemy: the dummies
-- or any campaign stage already cleared (Progression/Practice). A stage is a real fight that can be lost.
-- It runs the real battle rules on this player's screen only. Nothing is sent to the server, so it
-- cannot earn rewards or change a save (tests/lune/practice_files.luau checks this).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local Effects = require(Combat:WaitForChild("Effects"))
local HeroData = require(Combat:WaitForChild("HeroData"))
local EnemyData = require(Combat:WaitForChild("EnemyData")) :: any
local Practice = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Practice"))
local Story = require(ReplicatedStorage.Shared.Progression:WaitForChild("Story"))
local Client = script.Parent.Parent
local UIKit = require(Client:WaitForChild("UIKit"))
local FloatText = require(Client:WaitForChild("FloatText"))
local Shortlist = require(Client:WaitForChild("ShortlistArt"))
local Grunt = require(Client:WaitForChild("GruntArt")) :: any
local HeroArt = require(Client:WaitForChild("HeroArt")) :: { [string]: any }
local Fields = require(Client:WaitForChild("Battlefields")) :: any

local COLORS = UIKit.COLORS
local make = UIKit.make
local label = UIKit.label

type Layout = { Front: { string }, Back: { string } }
-- What a practice fight needs from the page. owned: the hub's hero list by id (level, stars, mult, evo).
-- stage, campaignDone: campaign progress, for the stages that can be picked. swap and swapName are no
-- longer shown: the Swap team button was taken out of the practice toolbar (Gabr, UI cleanup).
export type Setup = {
	owned: { [string]: any },
	slots: number,
	stage: number,
	campaignDone: boolean?,
	swap: (() -> ())?,
	swapName: string?,
}

-- The dummies ------------------------------------------------------------------------------

-- Their health, attack and speed are set in Progression/Practice.
local DUMMY_ID = Practice.DUMMY_ID
local DOWN_ROUNDS = 1 -- the fight goes on this long after a dummy falls, so defeat effects can be seen

local START_DELAY, TURN_DELAY, ACTION_DELAY, RESET_DELAY = 0.8, 0.45, 1.05, 1.8

-- Same places as the battle screen (BattleUI), as shares of its battlefield. Only the party's side
-- and the dummies are shown. The back dummy stands closer than a real back row, so units stay large.
local FIELD_SHAPE = 2.35 -- width / height of the battlefield on a 16:9 screen
local FIELD_WIDTH, FIELD_HEIGHT = 0.83, 1.14 -- the part of it that has to fit
local FIELD_MIDDLE = 0.39
local WIDE_ENEMIES = 0.06 -- the extra field shown on the right when three enemies stand in the back row
local CARD_WIDTH, CARD_HEIGHT, FEET = 0.13, 0.27, 0.58
local BODY_SCALE = 1.5
local BODY_SIZE = UDim2.fromScale(0.7 * BODY_SCALE, 0.55 * BODY_SCALE)
local BODY_POSITION = UDim2.fromScale(0.5 - 0.35 * BODY_SCALE, FEET - 0.964 * 0.55 * BODY_SCALE)
local ACTOR_SCALE = 1.39 * 1.5
local ROWS = {
	Front = { x = 0.405, top = 0.598, pitch = 0.339 },
	Back = { x = 0.27, top = 0.4375, pitch = 0.286 },
}
local ROW_STEP = 0.108
local DUMMY_SPOTS = { Front = Vector2.new(0.595, 0.6875), Back = Vector2.new(0.725, 0.55) } :: { [string]: Vector2 }
-- Stage enemies stand around the dummies' spots, closer together than in battle so up to five fit.
local ENEMY_ROWS = {
	Front = { x = 0.595, step = 0.05, top = 0.598, pitch = 0.339 },
	Back = { x = 0.7, step = 0.04, top = 0.4375, pitch = 0.286 },
}
local SMALL_FIELD = 300 -- pixels: below this, names, HP bars and effects are drawn larger

local function feetOf(row: string, slot: number, count: number): Vector2
	local spot = if row == "Front" then ROWS.Front else ROWS.Back
	if count == 1 then
		return if row == "Front"
			then Vector2.new(spot.x, 0.6875)
			else Vector2.new(spot.x - ROW_STEP, spot.top + spot.pitch)
	end
	return Vector2.new(spot.x - (slot - 1) * ROW_STEP, spot.top + (slot - 1) * spot.pitch)
end

local function enemyFeet(row: string, slot: number, count: number): Vector2
	if count <= 1 then
		return DUMMY_SPOTS[row]
	end
	local spot = ENEMY_ROWS[row]
	return Vector2.new(spot.x + (slot - 1) * spot.step, spot.top + (slot - 1) * spot.pitch)
end

local function drawDummy(parent: Instance)
	local box = make("Frame", {
		Name = "Dummy",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.98),
		Size = UDim2.fromScale(1.25, 1.25),
		BackgroundTransparency = 1,
	}, { make("UIAspectRatioConstraint", { AspectRatio = 0.8 }) })
	local wood, straw = Color3.fromRGB(128, 82, 48), Color3.fromRGB(233, 196, 118)
	local function part(x: number, y: number, w: number, h: number, color: Color3, z: number, round: number)
		local f = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			BackgroundColor3 = color,
			ZIndex = z,
		}, { UIKit.corner(round), UIKit.outline(2.5), UIKit.shade(0.75) })
		f.Parent = box
		return f
	end
	part(0.5, 0.82, 0.11, 0.34, wood, 1, 0.2)
	part(0.5, 0.97, 0.5, 0.06, wood, 1, 0.5)
	part(0.5, 0.46, 0.98, 0.085, wood, 1, 0.5)
	part(0.5, 0.55, 0.46, 0.42, straw, 2, 0.35)
	part(0.5, 0.72, 0.46, 0.05, wood, 3, 0.4)
	part(0.5, 0.2, 0.38, 0.29, straw, 3, 0.5)
	for i, size in { 0.26, 0.165, 0.07 } do -- the target on its chest
		local ring = part(0.5, 0.52, size, size * 0.8, if i == 2 then Color3.new(1, 1, 1) else Color3.fromRGB(214, 62, 66), 3 + i, 0.5)
		ring.Outline.Enabled = false
	end
	for _, x in { 0.42, 0.58 } do
		label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.2),
			Size = UDim2.fromScale(0.15, 0.13),
			Text = "X",
			TextColor3 = COLORS.outline,
			Outline = false,
			MaxText = 40,
			ZIndex = 5,
		}).Parent = box
	end
	box.Parent = parent
end

-- Hero animations ---------------------------------------------------------------------------

-- The drawing a hero plays for a move. Most are named after the ability without its spaces.
local function clipFor(card: any, event: any, events: { any }, target: any): (string, string)
	local move = if event.type == "ability" then string.gsub(event.name, " ", "") else "Attack"
	local id = card.unit.defId
	if id == "Tracker" then
		return move, if move == "Volley" then "Ability" else "Attack"
	elseif id == "Skater" then
		move = if target and target.unit.chill then "Glide" else "Attack"
	elseif id == "Brawler" then
		move = HeroArt.Brawler.variant(card.unit.hp, card.unit.maxHp)
	elseif id == "Stoker" then
		for _, e in events do
			if e.type == "combo" and e.source == event.source and string.find(e.text, "Burning", 1, true) then
				return "Empowered", "Empowered"
			end
		end
		if card.forge then
			move = "Forge"
		end
		card.forge = not card.forge
	end
	return move, move
end

local function animate(cards: { [string]: any }, layer: Frame, events: { any }, speed: number): number
	local impact = 0
	local source: any = nil
	local first: any = nil -- the unit the attack was aimed at
	local move = ""
	local cheered = false
	local baked = {}
	local flurryHit = 0
	local attacker: any = nil
	for _, e in events do
		local from, to = cards[e.source], cards[e.target]
		if e.type == "regenGain" and from and from.unit.defId == "Baker" and from.actor and to then
			local fresh = from == source and move == "FreshBread"
			if not fresh and not baked[e.source] then
				baked[e.source] = true
				from.actor.play("Regen",speed,true)
			end
			local cue = from.art.cast(layer, from.body, to.body, if fresh then "FreshBread" else "Regen", speed)
			impact = math.max(impact, cue)
		elseif e.type == "rallyGain" and from and from.unit.defId == "Drummer" and from.actor and to then
			local opening = if events[1].unit == e.source then "Pickup" else "Rally"
			if not cheered then
				cheered = true
				from.actor.play(opening, speed, true)
			end
			from.art.cast(layer, from.body, to.body, opening, speed)
		elseif e.type == "attack" or e.type == "ability" then
			attacker, flurryHit, first = from, 0, to
			source = if from and from.actor then from else nil
			if source then
				local clip
				move, clip = clipFor(source, e, events, to)
				source.actor.play(clip, speed, true)
				if move == "IceArmor" or move == "Rewind" then
					impact = source.art.cast(layer, source.body, source.body, move, speed)
				end
			elseif from then
				from.lunge()
			end
		elseif e.type == "damage" and to and to == attacker and from and from ~= attacker
			and from.actor and from.unit.defId == "Duelist" then
			-- A practice dummy triggers the same counter as a campaign opponent.
			local delayTime = impact + 0.09/speed
			task.delay(delayTime, function()
				if layer.Parent and from.body.Parent and to.body.Parent then
					from.actor.play("StrikeBack", speed, true)
					from.art.cast(layer, from.body, to.body, "StrikeBack", speed)
				end
			end)
			impact = delayTime + from.art.impact("StrikeBack")/speed
		elseif e.type == "damage" and e.amount > 0 and to and to.actor and from ~= source then
			to.actor.play("Hit", speed)
		end
		if e.type == "marked" and from and to and from.unit.defId == "IceFisher" and from.art.bite then
			if from.actor and from ~= source then from.actor.play("MarkAfterChill", speed, true) end
			from.art.bite(layer, to.body, speed)
		end
		if e.type == "heal" and e.amount > 0 and from and to and from ~= source and from.unit.defId == "Beekeeper" and from.art.nectar then
			if from.actor then from.actor.play("PoisonHeals", speed, true) end
			from.art.nectar(layer, to.body, speed)
		end
		impact=math.max(impact,Shortlist.support(e,from,to,layer,if source and from==source then move else nil,speed))
		if source and move=="PullStrings" and e.type=="damage" and from and from~=source then
			impact=math.max(impact,source.art.cast(layer,source.body,from.body,move,speed))
		end
		if source and from == source and to then
			local id = source.unit.defId
			if id == "Alchemist" and move == "Catalyst" and e.type == "heal" and e.amount > 0 then
				source.art.heal(layer, to.body, speed)
			elseif id == "Skater" and e.type == "chillApplied" then
				source.art.chill(layer, to.body, move, speed)
			elseif id == "Herbalist" and e.type == "regenGain" then
				source.art.regen(layer, to.body, speed)
			elseif id == "Brewer" and e.type == "rallyGain" and source.art.cheers then
				source.art.cheers(layer, to.body, move, speed)
			elseif id == "Falconer" and e.type == "marked" and source.art.mark then
				source.art.mark(layer, to.body, move, speed)
			elseif id == "Mason" and e.type == "shieldGain" and source.art.wall then
				source.art.wall(layer, to.body, move, speed)
			elseif (move == "Protect" and e.type == "shieldGain")
				or (move == "Flare" and e.type == "burnApplied")
				or (move ~= "Flare" and e.type == "damage") then
				if id == "Acrobat" then
					source.actor.target(to.body)
				end
				if id == "Duelist" and move == "Flurry" then
					flurryHit += 1
					impact = source.art.cast(layer, source.body, to.body, move, speed, flurryHit)
				elseif id == "Lancer" and move == "Attack" and first and to ~= first and source.art.through then
					impact = math.max(impact, source.art.through(layer, first.body, to.body, speed))
				else
					impact = math.max(impact, source.art.cast(layer, source.body, to.body, move, speed) or 0)
				end
			end
		end
	end
	return impact
end

-- Effects shown under each unit: the snapshot field, the icon and the color.
local BADGES = { "Burn", "Shield", "Mark", "Taunt", "Poison", "Regen", "Chill", "Rally" }
local function activeEffects(u: any): { [string]: string }
	return {
		Burn = if u.burnCount > 0 then (if u.burnCount > 1 then "x" .. u.burnCount else "") else nil,
		Poison = if u.poisonCount > 0 then (if u.poisonCount > 1 then "x" .. u.poisonCount else "") else nil,
		Chill = if u.trapped > 0 then "T" elseif u.frozen then "F" elseif u.chill then "" else nil,
		Shield = if u.shield > 0 then "" else nil,
		Mark = if u.marked then "" else nil,
		Taunt = if (u.taunt or 0) > 0 then "" else nil,
		Regen = if u.regen then "" else nil,
		Rally = if u.rally then "" else nil,
	} :: any
end

local FLOATS: { [string]: { any } } = {
	burnApplied = { "Burn!", Effects.Info.Burn.color },
	poisonApplied = { "Poison!", Effects.Info.Poison.color },
	regenGain = { "Regen!", Effects.Info.Regen.color },
	chillApplied = { "Chill!", Effects.Info.Chill.color },
	frozen = { "Frozen!", Effects.Info.Chill.color },
	skipped = { "Skips turn", Effects.Info.Chill.color },
	rallyGain = { "Rally!", Effects.Info.Rally.color },
	hasteGain = { "Faster!", COLORS.ready },
	cleanse = { "Cleansed!", COLORS.heal },
	extraTurn = { "Extra turn!", COLORS.ready },
	marked = { "Marked!", Effects.Info.Mark.color },
	shieldGain = { "Shield!", Effects.Info.Shield.color },
	taunt = { "Taunt!", Effects.Info.Taunt.color },
	combo = { "Combo!", COLORS.ready },
	trapped = { "Trapped!", Effects.Info.Chill.color },
	globeBreak = { "Globe breaks!", Effects.Info.Chill.color },
}

local PracticeFight = {}

-- options: gui = the screen it lives on, speed() = battle speed, pick(heroId) = a hero was tapped,
-- grab(heroId, input) = a hero was pressed and may be dragged.
function PracticeFight.new(options: { gui: ScreenGui, speed: () -> number, pick: (string) -> (), grab: (string, InputObject) -> () })
	local gui = options.gui
	-- The stage sits beside the hub's own scaled page, not inside it: hit effects place themselves in
	-- real pixels, and the page is rebuilt on every tap while the fight should carry on.
	local stage = make("Frame", {
		Name = "PracticeFight",
		Visible = false,
		ClipsDescendants = true,
		BackgroundColor3 = COLORS.bg,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, { UIKit.make("UICorner", { CornerRadius = UDim.new(0, 14) }) })
	local ground = make("ImageLabel", {
		Name = "Ground",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(45, 110, 104),
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Crop,
	})
	ground.Parent = stage
	stage.Parent = gui
	local field = make("Frame", { Name = "Field", BackgroundTransparency = 1, ZIndex = 2 })
	field.Parent = stage
	local showFloat = FloatText.new(field)
	local layer = make("Frame", { Name = "Effects", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 })
	layer.Parent = stage
	local note = label({
		Name = "Log",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.02),
		Size = UDim2.fromScale(0.94, 0.075),
		Text = "",
		MaxText = 24,
		ZIndex = 21,
	})
	-- A dark strip behind the line, so it reads over any scenery.
	note.BackgroundColor3 = COLORS.bg
	UIKit.corner(0.3).Parent = note
	note:GetPropertyChangedSignal("Text"):Connect(function()
		note.BackgroundTransparency = if note.Text == "" then 1 else 0.35
	end)
	note.Parent = stage
	-- Phones have no room for that strip between the toolbar and the back row's heads. The line under the fight
	-- (the page's hint) shows combos and results for a moment instead.
	local hintLine: TextLabel? = nil
	local captionText, captionColor = "", COLORS.text
	local said = 0
	local function say(text: string, color: Color3)
		note.Text = text
		note.TextColor3 = color
		if not hintLine or not UIKit.isPhone() then
			return
		end
		said += 1
		local mine = said
		hintLine.Text = text
		hintLine.TextColor3 = color
		task.delay(3, function()
			if said == mine and hintLine then
				hintLine.Text = captionText
				hintLine.TextColor3 = captionColor
			end
		end)
	end
	local cover = make("Frame", { Name = "Cover", BackgroundColor3 = COLORS.bg, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 30 })
	cover.Parent = stage

	local cards: { [string]: any } = {}
	local run = 0 -- goes up whenever the fight changes, which ends the older loop
	local key = ""
	local slot: GuiObject? = nil
	local layout: Layout = { Front = {}, Back = {} } -- the party on the field
	local marks: Frame? = nil -- the places a dragged hero can go
	local links: { RBXScriptConnection } = {}
	local setup: Setup? = nil -- as last handed to show()
	local enemy = Practice.DUMMIES -- the picked enemy; kept across redraws and team changes

	-- The toolbar under the fight's top line: Restart, the enemy picker and Swap team ---------
	local bar = make("Frame", {
		Name = "Tools",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.1),
		Size = UDim2.fromScale(0.96, 0.085),
		BackgroundTransparency = 1,
		ZIndex = 22,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0.015, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	bar.Parent = stage
	local function tool(name: string, text: string, order: number, width: number, color: Color3): TextButton
		local b = UIKit.button({
			Name = name,
			Text = text,
			LayoutOrder = order,
			Size = UDim2.fromScale(width, 1),
			BackgroundColor3 = color,
			MaxText = 22,
			ZIndex = 22,
		})
		b.Parent = bar
		return b
	end
	local function caption(b: TextButton, text: string)
		b.Text = text
		local c = b:FindFirstChild("Caption")
		if c and c:IsA("TextLabel") then
			c.Text = text
		end
	end
	local restartButton = tool("Restart", "Restart", 1, 0.22, COLORS.green)
	local enemyButton = tool("Enemy", "Enemy: Training dummies", 2, 0.44, COLORS.blue)
	local picker: GuiObject? = nil -- the enemy list while it is open

	local function enemyName(choice: number): string
		for _, c in Practice.choices(if setup then setup.stage else 1, if setup then setup.campaignDone else false) do
			if c.id == choice then
				return c.name
			end
		end
		return "Training dummies"
	end

	local function isSmall(): boolean
		return field.AbsoluteSize.Y < SMALL_FIELD
	end

	local extra = 0 -- WIDE_ENEMIES or nothing, for the fight on the field
	local function fit()
		local area = stage.AbsoluteSize
		local height = math.min(area.Y / FIELD_HEIGHT, area.X / ((FIELD_WIDTH + extra) * FIELD_SHAPE))
		local width = height * FIELD_SHAPE
		field.Size = UDim2.fromOffset(width, height)
		field.Position = UDim2.fromOffset(area.X / 2 - (FIELD_MIDDLE + extra / 2) * width, (area.Y - height * FIELD_HEIGHT) / 2 + area.Y * 0.02)
		for _, card in cards do
			card.fit()
		end
	end
	stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	-- Phones: taller toolbar buttons at the very top, and no note strip, so both stay clear of the units.
	local function fitBar()
		local small = UIKit.isPhone()
		bar.Position = UDim2.fromScale(0.5, if small then 0.01 else 0.1)
		bar.Size = UDim2.fromScale(0.96, if small then 0.15 else 0.085)
		note.Visible = not small
	end
	field:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitBar)
	fitBar()

	local function clear()
		for _, card in cards do
			card.frame:Destroy()
			card.info:Destroy()
		end
		cards = {}
		layer:ClearAllChildren()
		note.Text = ""
	end

	local function buildCard(u: any, count: number)
		local feet = if u.side == "P" then feetOf(u.row, u.slot, count)
			elseif u.defId == DUMMY_ID then DUMMY_SPOTS[u.row]
			else enemyFeet(u.row, u.slot, count)
		local position = UDim2.fromScale(feet.X - CARD_WIDTH / 2, feet.Y - CARD_HEIGHT * FEET)
		local size = UDim2.fromScale(CARD_WIDTH, CARD_HEIGHT)
		local frame = make("TextButton", {
			Name = u.defId,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = size,
			Position = position,
			ZIndex = math.floor(position.Y.Scale * 8) + 1,
		})
		UIKit.icon("Shadow", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, FEET),
			Size = UDim2.fromScale(1.2, 0.2),
			ScaleType = Enum.ScaleType.Stretch,
		}).Parent = frame
		local ring = UIKit.icon("Ring", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, FEET),
			Size = UDim2.fromScale(1.35, 0.28),
			ScaleType = Enum.ScaleType.Stretch,
			Visible = false,
		})
		ring.Parent = frame
		local body = make("Frame", { Name = "Body", Size = BODY_SIZE, Position = BODY_POSITION, BackgroundTransparency = 1 })
		body.Parent = frame
		local art = HeroArt[u.defId]
		local actor: any = nil
		if u.defId == DUMMY_ID then
			drawDummy(body)
		elseif u.side == "E" then -- a stage enemy: its picture, standing still, and a lunge when it acts
			art = nil
			local view = if u.defId == "Grunt" then Grunt else Shortlist.forUnit(u)
			local figure: any = nil
			if view and view.actor and view.actor(body, ACTOR_SCALE) then
				figure = body:FindFirstChildWhichIsA("Frame")
			end
			if figure then -- grows upward, like the heroes
				figure.Position = UDim2.fromScale(0.5, 0.5 - (ACTOR_SCALE - 1.39) / 2)
			else
				UIKit.token(EnemyData[u.defId] or { name = u.name, color = COLORS.hpEnemy }, { Size = UDim2.fromScale(1, 0.98) }).Parent = body
			end
		elseif art and art.ready then
			actor = art.actor(body, ACTOR_SCALE)
			local figure = body:FindFirstChild(u.defId)
			if figure and figure:IsA("GuiObject") then -- grows upward, so the feet stay on the shadow
				figure.Position = UDim2.fromScale(0.5, 0.5 - (ACTOR_SCALE - 1.39) / 2)
			end
		else
			UIKit.token(HeroData[u.defId], { Size = UDim2.fromScale(1, 0.98) }).Parent = body
		end

		local info = make("Frame", { Name = "Info", BackgroundTransparency = 1, Size = size, Position = position, ZIndex = 10 })
		local name = label({ Text = u.name, MaxText = 18 })
		name.Parent = info
		local back = make("Frame", { BackgroundColor3 = COLORS.inset }, { UIKit.corner(0.5), UIKit.outline(2.5) })
		back.Parent = info
		local hp = make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if u.side == "P" then COLORS.hp else COLORS.hpEnemy,
		}, { UIKit.corner(0.5), UIKit.shade(0.72) })
		hp.Parent = back
		local shield = make("Frame", {
			Size = UDim2.fromScale(0, 0.5),
			Position = UDim2.fromScale(0, -0.6),
			BackgroundColor3 = Effects.Info.Shield.color,
		}, { UIKit.corner(0.5) })
		shield.Parent = back
		local badges = make("Frame", { BackgroundTransparency = 1 }, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0.02, 0),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		badges.Parent = info
		local effects = {}
		for i, effect in BADGES do
			local color = (Effects.Info :: any)[effect].color
			local b = make("Frame", { Name = effect, LayoutOrder = i, Visible = false, BackgroundColor3 = color }, { UIKit.corner(0.3), UIKit.outline(2) })
			UIKit.icon(effect, { Size = UDim2.fromScale(1, 1) }).Parent = b
			local count = label({
				Position = UDim2.fromScale(0.5, 0.35),
				Size = UDim2.fromScale(0.6, 0.7),
				Text = "",
				MaxText = 14,
				ZIndex = 3,
			})
			count.Parent = b
			make("UIAspectRatioConstraint", { AspectRatio = 1 }).Parent = b
			b.Size = UDim2.fromScale(0.3, 1)
			b.Parent = badges
			effects[effect] = { box = b, count = count }
		end

		local card: any
		card = {
			unit = u,
			frame = frame,
			info = info,
			body = body,
			art = art,
			actor = actor,
			fit = function()
				local small = isSmall()
				name.Position = UDim2.fromScale(-0.1, if UIKit.isPhone() then 0.53 elseif small then 0.57 else 0.6)
				name.Size = UDim2.fromScale(1.2, if UIKit.isPhone() then 0.27 elseif small then 0.22 else 0.14)
				back.Position = UDim2.fromScale(0.05, if small then 0.8 else 0.76)
				back.Size = UDim2.fromScale(0.9, if small then 0.1 else 0.075)
				badges.Position = UDim2.fromScale(0, if small then 0.92 else 0.87)
				badges.Size = UDim2.fromScale(1, if small then 0.21 else 0.15)
			end,
			show = function(now: any, current: string?)
				card.unit = now
				hp.Size = UDim2.fromScale(math.clamp(now.hp / now.maxHp, 0, 1), 1)
				shield.Size = UDim2.fromScale(math.clamp(now.shield / now.maxHp, 0, 1), 0.5)
				ring.Visible = current == now.id
				if not now.alive and not card.down then -- a dummy tips over
					card.down = true
					TweenService:Create(body, TweenInfo.new(0.35, Enum.EasingStyle.Bounce), { Rotation = 75 }):Play()
				end
				local active = activeEffects(now)
				for effect, view in effects do
					view.box.Visible = active[effect] ~= nil
					view.count.Text = active[effect] or ""
				end
			end,
			lunge = function()
				local reach = if u.side == "P" then 0.12 else -0.12
				body.Position = BODY_POSITION
				TweenService:Create(
					body,
					TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
					{ Position = BODY_POSITION + UDim2.fromScale(reach, 0) }
				):Play()
			end,
		}
		card.fit()
		if u.side == "P" then
			frame.Activated:Connect(function()
				options.pick(u.defId)
			end)
			frame.InputBegan:Connect(function(input)
				options.grab(u.defId, input)
			end)
		end
		frame.Parent = field
		info.Parent = field
		cards[u.id] = card
	end

	local function float(id: string, text: string, color: Color3, speed: number)
		local card = cards[id]
		if card then
			showFloat(id, card.frame, text, color, speed, if isSmall() then 0.1 else 0.07)
		end
	end

	local function tell(battle: any, events: { any }, speed: number)
		local line: string? = nil
		local combo: string? = nil
		local named: string? = nil -- a combo from the Combo Codex: two heroes working together
		for _, e in events do
			local unit = battle.byId[e.source]
			if e.type == "damage" then
				if e.amount > 0 then
					local color = if e.kind == "burn" then Effects.Info.Burn.color elseif e.kind == "poison" then Effects.Info.Poison.color else COLORS.damage
					float(e.target, "-" .. e.amount, color, speed)
				end
				if e.absorbed > 0 then
					float(e.target, "Blocked " .. e.absorbed, Effects.Info.Shield.color, speed)
				end
			elseif e.type == "heal" then
				if e.amount > 0 then
					float(e.target, "+" .. e.amount, COLORS.heal, speed)
				end
			elseif FLOATS[e.type] then
				float(e.target, FLOATS[e.type][1], FLOATS[e.type][2], speed)
			end
			if e.type == "ability" and unit then
				line = unit.name .. " uses " .. e.name
			elseif e.type == "combo" and unit then
				combo = string.format("Combo! %s: %s", unit.name, e.text)
			elseif e.type == "codex" and unit then
				named = string.format("Combo! %s: %s", e.combo, unit.name)
				float(e.target or e.source, e.combo .. "!", COLORS.ready, speed)
			elseif e.type == "detonate" and unit then
				combo = string.format("Combo! %s sets off %d Burn damage", unit.name, e.total)
			end
		end
		combo = named or combo
		if combo or line then
			if combo then
				say(combo, COLORS.ready)
			else
				note.Text = line :: string
				note.TextColor3 = COLORS.text
			end
		end
	end

	local function loop(id: number, team: Layout, setup: Setup, enemy: number, joined: { [string]: boolean }?)
		local function rest(seconds: number): boolean
			task.wait(seconds)
			return run == id
		end
		local standing = Practice.standsAgainst(enemy) -- the dummies: nobody falls, and it starts over by itself
		while run == id do
			clear()
			local battle = Practice.start(team, setup.owned, setup.slots, enemy, setup.stage, setup.campaignDone)
			if not battle then
				say("Add heroes to start practicing", COLORS.text)
				return
			end
			-- The boss goes by its chapter's name, as in the campaign.
			for _, u in battle.units do
				if u.def.id == "Boss" and enemy ~= Practice.DUMMIES then
					u.name = Story.bossName(enemy) or u.name
				end
			end
			local state = battle:snapshot()
			local counts: { [string]: number } = {}
			for _, u in state.units do
				counts[u.side .. u.row] = (counts[u.side .. u.row] or 0) + 1
			end
			local needed = if (counts.EBack or 0) > 2 then WIDE_ENEMIES else 0
			if needed ~= extra then
				extra = needed
				fit()
			end
			for _, u in state.units do
				buildCard(u, counts[u.side .. u.row])
			end
			-- A hero who was just dragged onto the team makes an entrance, once.
			if joined then
				for _, card in cards do
					local u = card.unit
					if u.side == "P" and joined[u.defId] and card.actor and card.art and card.art.perform then
						card.art.perform(field, card.body, "BattleEnter", options.speed())
					end
				end
				joined = nil
			end
			local function play(events: { any })
				local speed = options.speed()
				local impact = animate(cards, layer, events, speed)
				if impact > 0 and not rest(impact) then
					return
				end
				if standing then
					Practice.keepStanding(battle)
				end
				tell(battle, events, speed)
				local now = battle:snapshot()
				for _, u in now.units do
					cards[u.id].show(u, now.current)
				end
			end
			for _, u in state.units do
				cards[u.id].show(u, nil)
			end
			if not standing then
				say("Practice: " .. enemyName(enemy) .. ". No rewards.", COLORS.text)
			end
			if not rest(START_DELAY) then
				return
			end
			local fell: number? = nil -- the round a dummy went down
			while true do
				local events, canAct = battle:startTurn()
				play(events)
				if run ~= id or not rest((if #events > 1 then TURN_DELAY * 1.6 else TURN_DELAY) / options.speed()) then
					return
				end
				if canAct then
					play(battle:resolveAction(nil))
					if run ~= id or not rest(ACTION_DELAY / options.speed()) then
						return
					end
				end
				if battle:endTurn() then
					break
				end
				if standing and not fell and #battle:aliveOn("E") < 2 then
					fell = battle.round
				end
				if fell and battle.round > fell + DOWN_ROUNDS then
					break
				end
			end
			if not standing then -- a stage: the result stays up until Restart, a new enemy or a team change
				local outcome = Practice.outcome(battle, enemy)
				if outcome then
					say(outcome.text, if outcome.result == "win" then COLORS.ready else COLORS.hpEnemy)
				end
				return
			end
			say("Dummy down! Setting up again...", COLORS.ready)
			if not rest(RESET_DELAY) then
				return
			end
		end
	end

	-- Drop places ---------------------------------------------------------------------------

	local function unmark()
		if marks then
			marks:Destroy()
			marks = nil
		end
	end

	-- Where a drop target stands. target: { hero = id } or { row = row with room for one more }.
	local function feetAt(target: any): Vector2
		for _, row in { "Front", "Back" } do
			local list = (layout :: any)[row]
			local at = target.hero and table.find(list, target.hero)
			if at then
				return feetOf(row, at, #list)
			end
		end
		local count = #(layout :: any)[target.row]
		if count == 0 then
			return feetOf(target.row, 1, 1)
		end
		-- A lone back-row hero stands on the middle spot, so the free one shown is the last.
		return if target.row == "Front" then feetOf("Front", 2, 2) else feetOf("Back", 3, 3)
	end

	local function mark(targets: { any })
		unmark()
		local box = make("Frame", { Name = "Marks", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9 })
		for _, target in targets do
			local feet = feetAt(target)
			local ring = UIKit.icon("Ring", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(feet.X, feet.Y),
				Size = UDim2.fromScale(CARD_WIDTH * 1.35, CARD_HEIGHT * 0.28),
				ScaleType = Enum.ScaleType.Stretch,
			})
			if target.row then
				label({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.45),
					Size = UDim2.fromScale(0.5, 1.5),
					Text = "+",
					MaxText = 60,
				}).Parent = ring
			end
			ring.Parent = box
			target.ring, target.feet = ring, feet
		end
		box.Parent = field
		marks = box
	end

	-- The target closest to a point on the screen, or nil if none is near. It is shown larger.
	local function aim(targets: { any }, point: Vector2): any
		local size = field.AbsoluteSize
		local best, distance = nil, size.Y * CARD_HEIGHT * 0.85
		for _, target in targets do
			local body = field.AbsolutePosition + Vector2.new(target.feet.X, target.feet.Y - CARD_HEIGHT * 0.3) * size
			local away = (point - body).Magnitude
			if away < distance then
				best, distance = target, away
			end
		end
		for _, target in targets do
			local grow = if target == best then 1.3 else 1
			target.ring.Size = UDim2.fromScale(CARD_WIDTH * 1.35 * grow, CARD_HEIGHT * 0.28 * grow)
		end
		return best
	end

	local function closePicker()
		if picker then
			picker:Destroy()
			picker = nil
		end
	end

	local function stop()
		run += 1
		closePicker()
		unmark()
		key = ""
		slot = nil
		for _, link in links do
			link:Disconnect()
		end
		links = {}
		stage.Visible = false
		clear()
	end

	-- Shows the fight over a frame of the page. Called on every redraw: the same party carries on.
	-- What the running fight was built from. A redraw with the same key carries on.
	local function keyFor(team: Layout, given: Setup): string
		local parts = { table.concat(team.Front, ","), table.concat(team.Back, ","), tostring(enemy) }
		for _, row in { team.Front, team.Back } do
			for _, id in row do
				local h = given.owned[id]
				table.insert(parts, tostring(h and h.mult))
				table.insert(parts, tostring(h and h.evo))
			end
		end
		return table.concat(parts, "|")
	end

	local function begin(team: Layout, joined: { [string]: boolean }?)
		run += 1
		if setup then
			task.spawn(loop, run, team, setup, enemy, joined)
		end
	end

	-- A new fight with the same party and enemy.
	local function restart()
		closePicker()
		if setup and stage.Visible then
			begin(layout, nil)
		end
	end

	local function pickEnemy(choice: number)
		closePicker()
		if not setup then
			return
		end
		enemy = Practice.enemy(choice, setup.stage, setup.campaignDone)
		caption(enemyButton, "Enemy: " .. enemyName(enemy))
		key = keyFor(layout, setup) -- so the page's next redraw carries on with this fight
		restart()
	end

	-- The enemy list: the dummies and every cleared stage, newest stage first after the dummies.
	local function openPicker()
		if picker then
			closePicker()
			return
		end
		if not setup then
			return
		end
		local choices = Practice.choices(setup.stage, setup.campaignDone)
		local shade = UIKit.dim(gui, COLORS.bg, 0.35) -- tapping beside the list closes it
		shade.Name = "EnemyPicker"
		shade.ZIndex = 25
		shade.Activated:Connect(closePicker)
		local box = make("Frame", { -- the list itself stays over the fight
			BackgroundTransparency = 1,
			Position = stage.Position - shade.Position,
			Size = stage.Size,
		})
		label({
			Position = UDim2.fromScale(0.25, 0.03),
			Size = UDim2.fromScale(0.5, 0.08),
			Text = "Practice against",
			MaxText = 26,
			ZIndex = 26,
		}).Parent = box
		local list = make("ScrollingFrame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.13),
			Size = UDim2.fromScale(0.6, 0.72),
			BackgroundColor3 = COLORS.panel,
			BorderSizePixel = 0,
			ScrollBarThickness = 8,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ZIndex = 26,
		}, {
			UIKit.corner(0.04) :: Instance,
			UIKit.outline(2.5),
			make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
		})
		list.Parent = box
		local rowHeight = math.max(34, math.floor(stage.AbsoluteSize.Y * 0.075))
		for i, choice in choices do
			local b = UIKit.button({
				Name = "Choice" .. choice.id,
				Text = choice.name,
				-- dummies on top, then the newest cleared stage first
				LayoutOrder = if choice.id == Practice.DUMMIES then 0 else #choices - i + 1,
				Size = UDim2.new(0.92, 0, 0, rowHeight),
				BackgroundColor3 = if choice.id == enemy then COLORS.green else COLORS.panelLight,
				MaxText = 22,
				ZIndex = 27,
			})
			b.Activated:Connect(function()
				pickEnemy(choice.id)
			end)
			b.Parent = list
		end
		box.Parent = shade
		picker = shade
	end

	restartButton.Activated:Connect(restart)
	enemyButton.Activated:Connect(openPicker)

	-- Shows the fight over a frame of the page. Called on every redraw: the same party carries on.
	local function show(target: GuiObject, team: Layout, given: Setup)
		local scene = Fields.preview() -- the battlefield of the latest fight
		if scene then
			ground.ImageContent = scene
		end
		for _, link in links do
			link:Disconnect()
		end
		slot = target
		local before = if stage.Visible then layout else nil -- only an edit while the page is open counts as joining
		layout = team
		setup = given
		enemy = Practice.enemy(enemy, given.stage, given.campaignDone) -- progress can only go up, but check anyway
		caption(enemyButton, "Enemy: " .. enemyName(enemy))
		local function follow()
			local corner = target.AbsolutePosition - gui.AbsolutePosition
			stage.Position = UDim2.fromOffset(corner.X, corner.Y)
			stage.Size = UDim2.fromOffset(target.AbsoluteSize.X, target.AbsoluteSize.Y)
		end
		links = {
			target:GetPropertyChangedSignal("AbsolutePosition"):Connect(follow),
			target:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow),
			-- The page went away. If a redraw replaced it, show() has been called again by then.
			target.Destroying:Connect(function()
				task.defer(function()
					if slot == target then
						stop()
					end
				end)
			end),
		}
		follow()
		if not stage.Visible then -- fades in with the rest of the page
			cover.BackgroundTransparency = 0
			TweenService:Create(cover, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
		end
		stage.Visible = true
		fit()

		local newKey = keyFor(team, given)
		if newKey ~= key then
			key = newKey
			local joined: { [string]: boolean }? = nil
			if before then
				local had = {}
				for _, row in { before.Front, before.Back } do
					for _, id in row do had[id] = true end
				end
				for _, row in { team.Front, team.Back } do
					for _, id in row do
						if not had[id] then
							joined = joined or {}
							;(joined :: any)[id] = true
						end
					end
				end
			end
			begin(team, joined)
		end
	end

	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled then
			stop()
		end
	end)

	return {
		show = show,
		stop = stop,
		mark = mark,
		unmark = unmark,
		aim = aim,
		shown = function(): boolean
			return stage.Visible
		end,
		restart = restart,
		-- The page's hint line, drawn again with the page. On phones it also shows what the note would.
		setCaption = function(line: TextLabel)
			said += 1
			hintLine, captionText, captionColor = line, line.Text, line.TextColor3
		end,
		pickEnemy = pickEnemy,
	}
end

return PracticeFight
