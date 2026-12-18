--!strict
-- The Units page (team builder). Left: the party fights two training dummies (PracticeFight).
-- Right: every hero in a grid, and tapping one opens its unit card in the same place, so the
-- fight stays in view while reading. Heroes can be dragged into, around and out of the party. The hub (HubView) owns the data and hands over its drawing
-- helpers; this module only draws and calls back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Progression.Config) :: any
local Rules = require(Shared.Progression.Rules) :: any
local Heroes = require(Shared.Combat.HeroData) :: { [string]: any }
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local SketchCard = require(script.Parent:WaitForChild("SketchCard"))
local Keywords = require(script.Parent:WaitForChild("Keywords"))
local Backstory = require(script.Parent:WaitForChild("Backstory"))
local PracticeFight = require(script:WaitForChild("PracticeFight"))
local DragDrop = require(script:WaitForChild("DragDrop"))

local pos = UDim2.fromOffset
local WHITE, GOLD = Color3.fromHex("FFF8E9"), Color3.fromHex("FFDE93")
local MINT, MIST = Color3.fromHex("92FFF1"), Color3.fromHex("CEDDF4")

local TEAMS = { { "team", "Campaign" }, { "towerTeam", "Tower" }, { "bossTeam", "Boss" }, { "duoTeam", "Duo" } }
local OPEN = { towerTeam = "towerOpen", bossTeam = "bossOpen", duoTeam = "duoOpen" }

local TeamBuilder = {}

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

	local function party(p: Frame, c: any, fieldHeight: number)
		local draft = c.draft
		local page = 1
		for i, team in TEAMS do
			if team[1] == c.which then
				page = i
			end
		end
		local count = #draft.Front + #draft.Back
		ui.label(p, string.upper(TEAMS[page][2]) .. (if c.dirty then "   •   UNSAVED" else ""), 20, 2, 560, 24, GOLD, true)
		ui.label(p, "Your party", 19, 32, 400, 51, WHITE, true, true)
		ui.picture(p, "Coin_bar", 590, 28, 149, 51, 2)
		ui.label(p, count .. " / " .. c.state.slots, 590, 37, 149, 30, MINT)
		local help = ui.hit(p, "Help", 757, 18, 84, 76, function()
			c.modal(
				"Your party",
				"Your party practices on the dummies, so you can see how their effects work together. Drag a hero into your party, onto another hero to swap them, or back to the roster to remove them. Tap any hero to read about them. Save your party before leaving."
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
		fight.show(slot, draft, mult)

		local y = 98 + fieldHeight + 12
		local hint = if count < c.state.slots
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
			c.heading(step) -- which way the page slides
			c.nav("units", target[1])
		end
		ui.picture(p, "Coin_bar", 23, y + 3, 193, 69, 2)
		ui.arrow(p, "PreviousTeam", 12, y - 4, false, function()
			turn(-1)
		end)
		ui.label(p, page .. " / " .. #TEAMS, 75, y + 21, 88, 30)
		ui.arrow(p, "NextTeam", 148, y - 4, true, function()
			turn(1)
		end)
		ui.chip(p, "HP", ui.num(health), 226, y + 7, 178)
		ui.chip(p, "ATK", ui.num(attack), 407, y + 7, 157)
		ui.action(p, "Bonus", "Row bonuses", "Info", 571, y, 270, 76, function()
			c.modal("Row bonuses", "", nil, nil, nil, function(box: Frame)
				rowTable(box, draft)
			end)
		end)
	end

	-- Right: the hero grid ------------------------------------------------------------------

	local function grid(p: Frame, c: any)
		local owned = c.owned
		ui.picture(p, "Roster_panel", 24, 0, 693, 752, 1)
		ui.label(p, if c.all then "Hero index" else "Roster", 78, 36, 363, 46, WHITE, true, true)
		ui.action(p, "Index", if c.all then "Owned" else "Index", "Index", 475, 25, 192, 69, c.toggleAll)
		for i, key in { "All", "Front", "Back" } do
			local b = ui.hit(p, "Filter" .. key, 70 + (i - 1) * 199, 102, 199, 63, function()
				c.filterBy(key)
			end)
			ui.picture(b, if c.filter == key then "Tab_on" else "Tab_off", 0, 0, 199, 63, 1)
			ui.label(b, key, 5, 13, 189, 30, if c.filter == key then MINT else MIST)
		end
		local ids = {}
		for id, d in Heroes do
			if (c.all or owned[id]) and (c.filter == "All" or d.row == c.filter or (d.rowBuff.Front and d.rowBuff.Back)) then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			local x, y = Config.RarityRank[Heroes[a].rarity], Config.RarityRank[Heroes[b].rarity]
			if x ~= y then
				return x > y
			end
			return a < b
		end)
		local mine = {} -- what the arrows on a card step through
		for _, id in ids do
			if owned[id] then
				table.insert(mine, id)
			end
		end
		local list = ui.make("ScrollingFrame", p, "Roster", 5, {
			Position = pos(70, 182),
			Size = pos(612, 438),
			CanvasSize = pos(0, math.max(0, math.ceil(#ids / 4) * 148 - 8)),
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = MINT,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		for i = 1, math.max(12, #ids) do
			local id = ids[i]
			local x, y = (i - 1) % 4 * 150 + 4, math.floor((i - 1) / 4) * 148
			if not id then
				ui.picture(list, "Empty_slot", x, y, 129, 139, 1)
				ui.icon(list, "Lock", x + 42, y + 42, 52)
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
		end
		list.CanvasPosition = Vector2.new(0, c.scroll)
		list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			c.scrolled(list.CanvasPosition.Y)
		end)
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
		ui.action(p, "SaveParty", "Save party", "Confirm", if campaign then 472 else 357, 639, if campaign then 208 else 310, 79, c.save, "Gold")
	end

	-- Right: one hero's unit card -------------------------------------------------------------

	-- The passive and abilities, at a fixed readable size. Long lists scroll.
	local function skills(p: Frame, d: any, y: number, height: number, compact: boolean, explain: (string, string) -> ())
		local size = if compact then 30 else 24
		local list = ui.make("ScrollingFrame", p, "Skills", 5, {
			Position = pos(40, y),
			Size = pos(655, height),
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = MINT,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		local entries = { d.passive }
		for _, ability in d.abilities do
			table.insert(entries, ability)
		end
		local at = 0
		for i, skill in entries do
			local width = 520
			local textHeight = TextService:GetTextSize(skill.text, size, Enum.Font.GothamMedium, Vector2.new(width - 12, 2000)).Y + 4
			local rowHeight = math.max(84, 46 + textHeight + 12)
			local title = if i == 1 then "Passive" else skill.name
			-- A tap explains every keyword in the text, for players without a mouse.
			local row = ui.hit(list, "Skill" .. i, 0, at, 640, rowHeight, function()
				explain(title, Keywords.explain(skill.text))
			end)
			ui.picture(row, "Skill_bar", 0, 0, 640, rowHeight, 1)
			ui.picture(row, "Skill_slot", 16, 9, 66, 66, 2)
			ui.icon(row, if i == 1 then skill.id else UIKit.abilityKey(skill.id), 24, 17, 50)
			ui.label(row, title, 100, 10, 340, 30, WHITE, true, true)
			if skill.cooldown then
				ui.label(row, "Every " .. skill.cooldown .. " turns", 450, 13, 168, 24, GOLD)
			end
			local text = ui.label(row, "", 100, 44, width, textHeight, MIST, true)
			text.Font = Enum.Font.GothamMedium
			text.TextScaled = false
			text.TextSize = size
			text.TextWrapped = true
			text.RichText = true
			text.TextYAlignment = Enum.TextYAlignment.Top
			text.Text = Keywords.mark(skill.text)
			Keywords.attach(text) -- hover or press a keyword to see what it does
			at += rowHeight + 8
		end
		list.CanvasSize = pos(0, at - 8)
	end

	local function card(p: Frame, c: any)
		local id = c.detail
		local d, h = Heroes[id], c.owned[id]
		ui.picture(p, "Hero_panel", 0, 0, 729, 768, 1)

		local face = ui.frame(p, "Portrait", 42, 34, 148, 159, 2)
		if ui.hasPicture("Tile" .. id) then
			ui.picture(face, "Tile" .. id, 0, 0, 148, 159, 1)
		else
			ui.picture(face, "Token" .. d.rarity, 0, 0, 148, 159, 1)
			SketchCard.draw(face, d.rarity, { x = 8, y = 8, w = 132, h = 143, z = 1 })
		end
		if ui.hasPicture("Card" .. id) then -- heroes with art can show off their moves
			local open = ui.hit(face, "Showcase", 0, 0, 148, 159, function()
				c.preview(id)
			end)
			ui.icon(open, "Preview", 104, 4, 40)
		end
		ui.label(p, d.name, 208, 32, 300, 46, WHITE, true, true)
		ui.label(p, string.upper(d.rarity .. "  •  " .. d.class), 208, 80, 230, 24, ui.colors[d.rarity], true)
		for i = 1, h.stars do
			ui.picture(p, "Star", 660 - (i - 1) * 32, 38, 32, 32, 3)
		end
		ui.label(p, "Lv. " .. h.level .. "   •   " .. ui.num(h.power or Rules.power(id, h)) .. " power", 448, 80, 244, 24, MIST)
		for i, stat in { { "HP", math.floor(d.hp * h.mult) }, { "ATK", math.floor(d.atk * h.mult) }, { "SPD", d.spd } } do
			local x = 204 + (i - 1) * 164
			ui.picture(p, "Stats_panel", x, 112, 158, 82, 2)
			ui.icon(p, stat[1], x + 9, 131, 44)
			ui.label(p, stat[1], x + 60, 122, 88, 19, MIST, true)
			ui.label(p, ui.num(stat[2]), x + 60, 147, 90, 31, WHITE, true, true)
		end
		ui.label(p, "Normal attack: 100% of attack   •   " .. d.rowBuffText, 45, 202, 640, 27, MINT, true)

		skills(p, d, 240, 262, gui.AbsoluteSize.Y < 600, function(title, text)
			c.modal(title, text, nil, nil, true)
		end)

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
		-- Buy one copy with Rift Cores (Rules.copyCost); it counts like a summoned duplicate.
		local price, why = Rules.copyCost(id)
		local cores = (c.state and c.state.cores) or 0
		if price then
			local enough = cores >= price
			local buy = ui.action(p, "BuyCopy", "", "Cores", 41, 512, 380, 70, if enough
				then function()
					c.modal("Buy a copy of " .. d.name .. "?", "Costs " .. ui.num(price) .. " Rift Cores. The copy counts like a summoned duplicate.", "Buy copy", function()
						c.change("buyCopy", id)
					end)
				end
				else nil, "Gold")
			local ink = if enough then Color3.fromHex("101933") else WHITE
			ui.label(buy, "Buy copy", 76, 6, 290, 28, ink, true)
			ui.label(buy, if enough then ui.num(price) .. " Rift Cores" else "Needs " .. ui.num(price) .. " Rift Cores", 76, 36, 290, 26, ink)
		else
			ui.label(p, why or "Can't be bought", 45, 530, 376, 30, MIST, true)
		end
		ui.label(p, if h.starCost then "Copies: " .. h.dupes .. " / " .. h.starCost .. " for next star" else "Copies: " .. h.dupes, 436, 530, 252, 30, GOLD, true)
		-- Star up costs copies and gold (Rules.starGoldCost); the button shows the gold and greys out when short.
		local starGold = Rules.starGoldCost(h)
		if h.starCost and starGold == 0 then
			ui.action(p, "StarUp", "Star up", "StarUp", 41, 591, 204, 75, ask("starUp", h.dupes >= h.starCost))
		elseif h.starCost and starGold then
			local gold = (c.state and c.state.gold) or 0
			local richEnough = gold >= starGold
			local ready = richEnough and h.dupes >= h.starCost
			local star = ui.action(p, "StarUp", "", "StarUp", 41, 591, 204, 75, ask("starUp", ready), "Gold")
			local ink = if ready then Color3.fromHex("101933") else WHITE
			ui.label(star, if richEnough then "Star up" else "Needs gold", 76, 6, 120, 28, ink, true)
			ui.icon(star, "Gold", 74, 35, 30)
			ui.label(star, ui.num(starGold), 106, 36, 92, 28, ink, true)
		else
			ui.action(p, "StarUp", "Max stars", "StarUp", 41, 591, 204, 75, nil)
		end
		ui.action(p, "Reset", "Reset", "Reset", 252, 591, 169, 75, ask("reset", h.level > 1))
		c.levelButton(p, 591, id)
		local row = if table.find(c.draft.Front, id) then "Front" elseif table.find(c.draft.Back, id) then "Back" else nil
		for i, key in { "Front", "Back" } do
			ui.action(p, key, key .. " row", key .. "Row", 40 + (i - 1) * 175, 673, 171, 74, function()
				c.place(id, key)
			end, if key == row then "Aqua" else "Quiet")
		end
		ui.action(p, "Remove", "Remove", "Remove", 390, 673, 157, 74, if row
			then function()
				c.place(id)
			end
			else nil)
		-- The hero's backstory; its entries open at 1, 3 and 5 stars.
		ui.action(p, "Story", "Story", "Index", 551, 673, 137, 74, if Backstory.has(id)
			then function()
				Backstory.open(id, h.stars)
			end
			else nil)
	end

	-- c: what to show and what to call back (see `team` in HubView).
	local function paint(left: Frame, right: Frame, portrait: boolean, c: any)
		now = { draft = c.draft, owned = c.owned, state = c.state, fill = c.fill, right = right }
		targets = nil -- the page was redrawn: a hero still being dragged gets fresh places to go
		-- This page has no title bar, so both columns start higher than on the other pages.
		left.Position, left.Size = pos(if portrait then 10 else 240, 160), pos(860, if portrait then 760 else 877)
		right.Position, right.Size = pos(if portrait then 70 else 1100, if portrait then 925 else 160), pos(739, 877)
		party(left, c, if portrait then 470 else 594)

		-- The way back sits right on top of the card, where the player is already looking.
		ui.action(right, "Back", if c.detail then "All heroes" else "Back", "Back", 24, 0, 330, 86, c.back, "Gold")
		if c.detail and #c.list > 1 then
			local at = table.find(c.list, c.detail) or 1
			local function step(n: number)
				c.heading(n)
				c.select(c.list[(at - 1 + n) % #c.list + 1], c.list)
			end
			ui.arrow(right, "PreviousHero", 420, 2, false, function()
				step(-1)
			end)
			ui.label(right, at .. " / " .. #c.list, 499, 29, 130, 32, MIST)
			ui.arrow(right, "NextHero", 629, 2, true, function()
				step(1)
			end)
		end
		local body = ui.frame(right, "Body", 5, 98, 729, 768)
		roster = if c.detail then nil else body
		if c.detail then
			card(body, c)
		else
			grid(body, c)
		end
	end

	return { paint = paint, stop = fight.stop }
end

return TeamBuilder
