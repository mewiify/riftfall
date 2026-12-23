--!strict
-- The Units page (team builder). Left: the party fights two training dummies (PracticeFight).
-- Right: every hero in a grid, and tapping one opens its unit card in the same place, so the
-- fight stays in view while reading. Heroes can be dragged into, around and out of the party. The hub (HubView) owns the data and hands over its drawing
-- helpers; this module only draws and calls back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared.Progression.Rules) :: any
local UnitFilter = require(Shared.Progression.UnitFilter)
local Heroes = require(Shared.Combat.HeroData) :: { [string]: any }
local Evolutions = require(Shared.Combat.Evolutions) :: any
local Effects = require(Shared.Combat.Effects)
local NewHeroes = require(Shared.Progression.NewHeroes)
local SavedTeams = require(Shared.Progression.SavedTeams)
local SeasonClock = require(Shared.Progression.SeasonClock)
local ChallengeTeam = require(Shared.Progression.ChallengeTeam)
local Campaign = require(Shared.Progression.Campaign) :: any
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Settings = require(script.Parent:WaitForChild("Settings")) -- reducedMotion(): the player's choice, or the device's
local SketchCard = require(script.Parent:WaitForChild("SketchCard"))
local Keywords = require(script.Parent:WaitForChild("Keywords"))
local Backstory = require(script.Parent:WaitForChild("Backstory"))
local PracticeFight = require(script:WaitForChild("PracticeFight"))
local DragDrop = require(script:WaitForChild("DragDrop"))

local pos = UDim2.fromOffset
local WHITE, GOLD = Color3.fromHex("FFF8E9"), Color3.fromHex("FFDE93")
local HEART = Color3.fromHex("E0464C")
local MINT, MIST = Color3.fromHex("92FFF1"), Color3.fromHex("CEDDF4")

local TEAMS = { { "team", "Campaign" }, { "towerTeam", "Tower" }, { "bossTeam", "Boss" }, { "duoTeam", "Duo" } }
local EVENT_TEAMS: { [string]: string } = { winterTeam = "Event", weeklyTeam = "Weekly" } -- edited from their own pages, not with the arrows
local OPEN = { towerTeam = "towerOpen", bossTeam = "bossOpen", duoTeam = "duoOpen" }

local TeamBuilder = {}

-- The red NEW tag on heroes from the latest update (NewHeroes). Used on the unit tiles, the unit card and the
-- Summon page's featured heroes.
function TeamBuilder.newTag(parent: Instance, x: number, y: number, w: number, h: number, z: number): TextLabel
	local tag = UIKit.label({
		Name = "New",
		Text = "NEW",
		Position = pos(x, y),
		Size = pos(w, h),
		ZIndex = z,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex("E0464C"),
		TextColor3 = WHITE,
		MaxText = 100,
	})
	UIKit.corner(0.35).Parent = tag
	tag.Parent = parent
	return tag
end

-- ui: HubView's drawing helpers. gui: its screen. speed(): the battle speed setting.
-- pick(id): a hero was tapped in the practice fight.
function TeamBuilder.new(ui: any, gui: ScreenGui, speed: () -> number, pick: (string) -> ())
	local drag: any
	local fight = PracticeFight.new({
		gui = gui,
		speed = speed,
		pick = function(id: string)
			if not drag.dragged() then
				pick(id)
			end
		end,
		grab = function(id: string, input: InputObject)
			drag.begin(id, input)
		end,
	})

	-- Draws a hero's tile into a 129 x 139 box.
	local function tile(b: GuiObject, id: string)
		local d = Heroes[id]
		if ui.hasPicture("Tile" .. id) then
			ui.picture(b, "Tile" .. id, 0, 0, 129, 139, 1)
			ui.label(b, d.name, 9, 102, 111, 21, WHITE).TextStrokeTransparency = 0.5
		else
			ui.picture(b, "Token" .. d.rarity, 0, 0, 129, 139, 1)
			SketchCard.draw(b, d.rarity, { x = 8, y = 6, w = 113, h = 92, z = 1, tag = false })
			ui.label(b, d.name, 9, 98, 111, 23, WHITE)
		end
	end

	-- A heart drawn from a turned square and two circles (the fonts have no heart of their own). size = its width.
	local function heart(p: GuiObject, x: number, y: number, size: number, color: Color3, z: number)
		local side = size * 0.586 -- square side and circle width that together are `size` wide
		local function part(cx: number, cy: number, turn: number): Frame
			local f = ui.frame(p, "Heart", x + cx - side / 2, y + cy - side / 2, side, side, z)
			f.BackgroundTransparency, f.BackgroundColor3, f.Rotation = 0, color, turn
			return f
		end
		local reach = side * 0.3536 -- from the square's middle to the middle of its upper edges
		local middle = side / 2 + reach
		part(size / 2, middle, 45)
		for _, way in { -1, 1 } do
			UIKit.corner(0.5).Parent = part(size / 2 + way * reach, middle - reach, 0)
		end
	end

	-- Dragging heroes -----------------------------------------------------------------------

	local now: any = nil -- what the page shows, as last handed to paint
	local roster: Frame? = nil -- the hero grid while it is open
	local targets: { any }? = nil -- where the hero being dragged can go

	local function find(draft: any, id: string): (string?, number?)
		for _, row in { "Front", "Back" } do
			local at = table.find(draft[row], id)
			if at then
				return row, at
			end
		end
		return nil, nil
	end

	-- Every place the hero can go, each with the party it would make.
	local function targetsFor(id: string): { any }
		local draft = now.draft
		local from, at = find(draft, id)
		local list = {}
		local function offer(target: any, change: (any) -> ())
			local team = { Front = table.clone(draft.Front), Back = table.clone(draft.Back) }
			change(team)
			if Rules.validTeam(team, now.owned, now.state.slots, true) then
				target.team = team
				table.insert(list, target)
			end
		end
		for _, row in { "Front", "Back" } do
			for i, other in draft[row] do
				if other ~= id then
					offer({ hero = other, label = "Swap with " .. Heroes[other].name }, function(team)
						team[row][i] = id
						if from then
							team[from][at] = other
						end
					end)
				end
			end
			if row ~= from then
				offer({ row = row, label = row .. " row" }, function(team)
					if from then
						table.remove(team[from], at)
					end
					table.insert(team[row], id)
				end)
			end
		end
		return list
	end

	drag = DragDrop.new({
		gui = gui,
		draw = tile,
		shown = fight.shown,
		scale = function(): number
			return (now.right :: Frame).AbsoluteSize.X / (now.right :: Frame).Size.X.Offset
		end,
		aim = function(id: string, point: Vector2): any
			if not targets then
				targets = targetsFor(id)
				fight.mark(targets)
			end
			local best = fight.aim(targets, point)
			local from, at = find(now.draft, id)
			if not best and from and roster and roster.Parent then -- back to the roster: leaves the party
				local corner = point - roster.AbsolutePosition
				if corner.X >= 0 and corner.Y >= 0 and corner.X <= roster.AbsoluteSize.X and corner.Y <= roster.AbsoluteSize.Y then
					local team = { Front = table.clone(now.draft.Front), Back = table.clone(now.draft.Back) } :: any
					table.remove(team[from], at)
					return { label = "Remove", team = team }
				end
			end
			return best
		end,
		done = function()
			targets = nil
			fight.unmark()
		end,
		drop = function(_id: string, target: any)
			now.fill(target.team)
		end,
	})

	local function partyOrder(draft: any): { string }
		local list = table.clone(draft.Front)
		table.move(draft.Back, 1, #draft.Back, #list + 1, list)
		return list
	end

	-- Two columns like a small table: who stands in each row, and what that row gives.
	local function rowTable(box: Frame, draft: any)
		for i, row in { "Back", "Front" } do
			local x = 60 + (i - 1) * 333
			local title = if row == "Back"
				then "Back Row +" .. math.round(Heroes.Herbalist.rowBuff.Back.atk * 100) .. "% Attack"
				else "Front Row +" .. math.round(Heroes.Guard.rowBuff.Front.hp * 100) .. "% HP"
			ui.label(box, title, x + 8, 122, 307, 28, GOLD, true)
			for n = 1, Rules.MAX_BACK do
				local line = ui.frame(box, "Line", x, 158 + (n - 1) * 92, 323, 2, 2)
				line.BackgroundColor3 = MIST
				line.BackgroundTransparency = 0.7
				local id = draft[row][n]
				if id then
					local d = Heroes[id]
					local y = 164 + (n - 1) * 92
					if ui.hasPicture("Tile" .. id) then
						ui.picture(box, "Tile" .. id, x + 6, y, 75, 81, 3)
					else
						ui.picture(box, "Token" .. d.rarity, x + 6, y, 75, 81, 3)
						SketchCard.draw(box, d.rarity, { x = x + 11, y = y + 5, w = 65, h = 71, z = 3, tag = false })
					end
					local helped = d.rowBuff[row] ~= nil
					ui.label(box, d.name, x + 94, y + (if helped then 26 else 14), 220, 28, if helped then WHITE else MIST, true)
					if not helped then
						ui.label(box, "No bonus in this row", x + 94, y + 46, 220, 20, MIST, true)
					end
				end
			end
		end
	end

	-- Left: the party ---------------------------------------------------------------------

	local STRIP = 84 -- height of the next stage's enemies under the campaign party

	local function party(p: Frame, c: any, space: number)
		local draft = c.draft
		local daily = c.challenge -- the Daily Challenge: its own heroes and enemies, no saved teams
		-- The campaign's next stage (while there is one left to beat), or the challenge's enemies.
		local foes: any = if daily then { enemies = daily.enemies, scale = daily.enemyPower }
			elseif c.which == "team" and not c.state.campaignDone then Campaign[c.state.stage]
			else nil
		local fieldHeight = if foes then space - STRIP else space
		local page = 1
		for i, team in TEAMS do
			if team[1] == c.which then
				page = i
			end
		end
		local count = #draft.Front + #draft.Back
		local mode, number = EVENT_TEAMS[c.which] or TEAMS[page][2], c.state.teamNumber[c.which] or 1
		ui.label(p, if daily then "DAILY CHALLENGE" else string.upper(mode) .. (if c.pass or number > 1 then "   •   TEAM " .. number else "") .. (if c.dirty then "   •   UNSAVED" else ""), 20, 2, 560, 24, GOLD, true)
		ui.label(p, if daily then daily.name else "Your party", 19, 32, if daily then 555 else 290, 51, WHITE, true, true)
		-- The mode's saved teams: 1 is everyone's, 2 and 3 come with the Rift Pass (Earl, 2026-12-22).
		for n = 1, if daily then 0 else SavedTeams.COUNT do
			local open, on = c.pass or n == 1 or n == number, n == number
			local b = ui.hit(p, "SavedTeam" .. n, 324 + (n - 1) * 86, 26, 80, 55, function()
				if on then
					return
				elseif not open then
					c.modal("Team " .. n, "Rift Pass owners keep 3 saved teams for every mode and switch between them here. The Rift Pass is in the Shop.")
				else
					c.useTeam(n)
				end
			end)
			ui.picture(b, if on then "Tab_on" else "Tab_off", 0, 0, 80, 55, 1)
			if open then
				ui.label(b, n, 10, 12, 60, 30, if on then MINT else MIST)
			else
				ui.icon(b, "Lock", 25, 12, 30)
			end
		end
		ui.picture(p, "Coin_bar", 590, 28, 149, 51, 2)
		ui.label(p, count .. " / " .. c.state.slots, 590, 37, 149, 30, MINT)
		local help = ui.hit(p, "Help", 757, 18, 84, 76, function()
			c.modal(
				if daily then "Daily Challenge" else "Your party",
				if daily then "Beat today's enemies with 5 of today's 10 heroes: 2 in front and 3 in back. Everyone gets the same heroes at the same power, owned or not. Drag a hero onto the field, onto another hero to swap them, or back to the list to remove them. Tap a hero or an enemy to read what they do. The fight plays itself with Smart Auto, so your choice is the team."
				else "Your party practices on the dummies, so you can see how their effects work together. Use the buttons over the fight to restart it, pick a stage you have cleared to practice against (no rewards), or swap to another saved team. Drag a hero into your party, onto another hero to swap them, or back to the roster to remove them. Tap any hero to read about them, and tap the heart on their card to keep them at the top of the list. Save your party before leaving."
			)
		end)
		ui.picture(help, "Help", 12, 8, 58, 58, 1)

		local slot = ui.frame(p, "Practice", 15, 98, 830, fieldHeight, 1)
		local mult = {}
		local health, attack = 0, 0
		for _, id in partyOrder(draft) do
			local d = Heroes[id]
			local row = if table.find(draft.Front, id) then "Front" else "Back"
			local buff = d.rowBuff[row] or {}
			mult[id] = c.owned[id].mult
			health += math.floor(d.hp * mult[id] * (1 + (buff.hp or 0)))
			attack += math.floor(d.atk * mult[id] * (1 + (buff.atk or 0)))
		end

		local y = 98 + fieldHeight + 12
		-- Who waits on the next campaign stage, so the party can be built against them (Earl, 2026-12-22).
		if foes then
			ui.label(p, if daily then "TODAY'S ENEMIES" else "NEXT STAGE", 30, y + 4, 200, 24, GOLD, true)
			ui.label(p, foes.name or "Tap one to read it", 30, y + 30, 200, if daily then 26 else 36, if daily then MIST else WHITE, true, not daily)
			ui.enemies(p, ui.rowList(foes.enemies), 240, y, 600, foes, c.state.stage, STRIP - 12)
			y += STRIP
		end
		local hint = if daily and daily.solved then "You beat today's challenge."
			elseif daily and count < c.state.slots then count .. " of " .. c.state.slots .. " picked. You need 2 in front and 3 in back."
			elseif count < c.state.slots
			then "You have room for " .. (c.state.slots - count) .. " more. Drag a hero in, or tap one to read about them."
			else "Drag a hero onto another to swap them. Tap one to read about them."
		ui.label(p, hint, 30, y, 800, 26, MIST)
		y += 40

		local function turn(step: number)
			local target = TEAMS[(page - 1 + step) % #TEAMS + 1]
			local open = OPEN[target[1]]
			if open and not c.state[open] then
				c.modal(target[2] .. " locked", "Open Modes to see how to unlock this team.")
				return
			end
			c.heading(if step > 0 then 1 else -1) -- which way the page slides
			c.nav("units", target[1])
		end
		-- Swap team (practice toolbar): the next saved team that is open, if there is one.
		local swapTo: number? = nil
		for step = 1, if daily then 0 else #TEAMS - 1 do
			local open = OPEN[TEAMS[(page - 1 + step) % #TEAMS + 1][1]]
			if not open or c.state[open] then
				swapTo = step
				break
			end
		end
		fight.show(slot, draft, {
			owned = c.owned,
			slots = c.state.slots,
			stage = c.state.stage,
			campaignDone = c.state.campaignDone,
			swap = if swapTo then function()
				turn(swapTo :: number)
			end else nil,
			swapName = if swapTo then TEAMS[(page - 1 + swapTo) % #TEAMS + 1][2] .. " team" else nil,
		})
		if not daily then
			ui.picture(p, "Coin_bar", 23, y + 3, 193, 69, 2)
			ui.arrow(p, "PreviousTeam", 12, y - 4, false, function()
				turn(-1)
			end)
			ui.label(p, page .. " / " .. #TEAMS, 75, y + 21, 88, 30)
			ui.arrow(p, "NextTeam", 148, y - 4, true, function()
				turn(1)
			end)
		end
		ui.chip(p, "HP", ui.num(health), if daily then 23 else 226, y + 7, 178)
		ui.chip(p, "ATK", ui.num(attack), if daily then 204 else 407, y + 7, 157)
		ui.action(p, "Bonus", "Row bonuses", "Info", 571, y, 270, 76, function()
			c.modal("Row bonuses", "", nil, nil, nil, function(box: Frame)
				rowTable(box, draft)
			end)
		end)
	end

	-- Right: the hero grid ------------------------------------------------------------------

	-- "Star up all": every star-up the copies and gold allow, after one question (Rules.starUpAll).
	local function starUpAll(p: Frame, c: any)
		local preview = {}
		for id, h in c.owned do
			preview[id] = { stars = h.stars, dupes = h.dupes }
		end
		local steps, copies, gold = Rules.starUpAll(preview, (c.state and c.state.gold) or 0)
		local count = 0
		for _, s in steps do
			count += s.to - s.from
		end
		local b = ui.action(p, "StarUpAll", "Star up all", "StarUp", 24, 0, 330, 86, if count > 0
			then function()
				local names = {}
				for _, s in steps do
					table.insert(names, Heroes[s.id].name .. " " .. s.to .. "★")
				end
				local text = count .. (if count == 1 then " star-up" else " star-ups") .. " using " .. copies .. (if copies == 1 then " copy" else " copies")
					.. (if gold > 0 then " and " .. ui.num(gold) .. " Gold" else "") .. ":\n" .. table.concat(names, ", ")
				c.modal("Star up all?", text, "Star up all", function()
					if c.change("starUp", { all = true }) then
						c.modal("Starred up", (text:gsub("^.-:\n", count .. (if count == 1 then " star-up: " else " star-ups: "))))
					end
				end)
			end
			else nil, "Gold")
		if count > 0 then -- how many star-ups are waiting
			local badge = ui.frame(b, "Count", 282, -8, 44, 44)
			badge.BackgroundColor3 = Color3.fromHex("E0464C")
			badge.BackgroundTransparency = 0
			badge.ZIndex = 8
			UIKit.make("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = badge
			local n = ui.label(badge, tostring(count), 0, 7, 44, 30, WHITE)
			n.ZIndex = 9
		end
	end

	local function note(p: GuiObject, text: string, y: number, h: number, color: Color3): TextLabel
		local l = ui.label(p, text, 78, y, 596, h, color, true)
		l.TextScaled, l.TextWrapped, l.TextSize = false, true, 26
		return l
	end

	local function filterBar(p: Frame, c: any)
		ui.action(p, "Index", if c.all then "Owned" else "Index", "Index", 475, 25, 192, 69, c.toggleAll)
		local filters: UnitFilter.Filters = c.filters
		-- Row tabs, then Filter and Sort buttons that both open one popup (like the unit inventory in tower defense
		-- games): classes and rarities switch on and off, several at once, and the sort order is picked there.
		for i, key in UnitFilter.ROWS do
			local b = ui.hit(p, "Filter" .. key, 70 + (i - 1) * 132, 102, 132, 63, function()
				c.filterBy("row", key)
			end)
			ui.picture(b, if filters.row == key then "Tab_on" else "Tab_off", 0, 0, 132, 63, 1)
			ui.label(b, key, 5, 13, 122, 30, if filters.row == key then MINT else MIST)
		end
		local function chips(box: Frame, title: string, y: number, list: { string }, on: (string) -> boolean, tap: (string) -> ())
			ui.label(box, title, 60, y, 300, 30, GOLD, false, true)
			local w = if #list > 4 then 124 else 154
			for i, value in list do
				local b = ui.hit(box, title .. value, 60 + (i - 1) * (w + (if #list > 4 then 7 else 10)), y + 36, w, 56, function()
					tap(value)
				end)
				ui.picture(b, if on(value) then "Tab_on" else "Tab_off", 0, 0, w, 56, 1)
				ui.label(b, value, 6, 13, w - 12, 28, if on(value) then MINT else MIST)
			end
		end
		local function popup()
			c.modal("Filter and sort", "", nil, nil, nil, function(box: Frame)
				chips(box, "Sort by", 116, UnitFilter.SORTS, function(v)
					return filters.sort == v
				end, function(v)
					c.filterBy("sort", v)
				end)
				chips(box, "Class", 222, UnitFilter.CLASSES, function(v)
					return filters.classes[v] == true
				end, function(v)
					UnitFilter.toggle(filters.classes, v)
					c.filterBy()
				end)
				chips(box, "Rarity", 328, UnitFilter.RARITIES, function(v)
					return filters.rarities[v] == true
				end, function(v)
					UnitFilter.toggle(filters.rarities, v)
					c.filterBy()
				end)
				if UnitFilter.count(filters) > 0 then
					ui.action(box, "ClearFilters", "Clear", "Remove", 540, 32, 180, 62, function()
						UnitFilter.clear(filters)
						c.filterBy()
					end)
				end
			end)
		end
		local active = UnitFilter.count(filters) > 0
		local fb = ui.hit(p, "FilterButton", 472, 102, 104, 63, popup)
		ui.picture(fb, if active then "Tab_on" else "Tab_off", 0, 0, 104, 63, 1)
		ui.label(fb, UnitFilter.caption(filters), 6, 15, 92, 26, if active then MINT else MIST)
		local sb = ui.hit(p, "SortButton", 578, 102, 104, 63, popup)
		ui.picture(sb, "Tab_off", 0, 0, 104, 63, 1)
		ui.label(sb, "By " .. string.lower(filters.sort), 6, 15, 92, 26, MIST)
	end

	local function grid(p: Frame, c: any)
		local owned, daily = c.owned, c.challenge
		local filters: UnitFilter.Filters = c.filters
		ui.picture(p, "Roster_panel", 24, 0, 693, 752, 1)
		ui.label(p, if daily then "Today's heroes" elseif c.all then "Hero index" else "Roster", 78, 36, 363, 46, WHITE, true, true)
		if not daily then
			filterBar(p, c)
		elseif daily.trait then
			note(p, daily.trait.name .. ": " .. daily.trait.text, 92, 82, GOLD)
		end
		if daily and daily.solved then
			ui.label(p, "Done for today", 78, 270, 596, 56, MINT, false, true)
			ui.label(p, "A new Daily Challenge comes tomorrow.", 78, 340, 596, 32, WHITE)
			local clock = ui.label(p, "", 78, 384, 596, 28, MIST)
			task.spawn(function()
				repeat
					clock.Text = "New day in " .. SeasonClock.format(daily.resetAt - os.clock())
					task.wait(30)
				until not clock.Parent
			end)
			return
		end
		-- Heroes in the party being edited come first (Gabr: equipped units at the top, not scattered), then favorites.
		local ids = UnitFilter.list(Heroes, owned, c.all, filters, UnitFilter.equipped(c.draft), c.state.favorites)
		local mine = {} -- what the arrows on a card step through
		for _, id in ids do
			if owned[id] then
				table.insert(mine, id)
			end
		end
		-- Five heroes across, like the five party slots (Gabr). Tiles are drawn at 129 x 139 and scaled down to fit.
		local ACROSS, FIT = 5, 0.868
		local STEP_X, STEP_Y = 120, 129
		local list = ui.make("ScrollingFrame", p, "Roster", 5, {
			Position = pos(70, 182),
			Size = pos(612, if daily then 258 else 438),
			CanvasSize = pos(0, math.max(0, math.ceil(#ids / ACROSS) * STEP_Y - 8)),
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = MINT,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		for i = 1, if daily then #ids else math.max(ACROSS * 3, #ids) do
			local id = ids[i]
			local x, y = (i - 1) % ACROSS * STEP_X + 2, math.floor((i - 1) / ACROSS) * STEP_Y
			if not id then
				ui.picture(list, "Empty_slot", x, y, 112, 121, 1)
				ui.icon(list, "Lock", x + 37, y + 37, 45)
				continue
			end
			local d = Heroes[id]
			local b = ui.hit(list, "Tile" .. id, x, y, 129, 139, if owned[id]
				then function()
					if not drag.dragged() then
						c.select(id, mine)
					end
				end
				else nil)
			UIKit.make("UIScale", { Scale = FIT }).Parent = b
			tile(b, id)
			if owned[id] then
				b.InputBegan:Connect(function(input)
					drag.begin(id, input, list)
				end)
			end
			if table.find(c.draft.Front, id) or table.find(c.draft.Back, id) then
				ui.picture(b, "Selected_tile", 0, 0, 129, 139, 6)
			end
			if owned[id] then
				UIKit.classTag(d.class, { Position = pos(7, 7), Size = pos(62, 22), ZIndex = 7, MaxText = 100 }).Parent = b
			else -- heroes the player does not own are blacked out and cannot be opened
				local cover = ui.frame(b, "Unknown", 0, 0, 129, 139, 6)
				cover.BackgroundColor3 = Color3.new(0, 0, 0)
				cover.BackgroundTransparency = 0.08
				UIKit.make("UICorner", { CornerRadius = UDim.new(0, 16) }).Parent = cover
				ui.icon(b, "Lock", 41, 46, 47).ZIndex = 7
			end
			if owned[id] and c.state.favorites[id] then
				heart(b, 95, 33, 28, WHITE, 7)
				heart(b, 98, 36, 22, HEART, 8)
			end
			if NewHeroes.isNew(id, workspace:GetServerTimeNow()) then -- heroes from the latest update (Update 1)
				TeamBuilder.newTag(b, 70, 7, 52, 22, 8)
			end
		end
		list.CanvasPosition = Vector2.new(0, c.scroll)
		list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			c.scrolled(list.CanvasPosition.Y)
		end)
		if daily then
			note(p, "Every hero here has the same power today, even ones you don't own. The fight plays itself with Smart Auto: your choice is the team.", 460, 150, MIST)
		end
		local campaign = c.which == "team" -- only the campaign party has auto-fill
		if campaign then
			ui.action(p, "AutoFill", "Auto-fill", "AutoFill", 64, 639, 200, 79, function()
				c.fill(Rules.autoFill(owned, c.state.slots))
			end)
		end
		ui.action(p, "ClearParty", "Remove all", "Remove", if campaign then 268 else 64, 639, if campaign then 200 else 265, 79, if #c.draft.Front + #c.draft.Back > 0
			then function()
				c.fill({ Front = {}, Back = {} })
			end
			else nil)
		if daily then
			ui.action(p, "ChallengeFight", "Fight!", "Attack", 357, 639, 310, 79, if ChallengeTeam.ready(c.draft) then c.fight else nil, "Gold")
			return
		end
		ui.action(p, "SaveParty", "Save party", "Confirm", if campaign then 472 else 357, 639, if campaign then 208 else 310, 79, c.save, "Gold")
	end

	-- Right: one hero's unit card -------------------------------------------------------------

	-- A single movable Portrait lets HubView animate the whole card out of a roster tile.
	local function panel(parent: Instance, name: string, x: number, y: number, w: number, h: number,
		z: number, radius: number, color: Color3, rim: Color3?, thickness: number?, transparency: number?): Frame
		local f = ui.frame(parent, name, x, y, w, h, z)
		f.BackgroundTransparency, f.BackgroundColor3 = 0, color
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, radius)
		if rim then
			local edge = Instance.new("UIStroke")
			edge.Color, edge.Thickness = rim, thickness or 2
			edge.Transparency, edge.Parent = transparency or 0, f
		end
		return f
	end

	local function gradient(p: Frame, top: Color3, bottom: Color3): UIGradient
		local g = Instance.new("UIGradient")
		g.Rotation, g.Color, g.Parent = 90, ColorSequence.new(top, bottom), p
		return g
	end

	local ink = Color3.fromHex("100F29")
	local navy = Color3.fromHex("202544")
	local brass = Color3.fromHex("BA884D")
	local ivory = Color3.fromHex("FFF1BE")

	local function animateSweep(target: TextLabel, sweep: UIGradient)
		sweep.Rotation = 12
		sweep.Offset, sweep.Parent = Vector2.new(-0.78, 0), target
		local tween = TweenService:Create(sweep, TweenInfo.new(3.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), {
			Offset = Vector2.new(0.78, 0),
		})
		target.Destroying:Once(function()
			tween:Cancel()
			tween:Destroy()
		end)
		tween:Play()
	end

	-- Active abilities can have no effect keywords. Give their names the same slow sweep.
	local function abilityShimmer(title: TextLabel)
		if Settings.reducedMotion() then
			return
		end
		title.TextColor3 = Color3.new(1, 1, 1)
		local sweep = Instance.new("UIGradient")
		sweep.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ivory),
			ColorSequenceKeypoint.new(0.35, ivory),
			ColorSequenceKeypoint.new(0.46, GOLD),
			ColorSequenceKeypoint.new(0.53, WHITE),
			ColorSequenceKeypoint.new(0.67, ivory),
			ColorSequenceKeypoint.new(1, ivory),
		})
		animateSweep(title, sweep)
	end

	-- Match the original wrapping exactly. The second pass only paints the underlined
	-- words, so the effect colours and tooltip hit targets stay on the original label.
	local function shimmer(label: TextLabel)
		if Settings.reducedMotion() then
			return
		end
		local hidden = '<font transparency="1">'
		local mask, count = label.Text:gsub('<font color="#%x+"><u>(.-)</u></font>', '</font><u>%1</u>' .. hidden)
		if count == 0 then
			return
		end
		local shine = label:Clone()
		shine.Name = "KeywordLight"
		shine.Text = hidden .. mask .. "</font>"
		shine.TextColor3 = Color3.new(1, 1, 1)
		shine.Position, shine.Size = pos(0, 0), UDim2.fromScale(1, 1)
		shine.Active, shine.Selectable = false, false
		shine.Parent = label

		local sweep = Instance.new("UIGradient")
		sweep.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.39, 1),
			NumberSequenceKeypoint.new(0.5, 0.52),
			NumberSequenceKeypoint.new(0.61, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		animateSweep(shine, sweep)
	end

	local function bold(label: TextLabel)
		local font = label.FontFace
		label.FontFace = Font.new(font.Family, Enum.FontWeight.Bold, font.Style)
	end

	local function skills(face: Frame, d: any, stars: number, c: any, accent: Color3)
		local entries: { any } = { { id = d.passive.id, text = Effects.passiveText(d.passive, stars) } }
		for _, ability in d.abilities do
			table.insert(entries, ability)
		end
		-- Heroes without active abilities still have a normal attack.
		table.insert(entries, { name = "Normal attack", text = "Deals 100% of ATK." })
		local compact = gui.AbsoluteSize.Y < 600
		local size = if compact then 28 else 21
		local list = ui.make("ScrollingFrame", face, "Skills", 7, {
			Position = pos(17, 450),
			Size = pos(432, 344),
			ScrollBarThickness = 0,
			ScrollBarImageColor3 = accent,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		local at = 0
		for i, skill in entries do
			local title = if i == 1 then "Passive" else skill.name
			local key = if i == 1 then skill.id elseif i == #entries then "ATK" else UIKit.abilityKey(skill.id)
			local font = if i == #entries then Enum.Font.BuilderSansMedium else Enum.Font.BuilderSansBold
			local textHeight = TextService:GetTextSize(skill.text, size, font, Vector2.new(if compact then 314 else 335, 3000)).Y + (if compact then 12 else 5)
			local rowHeight = math.max(76, 42 + textHeight)
			local row = ui.hit(list, "Skill" .. i, 2, at + 2, 420, rowHeight, function()
				c.modal(title, Keywords.explain(skill.text), nil, nil, true)
			end)
			local plate = panel(row, "Band", 0, 0, 420, rowHeight, 1, 16, ink, accent, 1, 0.55)
			plate.BackgroundTransparency = 0.14
			ui.picture(row, "Skill_slot", 5, 10, 62, 62, 2)
			ui.icon(row, key, 13, 18, 46)
			local heading = ui.label(row, title, 70, 6, if skill.cooldown then 224 else 335, 29, ivory, true, true)
			bold(heading)
			if i > 1 and i < #entries then
				abilityShimmer(heading)
			end
			if skill.cooldown then
				ui.label(row, "Every " .. skill.cooldown .. " turns", 298, 9, 111, 22, accent)
			end
			local text = ui.label(row, "", 70, 39, 341, textHeight, WHITE, true)
			text.Font = font
			text.TextScaled, text.TextWrapped, text.RichText = false, true, true
			text.TextSize, text.TextYAlignment = size, Enum.TextYAlignment.Top
			text.Text = Keywords.mark(skill.text)
			shimmer(text)
			Keywords.attach(text)
			at += rowHeight + 8
		end
		local total = at - 4
		list.CanvasSize = pos(0, total)
		-- Native scrollbars fade on touch. Keep a narrow position marker in the card gutter.
		if total > 344 then
			local track = panel(face, "Track", 444, 452, 5, 340, 8, 2, navy)
			local length = math.floor(340 * 344 / total)
			local thumb = panel(track, "PositionMarker", 0, 0, 5, length, 1, 2, accent)
			list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				local travel = math.max(1, list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y)
				thumb.Position = pos(0, (340 - length) * math.clamp(list.CanvasPosition.Y / travel, 0, 1))
			end)
		end
	end

	local function portraitCard(p: Frame, c: any, d: any, h: any)
		local id = c.detail
		local accent = ui.colors[d.rarity] or GOLD
		local face = panel(p, "Portrait", 4, 5, 466, 866, 2, 29, Color3.new(1, 1, 1), ink, 3)
		local metal = gradient(face, ivory, brass)
		metal.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ivory), ColorSequenceKeypoint.new(0.17, brass),
			ColorSequenceKeypoint.new(0.44, GOLD), ColorSequenceKeypoint.new(0.72, brass),
			ColorSequenceKeypoint.new(1, ivory),
		})
		local art = panel(face, "Artwork", 10, 10, 446, 846, 1, 21, ink, accent, 3)
		-- The shared 256 x 522 portrait has its own rim and pointed tip. Sample the interior
		-- at its original aspect, with the common eye line above the first skill.
		local hasArt = ui.hasPicture("Card" .. id)
		if hasArt then
			local image = ui.picture(art, "Card" .. id, 23, 0, 400, 700, 1)
			image.ImageRectOffset, image.ImageRectSize = Vector2.new(8, 35), Vector2.new(240, 420)
			local edges = Instance.new("UIGradient")
			edges.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.11, 0),
				NumberSequenceKeypoint.new(0.89, 0), NumberSequenceKeypoint.new(1, 1),
			})
			edges.Parent = image
		elseif ui.hasPicture("Tile" .. id) then
			ui.picture(art, "Tile" .. id, 20, 44, 406, 440, 1)
		else
			SketchCard.draw(art, d.rarity, { x = 0, y = 0, w = 446, h = 490, z = 1, corner = 21, tag = false })
		end
		local shade = panel(art, "Shade", 0, 345, 446, 501, 3, 21, ink)
		gradient(shade, WHITE, WHITE).Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.66, 0), NumberSequenceKeypoint.new(1, 0),
		})
		local ribbon = panel(face, "Nameplate", 42, 19, 406, 87, 3, 15, ink)
		ribbon.BackgroundTransparency = 0.1
		bold(ui.label(ribbon, d.name, 81, 4, 309, 48, WHITE, true, true))
		ui.label(ribbon, string.upper(d.rarity .. "   /   " .. d.class), 82, 54, 220, 24, accent, true)
		ui.label(ribbon, "Lv. " .. h.level, 302, 54, 93, 24, GOLD)
		if NewHeroes.isNew(id, workspace:GetServerTimeNow()) then -- heroes from the latest update (Update 1)
			TeamBuilder.newTag(ribbon, 330, -13, 66, 28, 18)
		end
		local seal = panel(face, "Health", 14, 14, 99, 99, 5, 50, Color3.new(1, 1, 1), GOLD, 5)
		gradient(seal, Color3.fromHex("9E434B"), Color3.fromHex("3D1427"))
		ui.label(seal, ui.num(math.floor(d.hp * h.mult)), 6, 13, 87, 39, WHITE, false, true)
		ui.label(seal, "HP", 10, 53, 79, 29, ivory)
		for i = 1, h.stars do
			local y = 122 + (i - 1) * 46
			local shadow = ui.picture(face, "Star", 13, y - 1, 52, 52, 4)
			shadow.ImageColor3, shadow.ImageTransparency = ink, 0.22
			ui.picture(face, "Star", 16, y, 46, 46, 5)
		end
		for i, stat in { { "ATK", math.floor(d.atk * h.mult) }, { "SPD", d.spd } } do
			local y = 126 + (i - 1) * 96
			local badge = panel(face, stat[1], 377, y, 67, 67, 4, 9, navy, ivory, 3)
			badge.Rotation = 45
			ui.icon(face, stat[1], 393, y - 3, 36)
			ui.label(face, ui.num(stat[2]), 379, y + 32, 63, 24, WHITE).TextStrokeTransparency = 0.35
		end
		-- The heart pins the hero to the top of the Units page.
		if not c.challenge then
			local pinned = c.state.favorites[id] == true
			local pin = ui.hit(face, "Favorite", 372, 312, 78, 78, function()
				c.change("favorite", { id = id, on = not pinned })
			end, 8)
			heart(pin, 10, 11, 58, if pinned then WHITE else ivory, 1)
			heart(pin, 15, 16, 48, if pinned then HEART else navy, 2)
		end
		if hasArt then
			local open = ui.hit(face, "Showcase", 14, 111, 438, 335, function()
				c.preview(id)
			end, 6)
			local preview = panel(open, "Preview", 274, 289, 150, 44, 1, 20, ink, GOLD, 1)
			preview.BackgroundTransparency = 0.18
			ui.icon(preview, "Preview", 7, 5, 34)
			ui.label(preview, "Preview", 45, 8, 94, 27, WHITE)
		end
		local kit = if h.evo then Evolutions.def(d, id .. "." .. h.evo) else d
		skills(face, kit, h.stars, c, accent)

		-- Keep the row bonus in sight when a long kit scrolls underneath the portrait.
		local footer = panel(face, "RowBonus", 18, 802, 430, 46, 8, 14, navy, accent, 1, 0.45)
		local bonus = d.rowBuffText:gsub(" row", ""):gsub("health", "HP"):gsub("attack", "ATK"):gsub("%. ", "    /    "):gsub("%.$", "")
		ui.label(footer, bonus, 8, 9, 414, 28, accent)
		ui.hit(footer, "ExplainBonus", 0, 0, 430, 46, function()
			c.modal("Row bonus", d.rowBuffText)
		end)
	end

	local function formation(p: Frame, c: any, id: string, y: number)
		ui.label(p, "FORMATION", 10, y, 238, 22, MIST)
		local row = if table.find(c.draft.Front, id) then "Front" elseif table.find(c.draft.Back, id) then "Back" else nil
		for i, key in { "Front", "Back" } do
			ui.action(p, key, key .. " row", key .. "Row", 0, y + 28 + (i - 1) * 70, 258, 68, function()
				c.place(id, key)
			end, if key == row then "Aqua" else "Quiet")
		end
		ui.action(p, "Remove", "Remove", "Remove", 0, y + 168, 258, 68, if row
			then function()
				c.place(id)
			end
			else nil)
	end

	local function card(right: Frame, c: any)
		local id = c.detail
		local d, h = Heroes[id], c.owned[id]
		portraitCard(right, c, d, h)
		local p = panel(right, "Controls", 481, 5, 258, 866, 2, 20, ink, Color3.fromHex("766B72"), 2)
		p.BackgroundTransparency = 0.18
		ui.action(p, "Back", "Back", "Back", 0, 0, 258, 80, c.back, "Gold") -- one step back, to all heroes
		if #c.list > 1 then
			local at = table.find(c.list, id) or 1
			local function step(n: number)
				c.heading(n)
				c.select(c.list[(at - 1 + n) % #c.list + 1], c.list)
			end
			ui.arrow(p, "PreviousHero", 2, 78, false, function()
				step(-1)
			end)
			ui.label(p, at .. " / " .. #c.list, 76, 106, 106, 29, MIST)
			ui.arrow(p, "NextHero", 177, 78, true, function()
				step(1)
			end)
		else
			ui.label(p, "1 / 1", 12, 97, 234, 29, MIST)
		end
		ui.label(p, ui.num(h.power or Rules.power(id, h)) .. " power", 13, 156, 232, 34, GOLD, false, true)
		if c.challenge then -- no upgrades here: today's heroes are not the player's own
			if not c.challenge.solved then
				formation(p, c, id, 210)
			end
			return
		end
		-- The shared level button is positioned for the wide hero page. Align it inside this column.
		local level = ui.frame(p, "Upgrade", 0, 198, 258, 75)
		c.levelButton(level, 0, id)
		Instance.new("UIListLayout", level)

		local function promote(key: string)
			if key == "starUp" then
				c.modal("Star up " .. d.name .. "?", "Uses " .. h.starCost .. " of your " .. h.dupes .. " duplicate copies" .. (if (Rules.starGoldCost(h) or 0) > 0 then " and " .. ui.num(Rules.starGoldCost(h) or 0) .. " Gold." else "."), "Star up", function()
					c.change(key, id)
				end)
			else
				c.modal(
					"Reset " .. d.name .. " to level 1?",
					"You get back " .. ui.num(h.refundGold) .. " Gold and " .. (h.refundCores or 0) .. " Rift Cores. Stars stay the same.",
					"Reset",
					function()
						c.change(key, id)
					end
				)
			end
		end
		local function ask(key: string, allowed: any): (() -> ())?
			return if allowed then function()
				promote(key)
			end else nil
		end
		-- Star up costs copies, and gold from 4 stars (Rules.starGoldCost); the button shows the gold and greys out when short.
		local starGold = Rules.starGoldCost(h)
		if h.starCost and starGold and starGold > 0 then
			local richEnough = ((c.state and c.state.gold) or 0) >= starGold
			local ready = richEnough and h.dupes >= h.starCost
			local star = ui.action(p, "StarUp", "", "StarUp", 0, 278, 258, 72, ask("starUp", ready))
			ui.label(star, if richEnough then "Star up" else "Needs gold", 65, 8, 177, 28, WHITE)
			ui.icon(star, "Gold", 64, 37, 26)
			ui.label(star, ui.num(starGold), 94, 38, 148, 23, if richEnough then MINT else MIST)
		elseif not h.starCost and Evolutions.ByHero[id] and c.evolve then
			-- At max stars the button becomes Evolve, as on the hero page (the same dialog: HubView evolve).
			ui.action(p, "StarUp", if h.evo then "Path " .. h.evo else "Evolve", "StarUp", 0, 278, 258, 72, function()
				c.evolve(id)
			end)
		else
			ui.action(p, "StarUp", if h.starCost then "Star up" else "Max stars", "StarUp", 0, 278, 258, 72, ask("starUp", h.starCost and h.dupes >= h.starCost))
		end
		ui.label(p, "Copies   " .. h.dupes .. (if h.starCost then " / " .. h.starCost else ""), 10, 354, 238, 26, GOLD)
		local price, why = Rules.copyCost(id)
		if price and h.dupes >= Rules.copiesKept(h, id) then -- a bought copy would turn straight into Rift Cores
			price, why = nil, Rules.MAX_STARS_NOTE
		end
		if price then
			local enough = ((c.state and c.state.cores) or 0) >= price
			local buy = ui.action(p, "BuyCopy", "", "Cores", 0, 388, 258, 76, if enough
				then function()
					c.modal("Buy a copy of " .. d.name .. "?", "Costs " .. ui.num(price) .. " Rift Cores. The copy counts like a summoned duplicate.", "Buy copy", function()
						c.change("buyCopy", id)
					end)
				end
				else nil)
			ui.label(buy, "Buy copy", 65, 9, 177, 28, WHITE)
			ui.label(buy, ui.num(price) .. " Rift Cores", 65, 39, 177, 23, if enough then MINT else MIST)
		else
			ui.label(p, why or "Can't be bought", 12, 397, 234, 57, MIST).TextWrapped = true
		end
		-- Upgrades first, then formation, then Reset and Story at the bottom (Gabr), as on the hero page.
		formation(p, c, id, 474)
		ui.action(p, "Reset", "Reset", "Reset", 0, 722, 258, 68, ask("reset", h.level > 1))
		ui.action(p, "Story", "Story", "Index", 0, 792, 258, 70, if Backstory.has(id)
			then function()
				Backstory.open(id, h.stars)
			end
			else nil)
	end

	-- c: what to show and what to call back (see `team` in HubView).
	local function paint(left: Frame, right: Frame, portrait: boolean, c: any)
		-- A beaten challenge has nowhere left to drag a hero.
		now = { draft = c.draft, owned = if c.challenge and c.challenge.solved then {} else c.owned, state = c.state, fill = c.fill, right = right }
		targets = nil -- the page was redrawn: a hero still being dragged gets fresh places to go
		-- This page has no title bar, so both columns start higher than on the other pages.
		left.Position, left.Size = pos(if portrait then 10 else 240, 160), pos(860, if portrait then 760 else 877)
		right.Position, right.Size = pos(if portrait then 70 else 1100, if portrait then 925 else 160), pos(739, 877)
		party(left, c, if portrait then 470 else 594)

		if c.detail then
			roster = nil
			card(right, c)
		else
			ui.action(right, "Back", "Back", "Back", 380, 0, 330, 86, c.back, "Gold")
			if c.challenge then
				local reward = c.challenge.reward
				ui.label(right, "First win today", 30, 0, 320, 24, GOLD, true)
				ui.chip(right, "Gems", ui.num(reward.gems), 24, 27, 160)
				ui.chip(right, "Gold", ui.num(reward.gold), 192, 27, 170)
			else
				starUpAll(right, c)
			end
			local body = ui.frame(right, "Body", 5, 98, 729, 768)
			roster = if c.challenge and c.challenge.solved then nil else body
			grid(body, c)
		end
	end

	return { paint = paint, stop = fight.stop }
end

return TeamBuilder
