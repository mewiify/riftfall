-- Riftfall | the player's own team standing in the current chapter's scene, on the campaign hub page.
-- Earl, 2026-12-19: the party cards on the left of the campaign page give way to the team itself,
-- standing full body on the chapter's ground in battle rows (Front nearer the enemy, Back behind).
--
-- Light on phones: everything is built once and reused. A hero is only built when they join the
-- team, and moving them between rows or changing stage just moves them. Leaving the campaign page
-- hides the scene and pauses every idle loop; the heroes are let go after a short wait (at once on
-- the Summon page, which needs the image memory), and that frees their art unless a battle still
-- shows the same hero. Heroes use the same art as battle (HeroArt), so a hero already on the
-- battlefield costs no extra memory. Heroes without battle art stand as their card picture, or a
-- sketch card ("Art coming") when they have no art at all.
local UserInput = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local HeroArt = require(script.Parent:WaitForChild("HeroArt"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Settings = require(script.Parent:WaitForChild("Settings")) -- reducedMotion(): the player's choice, or the device's

local HubScene = {}

-- Example layout numbers, all in hub units (the hub canvas scales them to the screen).
local SIZE = Vector2.new(860, 560) -- the scene area on the left of the campaign page
local GROUND = { x = 0, y = 150, w = 640, h = 416 } -- the part of the 1024 x 576 chapter picture shown
-- A unit's card, matching the battle (BattleUI.client.luau): the body, its scale and where the feet are.
local CARD = Vector2.new(214, 250)
local FEET = 0.58
local BODY_SCALE = 1.5
local ACTOR_SCALE = 1.39 * 1.5
-- Where heroes stand, by how many share a row: {x, y} of the feet, as shares of the scene.
-- Front (nearer the enemy) on the right, Back on the left, as in battle. Rows of three zigzag
-- (the middle hero steps forward) so nobody stands right behind a neighbour.
local SPOTS = {
	Front = {
		{ { 0.74, 0.76 } },
		{ { 0.66, 0.64 }, { 0.86, 0.80 } },
	},
	Back = {
		{ { 0.30, 0.72 } },
		{ { 0.18, 0.62 }, { 0.40, 0.80 } },
		{ { 0.11, 0.60 }, { 0.28, 0.80 }, { 0.45, 0.60 } },
	},
}
local CROWD_SCALE = 0.88 -- heroes are drawn a little smaller once four or five share the scene
local IDLE_WAIT = 20 -- seconds a hidden scene keeps its heroes before letting them go

local function make(class: string, parent: Instance?, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

-- Phones and anyone who asked for less motion: heroes stand still in their first idle pose.
local function still(): boolean
	if Settings.reducedMotion() then
		return true
	end
	return UserInput.TouchEnabled and not UserInput.KeyboardEnabled
end

local CAPACITY = { Front = 2, Back = 3 } -- 2 front, 3 back

-- Where each hero's feet go, as shares of the scene, from a team {Front = ids, Back = ids}.
-- free = open team slots: each gets a spot named "+1", "+2"... in the first row with room.
function HubScene.spots(team: { Front: { string }, Back: { string } }, free: number?): { [string]: { x: number, y: number, row: string } }
	local out = {}
	local rows = { Front = table.clone(team.Front or {}), Back = table.clone(team.Back or {}) }
	for k = 1, free or 0 do
		local row = if #rows.Front < CAPACITY.Front then "Front" else "Back"
		table.insert(rows[row], "+" .. k)
	end
	for _, row in { "Front", "Back" } do
		local list = rows[row]
		local layout = SPOTS[row][math.min(#list, #SPOTS[row])]
		for i, id in list do
			local at = layout[math.min(i, #layout)]
			out[id] = { x = at[1], y = at[2], row = row }
		end
	end
	return out
end

export type Options = {
	team: { Front: { string }, Back: { string } },
	owned: { [string]: any },
	heroes: { [string]: any }, -- HeroData
	ground: Content?, -- the chapter picture (Battlefields), shared with the battle
	card: (parent: GuiObject, id: string, w: number, h: number) -> (), -- card art or sketch card
	tap: (button: GuiObject, id: string, list: { string }) -> (),
	free: number?, -- open team slots, drawn as empty spots on the ground
	add: (() -> ())?, -- tapping an empty spot
	x: number,
	y: number,
	z: number?,
}

function HubScene.new()
	local root: Frame? = nil
	local ground: ImageLabel? = nil
	local units: { [string]: { frame: TextButton, name: TextLabel, actor: any } } = {}
	local empties: { [string]: TextButton } = {}
	local addFn: (() -> ())? = nil
	local tapFn: ((GuiObject, string, { string }) -> ())? = nil
	local order: { string } = {}
	local token = 0 -- bumps on every show, so an old release timer does nothing
	local self = {}

	local function release()
		for id, u in units do
			u.frame:Destroy()
			units[id] = nil
		end
	end

	-- An open team slot: a faint ring on the ground with a plus. Cheap shapes only.
	local function empty(f: Frame, key: string): TextButton
		local b = make("TextButton", f, {
			Name = "Empty" .. key,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(CARD.X * 0.62, CARD.X * 0.62),
		})
		b.Activated:Connect(function()
			if addFn then
				addFn()
			end
		end)
		local ring = make("Frame", b, {
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.62),
			Size = UDim2.fromScale(1, 0.34),
			BackgroundColor3 = Color3.fromHex("101933"),
			BackgroundTransparency = 0.55,
		})
		make("UICorner", ring, { CornerRadius = UDim.new(0.5, 0) })
		make("UIStroke", ring, { Color = Color3.fromHex("FFDE93"), Thickness = 2, Transparency = 0.35 })
		make("TextLabel", b, {
			Name = "Plus",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.36),
			Size = UDim2.fromScale(0.5, 0.5),
			Font = Enum.Font.GothamBold,
			Text = "+",
			TextScaled = true,
			TextColor3 = Color3.fromHex("FFDE93"),
			TextStrokeTransparency = 0.4,
		})
		return b
	end

	local function build(parent: Instance, z: number)
		local f = make("Frame", parent, {
			Name = "TeamScene",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
			ZIndex = z,
			Active = false,
		})
		-- The chapter's ground, clear where the team stands and fading into the dimmed backdrop on every
		-- side: the picture fades top and bottom, the group around it fades left and right. The group only
		-- redraws when the chapter changes.
		local fade = make("CanvasGroup", f, {
			Name = "GroundFade",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
		})
		make("UIGradient", fade, {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.16, 0.1),
				NumberSequenceKeypoint.new(0.84, 0.1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
		ground = make("ImageLabel", fade, {
			Name = "Ground",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ScaleType = Enum.ScaleType.Stretch,
			ImageRectOffset = Vector2.new(GROUND.x, GROUND.y),
			ImageRectSize = Vector2.new(GROUND.w, GROUND.h),
			ZIndex = 1,
		})
		make("UIGradient", ground, {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0),
				NumberSequenceKeypoint.new(0.85, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
		f.Destroying:Once(function()
			if root == f then
				root, ground = nil, nil
				table.clear(units)
				table.clear(empties)
			end
		end)
		root = f
	end

	local function unit(f: Frame, id: string, opts: Options)
		local d = opts.heroes[id]
		local b = make("TextButton", f, {
			Name = "Hero" .. id,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, FEET),
			Size = UDim2.fromOffset(CARD.X, CARD.Y),
		})
		b.Activated:Connect(function()
			if tapFn then
				tapFn(b, id, order)
			end
		end)
		UIKit.icon("Shadow", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, FEET),
			Size = UDim2.fromScale(1.2, 0.2),
			ScaleType = Enum.ScaleType.Stretch,
		}).Parent = b
		local art = HeroArt[id]
		local actor = nil
		if art and art.ready ~= false and art.actor then
			-- Built exactly like a battle unit, so the hero looks the same here as in a fight.
			local body = make("Frame", b, {
				Name = "Body",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(0.7 * BODY_SCALE, 0.55 * BODY_SCALE),
				Position = UDim2.fromScale(0.5 - 0.35 * BODY_SCALE, FEET - 0.964 * 0.55 * BODY_SCALE),
			})
			local ok, made = pcall(art.actor, body, ACTOR_SCALE, still())
			if ok and made then
				actor = made
				local stage = body:FindFirstChild(id)
				if stage and stage:IsA("GuiObject") then
					stage.Position = UDim2.fromScale(0.5, 0.5 - (ACTOR_SCALE - 1.39) / 2)
				end
			else
				body:Destroy()
			end
		end
		if not actor then
			-- No battle art: the hero's card stands on the ground (a sketch card when there is no art yet).
			local w, h = CARD.X * 0.66, CARD.X * 0.66 * 1.5
			local holder = make("Frame", b, {
				Name = "Card",
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset((CARD.X - w) / 2, CARD.Y * FEET - h - 4),
				Size = UDim2.fromOffset(w, h),
			})
			local ok, err = pcall(opts.card, holder, id, w, h)
			if not ok then
				warn("Hub scene card for " .. id .. " unavailable", err)
			end
		end
		-- Names sit in one layer above every hero (ZIndex in the scene), so no hero covers another's name.
		local name = make("TextLabel", f, {
			Name = "Name" .. id,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(200, 60),
			Font = Enum.Font.GothamBold,
			RichText = true,
			TextScaled = false,
			TextWrapped = true, -- long names (Snowglobe Keeper) take two lines instead of running into a neighbour
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = Color3.fromHex("FFF8E9"),
			TextStrokeTransparency = 0.35,
			TextStrokeColor3 = Color3.fromHex("050C1D"),
			Text = d and d.name or id,
			ZIndex = 80,
		})
		b.Destroying:Once(function()
			name:Destroy()
		end)
		units[id] = { frame = b, name = name, actor = actor }
	end

	-- Puts the scene on the hub canvas for the campaign page and brings it up to date with the team.
	function self.show(parent: Instance, opts: Options)
		token += 1
		local z = opts.z or 1
		if not root or root.Parent == nil then
			if root then
				root:Destroy()
			end
			build(parent, z)
		end
		local f = root :: Frame
		f.Parent = parent
		f.ZIndex = z
		f.Position = UDim2.fromOffset(opts.x, opts.y)
		f.Visible = true
		local g = ground
		if g then
			if opts.ground then
				g.ImageContent = opts.ground
			end
			local holder = g.Parent
			if holder and holder:IsA("GuiObject") then
				holder.Visible = opts.ground ~= nil
			end
		end
		tapFn = opts.tap
		addFn = opts.add
		local free = math.max(0, opts.free or 0)
		local spots = HubScene.spots(opts.team, free)
		order = {}
		for _, row in { "Front", "Back" } do
			for _, id in opts.team[row] or {} do
				table.insert(order, id)
			end
		end
		for id, u in units do
			if not spots[id] then
				u.frame:Destroy()
				units[id] = nil
			end
		end
		for k = 1, math.max(free, #empties) do
			local key = "+" .. k
			local spot = spots[key]
			local b = empties[k]
			if spot and not b then
				b = empty(f, key)
				empties[k] = b
			end
			if b then
				b.Visible = spot ~= nil
				if spot then
					b.Position = UDim2.fromScale(spot.x, spot.y)
					b.ZIndex = 2 + math.floor(spot.y * 20)
				end
			end
		end
		-- Names are sized by how small the hub is drawn (phones, upright or not), so a name is never
		-- under about 15 real pixels. Example numbers.
		local holder = parent :: any
		local drawn = if holder:IsA("GuiObject") and holder.Size.X.Offset > 0 then holder.AbsoluteSize.X / holder.Size.X.Offset else 1
		local nameSize = math.clamp(math.ceil(15 / math.max(drawn, 0.05)), 28, 46)
		local levelSize = math.floor(nameSize * 0.78)
		local crowd = #order >= 4
		local cardSize = if crowd then UDim2.fromOffset(CARD.X * CROWD_SCALE, CARD.Y * CROWD_SCALE) else UDim2.fromOffset(CARD.X, CARD.Y)
		for id, spot in spots do
			if id:sub(1, 1) == "+" then
				continue
			end
			if not units[id] then
				unit(f, id, opts)
			end
			local u = units[id]
			u.frame.Visible = true
			u.frame.Position = UDim2.fromScale(spot.x, spot.y)
			u.frame.ZIndex = 2 + math.floor(spot.y * 20) -- lower heroes stand in front
			u.frame.Size = cardSize
			u.name.Visible = true
			u.name.TextSize = nameSize
			-- Room for a name on two lines plus the level. The block never goes below the scene, so it
			-- stays clear of the Edit party button under it.
			local width = 236 -- narrower than the gap between neighbours: long names wrap instead
			local block = nameSize * 2 + levelSize + 8
			u.name.Size = UDim2.fromOffset(width, block)
			local below = spot.y * SIZE.Y + cardSize.Y.Offset * 0.1
			local top = math.min(below, SIZE.Y - block)
			u.name.TextYAlignment = if top < below then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Top
			u.name.Position = UDim2.new(spot.x, 0, 0, math.floor(top))
			local h = opts.owned[id]
			local d = opts.heroes[id]
			local text = d and d.name or id
			if h and h.level then
				text ..= '\n<font size="' .. levelSize .. '" color="#FFDE93">Lv ' .. h.level .. "</font>"
			end
			u.name.Text = text
		end
	end

	-- Leaves the campaign page: hide, pause idle loops, and let the heroes go after a while.
	-- now = true lets them go at once (the Summon page needs the image memory).
	function self.hide(now: boolean?)
		if not root then
			return
		end
		root.Visible = false
		for _, u in units do
			u.frame.Visible = false -- the art modules skip their idle loop while their card is hidden
			u.name.Visible = false
		end
		token += 1
		local mine = token
		if now then
			release()
		else
			task.delay(IDLE_WAIT, function()
				if token == mine then
					release()
				end
			end)
		end
	end

	function self.destroy()
		token += 1
		if root then
			root:Destroy()
		end
		root, ground = nil, nil
		table.clear(units)
		table.clear(empties)
	end

	function self.root(): Frame?
		return root
	end

	return self
end

return HubScene
