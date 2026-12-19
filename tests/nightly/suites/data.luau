-- Data checks: every hero, enemy, stage, floor, shop item and daily reward is well formed, and every
-- passive and ability id is one the fight code actually knows (a typo there makes a kit do nothing, silently).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HeroData = require(Shared.Combat.HeroData)
local EnemyData = require(Shared.Combat.EnemyData)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Tower = require(Shared.Progression.Tower)
local DuoTower = require(Shared.Progression.DuoTower)
local EventTower = require(Shared.Progression.EventTower)
local Events = require(Shared.Events)
local WeeklyChallenge = require(Shared.Progression.WeeklyChallenge)
local BossChallenge = require(Shared.Progression.BossChallenge)
local Tutorial = require(Shared.Progression.Tutorial)
local Shop = require(Shared.Progression.Shop)
local Dailies = require(Shared.Progression.Dailies)
local Expeditions = require(Shared.Progression.Expeditions)
local Story = require(Shared.Progression.Story)
local Lore = require(Shared.Codex.Lore)
local Backstories = require(Shared.Codex.Backstories)

local ENGINE_SOURCE = "" -- read in run(), BattleEngine.luau as text

local function posNumber(v)
	return type(v) == "number" and v == v and v > 0 and v < math.huge
end
local function nonNegInt(v)
	return type(v) == "number" and v >= 0 and v == math.floor(v)
end
local function knownToEngine(id)
	if string.match(id, "^%a+Proof$") and string.find(ENGINE_SOURCE, '.. "Proof"', 1, true) then
		return true -- BurnProof etc.: the engine builds these names as effect .. "Proof"
	end
	return string.find(ENGINE_SOURCE, '"' .. id .. '"', 1, true) ~= nil or string.find(ENGINE_SOURCE, "rules." .. id, 1, true) ~= nil
end

local function unitDef(t, label, id, def, isHero)
	t.check(def.id == id, "unit id matches its key", label .. " " .. id .. " has id " .. tostring(def.id))
	t.check(type(def.name) == "string" and #def.name > 0, "unit has a name", label .. " " .. id)
	t.check(posNumber(def.hp) and posNumber(def.atk) and posNumber(def.spd), "unit stats are positive numbers", string.format("%s %s hp=%s atk=%s spd=%s", label, id, tostring(def.hp), tostring(def.atk), tostring(def.spd)))
	t.check(def.row == "Front" or def.row == "Back" or def.row == "Mid", "unit row is Front, Back or Mid", label .. " " .. id .. " row " .. tostring(def.row))
	t.check(type(def.passive) == "table" and type(def.passive.id) == "string", "unit has a passive id", label .. " " .. id)
	if type(def.passive) == "table" and type(def.passive.id) == "string" and def.passive.id ~= "None" then
		t.check(knownToEngine(def.passive.id) or def.passive.triggers ~= nil, "passive id is used by BattleEngine", label .. " " .. id .. " passive " .. def.passive.id .. " is never mentioned in BattleEngine.luau, so it does nothing")
	end
	t.check(type(def.abilities) == "table" and #def.abilities <= 3, "at most 3 abilities (D-061)", label .. " " .. id)
	local seen = {}
	for i, a in def.abilities do
		t.check(type(a.id) == "string" and type(a.name) == "string" and type(a.text) == "string", "ability has id, name and text", label .. " " .. id .. " ability " .. i)
		t.check(type(a.cooldown) == "number" and a.cooldown >= 1 and a.cooldown == math.floor(a.cooldown), "ability cooldown is a whole number of turns, at least 1", label .. " " .. id .. " " .. tostring(a.id) .. " cooldown " .. tostring(a.cooldown))
		t.check(not seen[a.id], "ability ids are unique per unit", label .. " " .. id .. " " .. tostring(a.id))
		seen[a.id] = true
		if type(a.id) == "string" then
			t.check(knownToEngine(a.id), "ability id is used by BattleEngine", label .. " " .. id .. " ability " .. a.id .. " is never mentioned in BattleEngine.luau, so it does nothing")
		end
		if type(a.text) == "string" then
			t.check(not string.find(a.text, "{v}", 1, true) and not string.find(a.text, "{a}", 1, true) and not string.find(a.text, "nil", 1, true), "ability text has no unfilled number", label .. " " .. id .. " " .. a.text)
		end
	end
	if type(def.passive) == "table" and type(def.passive.text) == "string" then
		t.check(not string.find(def.passive.text, "{v}", 1, true) and not string.find(def.passive.text, "{a}", 1, true), "passive text has no unfilled number", label .. " " .. id .. " " .. def.passive.text)
	end
	if isHero then
		t.check(Config.RarityRank[def.rarity] ~= nil, "hero rarity is one of the five", id .. " " .. tostring(def.rarity))
		t.check(({ DPS = true, Tank = true, Support = true, Healer = true })[def.class] == true, "hero has a class", id)
		t.check(def.row == "Front" or def.row == "Back", "hero suggested row is Front or Back", id)
		t.check(type(def.rowBuffText) == "string" and #def.rowBuffText > 0, "hero has a row buff text", id)
	end
end

-- Launch heroes need all three entries: the Story page opens them at 1, 3 and 5 stars.
local function backstory(t, id)
	local bio = Backstories[id]
	if not t.check(bio ~= nil, "every hero has a backstory", id) then
		return
	end
	local function filled(v)
		return type(v) == "string" and string.find(v, "%S") ~= nil
	end
	t.check(filled(bio.card), "backstory has a card line", id)
	for i = 1, 3 do
		local entry = bio.entries and bio.entries[i]
		t.check(entry ~= nil and filled(entry.title) and filled(entry.text), "every hero has three backstory entries with a title and text", id .. " entry " .. i .. " is missing or empty")
	end
end

local function layout(t, label, enemies, mixed)
	local total = 0
	for _, row in { "Front", "Mid", "Back" } do
		for _, id in enemies[row] or {} do
			total += 1
			t.check(EnemyData[id] ~= nil or (mixed and HeroData[id] ~= nil), "every enemy exists", label .. ": " .. tostring(id))
		end
	end
	t.check(total >= 1, "every fight has at least one enemy", label)
	if not mixed then
		t.check(#(enemies.Front or {}) <= 2 and #(enemies.Back or {}) <= 3, "enemy rows fit 2 front / 3 back", label)
	end
end

local function rewards(t, label, r)
	for _, k in { "gold", "gems", "xp", "cores" } do
		t.check(r[k] == nil or nonNegInt(r[k]), "rewards are whole numbers, never negative", label .. " " .. k .. "=" .. tostring(r[k]))
	end
end

local KNOWN_RULES = { Humble = true, Sealed = true }

return {
	run = function(t)
		ENGINE_SOURCE = t.fs.readFile("src/shared/Combat/BattleEngine.luau")
		-- Heroes and enemies
		local byRarity, heroCount = {}, 0
		for id, def in HeroData do
			if type(def) == "table" and def.hp then
				heroCount += 1
				unitDef(t, "hero", id, def, true)
				byRarity[def.rarity] = (byRarity[def.rarity] or 0) + 1
				if not def.event or Backstories[id] then -- an event hero may have no story, but not half of one
					backstory(t, id)
				end
			end
		end
		for id, def in EnemyData do
			unitDef(t, "enemy", id, def, false)
		end
		t.metric("heroes", heroCount, 0, "Heroes in HeroData")
		for _, r in { "Common", "Rare", "Epic", "Legendary", "Mythic" } do
			t.metric("rarity." .. r, byRarity[r] or 0, 0, r .. " heroes")
		end

		-- Summoning and growth numbers
		local odds = 0
		for _, e in Config.RarityOdds do
			odds += e.chance
			t.check(Config.RarityRank[e.rarity] ~= nil and e.chance >= 0, "summon odds use real rarities", e.rarity)
		end
		t.check(math.abs(odds - 100) < 1e-6, "summon odds add up to 100%", "they add up to " .. odds)
		t.check(Config.Pity.Epic < Config.Pity.Legendary and Config.Pity.Legendary < Config.Pity.Mythic, "pity: Epic < Legendary < Mythic", "")
		for rarity, rank in Config.RarityRank do
			local pool = 0
			for id, def in HeroData do
				if def.rarity == rarity and not Config.ShardHeroes[id] and not def.event then
					pool += 1
				end
			end
			t.check(pool > 0, "every rarity has heroes to summon", rarity .. " has none, a summon of it would break")
		end
		for id in Config.ShardHeroes do
			t.check(HeroData[id] ~= nil, "shard heroes exist", id)
		end
		t.check(HeroData[BossChallenge.SHARD_HERO] ~= nil and Config.ShardHeroes[BossChallenge.SHARD_HERO], "Boss Challenge shards are for a shard hero", BossChallenge.SHARD_HERO)
		t.check(EnemyData[BossChallenge.ENEMY] ~= nil, "Boss Challenge enemy exists", BossChallenge.ENEMY)
		for _, id in Config.StarterHeroes do
			t.check(HeroData[id] ~= nil, "starter heroes exist", id)
		end
		t.check(Config.RarityRank[Config.FirstTenGuarantee] ~= nil, "first ten-pull guarantee is a rarity", tostring(Config.FirstTenGuarantee))
		local lastSlots, lastMult, lastCost = 0, 0, 0
		for level = 1, 60 do
			local slots = Config.teamSlots(level)
			t.check(slots >= lastSlots and slots <= 5, "team slots never shrink and stay at most 5", "level " .. level)
			lastSlots = slots
		end
		t.check(Config.teamSlots(1) >= 1, "a new player has at least one slot", "")
		for level = 1, Config.MaxLevel do
			local m = Config.statMultiplier(level, 1)
			t.check(m > lastMult, "each level makes a hero stronger", "level " .. level)
			lastMult = m
			if level < Config.MaxLevel then
				local cost = Config.levelGoldCost(level)
				t.check(nonNegInt(cost) and cost >= lastCost, "level gold cost is whole and never falls", "level " .. level .. " costs " .. tostring(cost))
				lastCost = cost
			end
		end

		-- Campaign
		local names = {}
		for i, stage in Campaign do
			local label = "stage " .. i .. " (" .. tostring(stage.name) .. ")"
			t.check(not names[stage.name], "stage names are unique", label)
			names[stage.name] = true
			local c, s = string.match(stage.name, "^(%d+)%-(%d+)")
			t.check(tonumber(c) == (i - 1) // 10 + 1 and tonumber(s) == (i - 1) % 10 + 1, "stages are numbered in order, 10 per chapter", label)
			layout(t, label, stage.enemies)
			t.check(posNumber(stage.scale) and (stage.hpScale == nil or posNumber(stage.hpScale)), "stage scale is positive", label)
			rewards(t, label, stage.rewards)
			local ok, err = pcall(Story.stageTitle, i)
			t.check(ok and type(err) == "string", "every stage has a title", label .. " " .. tostring(err))
			for _, when in { "before", "after" } do
				local ok2, err2 = pcall(Story.scene, i, when, { Front = { "Guard" }, Back = { "Pyre" } })
				t.check(ok2, "story scenes load for every stage", label .. " " .. when .. ": " .. tostring(err2))
			end
		end
		t.metric("campaign.stages", #Campaign, 0, "Campaign stages")

		-- Tower and its cousins
		for _, rule in Tower.RULES do
			KNOWN_RULES[rule.id] = KNOWN_RULES[rule.id] or knownToEngine(rule.id)
		end
		for n = 1, t.n(150, 400) do
			local floor = Tower.floor(n)
			local label = "Tower floor " .. n
			layout(t, label, floor.enemies)
			rewards(t, label, floor.rewards)
			t.check(posNumber(floor.scale), "floor scale is positive", label)
			for _, rule in floor.rules do
				t.check(rule.id == "Humble" or rule.id == "Sealed" or knownToEngine(rule.id), "floor rule is used by BattleEngine", label .. " rule " .. rule.id)
			end
			if #floor.rules > 0 then
				local hint = Tower.hint(floor)
				t.check(hint ~= nil and #hint > 0, "rule floor has a counter hint", label)
			end
			local duo = DuoTower.floor(n)
			layout(t, "Duo floor " .. n, duo.enemies, true)
			rewards(t, "Duo floor " .. n, duo.rewards)
			t.check(posNumber(duo.scale) and posNumber(duo.heroMult), "Duo floor strength is positive", "Duo floor " .. n)
			for _, event in Events.list do
				local f = EventTower.floor(event, n)
				t.check(posNumber(f.scale) and nonNegInt(f.bells) and f.bells > 0, "event floor has strength and currency", f.name)
			end
		end
		for week = 0, t.n(30, 120) do
			local ok, w = pcall(WeeklyChallenge.week, week)
			if t.check(ok, "weekly challenge builds for every week", "week " .. week .. ": " .. tostring(w)) then
				layout(t, "weekly week " .. week, w.enemies)
				for _, rule in w.rules or {} do
					t.check(rule.id == "Humble" or rule.id == "Sealed" or knownToEngine(rule.id), "weekly rule is used by BattleEngine", "week " .. week .. " rule " .. rule.id)
				end
			end
		end

		-- Tutorial
		for _, row in { Tutorial.TEAM.Front, Tutorial.TEAM.Back } do
			for _, id in row do
				t.check(HeroData[id] ~= nil, "tutorial heroes exist", id)
			end
		end
		t.check(HeroData[Tutorial.GUEST.hero] ~= nil, "tutorial guest exists", Tutorial.GUEST.hero)
		layout(t, "tutorial", Tutorial.ENEMIES)
		for _, move in Tutorial.MOVES do
			local def = HeroData[move.hero]
			t.check(def ~= nil and (move.ability == 0 or def.abilities[move.ability] ~= nil), "tutorial moves use real abilities", move.hero .. " ability " .. move.ability)
		end

		-- Combo Codex: every combo the engine can announce is in the Codex, and the other way round.
		local inEngine = {}
		for name in string.gmatch(ENGINE_SOURCE, 'codex%(events, "([^"]+)"') do
			inEngine[name] = true
			t.check(Lore.combo(name) ~= nil, "engine combos are in the Codex", name)
		end
		for _, combo in Lore.COMBOS do
			t.check(inEngine[combo.name] == true, "every Codex combo can happen in a fight", combo.name .. " is never announced by BattleEngine")
			t.check(HeroData[combo.hero] ~= nil, "Codex combo heroes exist", combo.name .. " -> " .. tostring(combo.hero))
		end

		-- Shop
		local ids, lastValue = {}, 0
		for _, pack in Shop.Packs do
			t.check(not ids[pack.id], "shop ids are unique", pack.id)
			ids[pack.id] = true
			t.check(posNumber(pack.robux) and posNumber(pack.gems), "gem packs have a price and gems", pack.id)
			local value = pack.gems / pack.robux
			if value < lastValue then
				t.warn("a bigger gem pack is worse value than a smaller one", pack.id)
			end
			lastValue = value
		end
		for _, c in Shop.Cosmetics do
			t.check(not ids[c.id], "shop ids are unique", c.id)
			ids[c.id] = true
			t.check(({ shop = true, pass = true, track = true, grant = true })[c.source] == true, "cosmetic source is shop, pass, track or grant", c.id)
			if c.source == "shop" then
				t.check(posNumber(c.gems) or posNumber(c.robux), "shop cosmetics have a price", c.id)
			end
			if c.hero then
				t.check(HeroData[c.hero] ~= nil, "outfit heroes exist", c.id)
			end
		end
		for _, id in Shop.Pass.gives or {} do
			t.check(Shop.cosmetic(id) ~= nil, "pass cosmetics exist", id)
		end
		for tier = 1, Shop.Track.tiers do
			local r = Shop.trackReward(tier)
			rewards(t, "track tier " .. tier, r)
			if r.cosmetic then
				t.check(Shop.cosmetic(r.cosmetic) ~= nil, "track cosmetics exist", "tier " .. tier .. " " .. r.cosmetic)
			end
		end

		-- Dailies and expeditions
		local taskIds = {}
		for _, def in Dailies.POOL do
			t.check(not taskIds[def.id] and posNumber(def.goal), "daily tasks are unique with a goal", def.id)
			taskIds[def.id] = true
		end
		t.check(#Dailies.CALENDAR == Dailies.CALENDAR_DAYS, "login calendar has every day", #Dailies.CALENDAR .. " days")
		local calendarGems = 0
		for day, r in Dailies.CALENDAR do
			t.check(nonNegInt(r.gems) and nonNegInt(r.cores), "calendar rewards are whole numbers", "day " .. day)
			calendarGems += r.gems
		end
		t.metric("calendarGems", calendarGems, 0, "Gems from 28 login days")
		local owned = {}
		for id in HeroData do
			owned[id] = { level = 1, stars = 1 }
		end
		for day = 0, t.n(20, 200) do
			for _, highest in { 1, 10, 25, #Campaign } do
				local ok, board = pcall(Expeditions.board, 12345 + day, day, highest, if day % 2 == 0 then owned else { Guard = owned.Guard, Herbalist = owned.Herbalist, Stoker = owned.Stoker })
				if t.check(ok and #board == Expeditions.BOARD_SIZE, "expedition board builds with the right size", "day " .. day .. " highest " .. highest .. ": " .. tostring(board)) then
					for _, m in board do
						t.check(posNumber(m.hours) and #m.asks >= 1 and nonNegInt(m.gold) and nonNegInt(m.gems) and nonNegInt(m.cores), "expedition missions are well formed", m.name)
						local pay = Expeditions.pay(m, { "Guard", "Herbalist", "Stoker" }, { Front = {}, Back = {} })
						t.check(nonNegInt(pay.gold) and nonNegInt(pay.gems) and pay.gold <= m.gold * 1.25 + 1, "expedition pay stays within the mission's pay", m.name)
					end
				end
			end
		end
	end,
}
