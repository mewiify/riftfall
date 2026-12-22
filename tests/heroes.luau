-- Every hero's passive and abilities, checked one by one: what each one does, who it picks, and the
-- edge cases (death, bosses, snow globes, caps). Run with the other rule checks: lune run tests/lune/rules
--
-- Expected numbers come from HeroData, Effects and BattleEngine.Tuning, so a balance change keeps these
-- passing; a change to how a hero works fails here. A new hero, or a new ability, fails the coverage
-- check at the bottom until it has its own checks.
--
-- KNOWN MISMATCH lines are places where the code does something other than the hero's text says. They
-- are listed, not failed, because changing game behavior is a design call. When one is fixed, it says
-- so: then move it to a plain check.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local Effects = require(Shared.Combat.Effects)
local HeroData = require(Shared.Combat.HeroData)

local T = BattleEngine.Tuning
local ATK, HP = 100, 10000

local failures: { string } = {}
local mismatches: { string } = {}
local nowMatch: { string } = {}
local covered: { [string]: boolean } = {} -- heroes with a section below
local usedAbility: { [string]: boolean } = {} -- abilities a check used

local function check(name: string, ok: any)
	if not ok then
		table.insert(failures, name)
	end
end

-- The text says one thing, the code does another. Listed, never failed.
local function mismatch(name: string, matchesText: boolean, why: string)
	if matchesText then
		table.insert(nowMatch, name)
	else
		table.insert(mismatches, name .. ": " .. why)
	end
end

-- Damage is rounded down once per hit, so allow 1 point either way.
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 1
end

local function value(heroId: string, abilityId: string?): number
	local def = HeroData[heroId]
	if not abilityId then
		return def.passive.value or 0
	end
	for _, a in def.abilities do
		if a.id == abilityId then
			return a.value or 0
		end
	end
	error(heroId .. " has no ability " .. abilityId)
end

-- A fight with even numbers: everyone has 100 attack, 10,000 health and 100 speed, round 1.
-- Start-of-battle passives only run when `start` is true.
local function fight(team: any, enemies: any?, opts: any?, start: boolean?): any
	local o = opts or {}
	o.tieFirst = o.tieFirst or "P"
	local b = BattleEngine.new(team, enemies or { Front = { "Grunt" }, Back = {} }, o)
	b.round = 1
	b.started = not start
	for _, u in b.units do
		u.atk, u.maxHp, u.hp, u.spd = ATK, HP, HP, 100
	end
	return b
end

-- The nth unit with this id on a side ("P" by default).
local function get(b: any, id: string, side: string?, nth: number?): any
	local n = nth or 1
	for _, u in b.units do
		if u.def.id == id and u.side == (side or "P") then
			n -= 1
			if n == 0 then
				return u
			end
		end
	end
	error("no " .. id .. " in this fight")
end

local function foes(b: any): { any }
	return b:aliveOn("E")
end

local function index(u: any, abilityId: string): number
	for i, a in u.def.abilities do
		if a.id == abilityId then
			return i
		end
	end
	error(u.def.id .. " has no ability " .. abilityId)
end

local function ready(b: any, u: any, abilityId: string): boolean
	return table.find(b:readyAbilities(u), index(u, abilityId)) ~= nil
end

-- One action by u, without the start of its turn. choice: an ability id, or nil for a basic attack.
local function act(b: any, u: any, abilityId: string?): { any }
	local choice = 0
	if abilityId then
		choice = index(u, abilityId)
		usedAbility[abilityId] = true
		assert(table.find(b:readyAbilities(u), choice), u.def.id .. "'s " .. abilityId .. " should be ready here")
	end
	b.current = u
	return b:resolveAction(choice)
end

-- A whole turn for u: start of turn (cooldowns, Regen, Burn, Poison, skips), then an action if one is given
-- ("attack" or an ability id), then the end of the turn. Returns the events and whether u could act.
local function turn(b: any, u: any, action: string?): ({ any }, boolean)
	table.insert(b.queue, 1, u.id)
	local events, canAct = b:startTurn()
	if canAct and action then
		local more = act(b, u, if action == "attack" then nil else action)
		for _, e in more do
			table.insert(events, e)
		end
	end
	b:endTurn()
	return events, canAct
end

-- Damage taken by u in these events (after Shields), optionally of one kind.
local function took(events: { any }, u: any, kind: string?): number
	local total = 0
	for _, e in events do
		if e.type == "damage" and e.target == u.id and (not kind or e.kind == kind) then
			total += e.amount
		end
	end
	return total
end

local function count(events: { any }, kind: string, target: any?): number
	local n = 0
	for _, e in events do
		if e.type == kind and (not target or e.target == target.id) then
			n += 1
		end
	end
	return n
end

local function hero(id: string)
	assert(HeroData[id], "unknown hero " .. id)
	covered[id] = true
end

-- Puts a Burn or Poison from `source` on `target` with exact numbers.
local function dot(target: any, list: string, dmg: number, ticks: number, source: any)
	table.insert(target[list], { dmg = dmg, ticks = ticks, source = source.id })
end

local function trapFoe(b: any, foe: any, by: any, turns: number?)
	b:trap(foe, by, turns or T.GLOBE_TURNS, {})
end

-- The numbers in a text match the numbers the engine uses (only the hand-written ones; {v} texts fill themselves).
local function says(heroId: string, where: string, number: number, suffix: string)
	local def = HeroData[heroId]
	local text = def.passive.text
	if where ~= "passive" then
		for _, a in def.abilities do
			if a.id == where then
				text = a.text
			end
		end
	end
	local want = tostring(math.floor(number + 0.5)) .. suffix
	check(heroId .. " " .. where .. " text says " .. want, string.find(text, want, 1, true) ~= nil)
end

-------------------------------------------------------------------------------
-- Common
-------------------------------------------------------------------------------

hero("Herbalist")
do
	check("Herbalist has no abilities", #HeroData.Herbalist.abilities == 0)
	local b = fight({ Front = { "Guard" }, Back = { "Herbalist", "Stoker" } })
	local herb, guard, stoker = get(b, "Herbalist"), get(b, "Guard"), get(b, "Stoker")
	guard.hp = HP * 0.5
	stoker.hp = HP * 0.8
	local events = act(b, herb)
	check("Herbalist: a basic attack hits for her attack", took(events, foes(b)[1]) == ATK)
	check("Herbalist: the weakest ally (by share of health) gets Regen", guard.regen and guard.regen.source == herb.id)
	check("Herbalist: only one ally gets Regen", stoker.regen == nil and herb.regen == nil)
	check("Herbalist: Regen lasts its normal turns", guard.regen.ticks == Effects.REGEN_TICKS)
	local before = guard.hp
	turn(b, guard)
	check("Herbalist: Regen heals its share of max health each turn", guard.hp - before == math.floor(guard.maxHp * Effects.REGEN_RATIO))
	turn(b, guard)
	check("Herbalist: Regen ends after its turns", guard.regen == nil)

	-- She counts herself when she is the weakest.
	b = fight({ Front = { "Guard" }, Back = { "Herbalist" } })
	herb = get(b, "Herbalist")
	herb.hp = 100
	act(b, herb)
	check("Herbalist: she can Regen herself", herb.regen ~= nil)

	local bonus = value("Herbalist")
	b = fight({ Front = { "Guard" }, Back = { "Herbalist", "Alchemist" } })
	herb, guard = get(b, "Herbalist"), get(b, "Guard")
	local grunt = get(b, "Grunt", "E")
	events = act(b, guard)
	check("Herbalist: no bonus on an enemy without Poison", took(events, grunt) == ATK)
	dot(grunt, "poisons", 1, 5, herb)
	events = act(b, guard)
	check("Herbalist: the team hits Poisoned enemies harder, and the Alchemist's bonus doesn't stack", near(took(events, grunt), ATK * (1 + math.max(bonus, value("Alchemist")))))
	get(b, "Alchemist").alive, herb.alive = true, false
	events = act(b, guard)
	check("Alchemist: the team hits Poisoned enemies harder", near(took(events, grunt), ATK * (1 + value("Alchemist"))))
	get(b, "Alchemist").alive = false
	events = act(b, guard)
	check("Herbalist: no Poison bonus once both have fallen", took(events, grunt) == ATK)
end

hero("Guard")
do
	local reduction = HeroData.Guard.passive.value or T.GUARD_DAMAGE_REDUCTION
	says("Guard", "passive", reduction * 100, "%")
	says("Guard", "Protect", T.PROTECT_SHIELD_RATIO * 100, "%")
	local b = fight({ Front = { "Guard" }, Back = { "Herbalist" } })
	local guard, herb, grunt = get(b, "Guard"), get(b, "Herbalist"), get(b, "Grunt", "E")
	local events = act(b, grunt)
	check("Guard: takes less damage from hits", took(events, guard) == math.floor(ATK * (1 - reduction)))
	dot(guard, "burns", 100, 1, grunt)
	events = turn(b, guard)
	check("Guard: takes less damage from Burn too", took(events, guard, "burn") == math.floor(100 * (1 - reduction)))

	herb.hp = HP * 0.4
	events = act(b, guard, "Protect")
	check("Guard: Protect shields the weakest ally", herb.shield == math.floor(herb.maxHp * T.PROTECT_SHIELD_RATIO))
	check("Guard: Protect goes on cooldown", guard.cooldowns[1] == HeroData.Guard.abilities[1].cooldown)
	check("Guard: Protect is not ready on cooldown", not ready(b, guard, "Protect"))
	-- A Shield blocks half of each hit until its pool is used up.
	local pool = herb.shield
	b:hit(grunt, herb, 200, false, events)
	check("Shield: blocks half of a hit", herb.shield == pool - 100)
	-- A smaller Shield never replaces a bigger one.
	b:addShield(herb, 1, grunt.id, {})
	check("Shield: a smaller Shield does not replace a bigger one", herb.shield == pool - 100)
end

hero("Stoker")
do
	local double = 1 + (HeroData.Stoker.passive.value or 1)
	check("Stoker has no abilities", #HeroData.Stoker.abilities == 0)
	local b = fight({ Front = { "Guard" }, Back = { "Stoker", "Herbalist" } }, { Front = { "Grunt", "Grunt" }, Back = {} })
	local stoker, guard = get(b, "Stoker"), get(b, "Guard")
	local a, c = get(b, "Grunt", "E", 1), get(b, "Grunt", "E", 2)
	local events = act(b, stoker)
	check("Stoker: first hit on a clean target is plain damage", took(events, a) == ATK)
	check("Stoker: attacks Burn the target", #a.burns == 1 and a.burns[1].source == stoker.id)
	check("Stoker: Burn deals its share of attack", a.burns[1].dmg == math.floor(ATK * Effects.BURN_RATIO))
	check("Stoker: Burn lasts its normal turns", a.burns[1].ticks == Effects.BURN_TICKS)
	events = act(b, stoker)
	check("Stoker: his own Burn gives no double damage", took(events, a) == ATK)
	check("Stoker: Burns stack, one per hit", #a.burns == 2)
	events = turn(b, a)
	check("Stoker: each Burn ticks on the target's turn", took(events, a, "burn") == 2 * math.floor(ATK * Effects.BURN_RATIO))
	turn(b, a)
	check("Stoker: Burns end after their turns", #a.burns == 0)

	dot(c, "burns", 10, 2, guard) -- an ally's Burn
	events = act(b, stoker)
	check("Stoker: attacks the front row first", took(events, a) > 0)
	b.current = stoker
	events = {}
	b:hit(stoker, c, stoker.atk, false, events)
	check("Stoker: double damage on an enemy another ally Burned", took(events, c) == math.floor(ATK * double))
	check("Stoker: the double damage shows a combo", count(events, "combo") == 1)
end

hero("Brewer")
do
	check("Brewer has no abilities", #HeroData.Brewer.abilities == 0)
	local b = fight({ Front = { "Guard" }, Back = { "Brewer", "Stoker", "Tracker" } })
	local brewer, guard, stoker, tracker = get(b, "Brewer"), get(b, "Guard"), get(b, "Stoker"), get(b, "Tracker")
	guard.atk, stoker.atk, tracker.atk = 500, 100, 150
	act(b, brewer)
	check("Brewer: Rally goes to the DPS ally with the most attack", tracker.rally > 0)
	check("Brewer: a stronger non-DPS ally is skipped", guard.rally == 0 and stoker.rally == 0)
	check("Brewer: never Rallies herself", brewer.rally == 0)
	check("Brewer: Rally lasts its normal turns", tracker.rally == (HeroData.Brewer.passive.turns or Effects.RALLY_TICKS))
	local events = act(b, tracker)
	check("Rally: a Rallied hero deals more damage", near(took(events, foes(b)[1]), 150 * (1 + Effects.RALLY_BONUS)))
	b.current = tracker
	b:endTurn()
	check("Rally: counts down at the end of its owner's turn", tracker.rally == (HeroData.Brewer.passive.turns or Effects.RALLY_TICKS) - 1)

	-- No DPS ally: the code falls back to the ally with the most attack (the text only names DPS allies).
	b = fight({ Front = { "Guard" }, Back = { "Brewer", "Herbalist" } })
	brewer, guard = get(b, "Brewer"), get(b, "Guard")
	guard.atk = 300
	act(b, brewer)
	check("Brewer: with no DPS ally, the ally with the most attack gets Rally (on purpose, Gabr 2026-12-19)", guard.rally > 0)
end

hero("Skater")
do
	check("Skater has no abilities", #HeroData.Skater.abilities == 0)
	local faster = value("Skater")
	local b = fight({ Front = { "Guard" }, Back = { "Skater", "Stoker" } })
	local skater, stoker, grunt = get(b, "Skater"), get(b, "Stoker"), get(b, "Grunt", "E")
	stoker.spd, skater.spd = 80, 50
	act(b, skater)
	check("Skater: attacks Chill the target", grunt.chill == Effects.CHILL_TICKS and grunt.chillSource == skater.id)
	check("Skater: the slowest other ally gets more speed for 2 turns", stoker.haste == 2 and stoker.hasteShare == faster)
	check("Skater: nobody else gets it", skater.haste == 0 and get(b, "Guard").haste == 0)
	b:addHaste(stoker, skater.id, {}, faster / 2, 5)
	check("Speed: the faster one stays", stoker.haste == 2 and stoker.hasteShare == faster)
	get(b, "Guard").spd = 80 * (1 + faster) - 1
	b.queue = {}
	b:buildRound()
	local order = table.concat(b.queue, " ")
	check("Speed: a faster unit acts earlier", string.find(order, stoker.id, 1, true) < string.find(order, get(b, "Guard").id, 1, true))
	turn(b, stoker)
	turn(b, stoker)
	check("Speed: ends after its turns", stoker.haste == 0)
	turn(b, grunt)
	check("Chill: counts down on the target's turn", grunt.chill == Effects.CHILL_TICKS - 1)

	-- A Chilled unit that has not acted moves back in the round.
	b = fight({ Front = { "Guard" }, Back = { "Skater" } })
	skater, grunt = get(b, "Skater"), get(b, "Grunt", "E")
	local guard = get(b, "Guard")
	grunt.spd = 150
	b.queue = { grunt.id, guard.id }
	act(b, skater)
	check("Chill: a slowed enemy moves behind faster units in this round", b.queue[1] == guard.id and b.queue[2] == grunt.id)
end

hero("Drummer")
do
	local turns = HeroData.Drummer.passive.turns
	says("Drummer", "passive", turns, " turns")
	check("Drummer has no abilities", #HeroData.Drummer.abilities == 0)
	local b = fight({ Front = { "Guard", "Warden" }, Back = { "Drummer", "Stoker" } }, nil, nil, true)
	local guard, warden, drummer, stoker = get(b, "Guard"), get(b, "Warden"), get(b, "Drummer"), get(b, "Stoker")
	turn(b, stoker, "attack")
	check("Drummer: the front row starts with Rally", guard.rally == turns and warden.rally == turns)
	check("Drummer: the back row gets no Rally", drummer.rally == 0 and stoker.rally == 0)
	check("Drummer: start-of-battle passives run once", b.started)
end

hero("Falconer")
do
	local bonus = value("Falconer")
	check("Falconer has no abilities", #HeroData.Falconer.abilities == 0)
	local b = fight({ Front = { "Guard" }, Back = { "Falconer" } })
	local falconer, grunt = get(b, "Falconer"), get(b, "Grunt", "E")
	grunt.actedRound = b.round
	local events = act(b, falconer)
	check("Falconer: plain damage on an unmarked target that already acted", took(events, grunt) == ATK)
	check("Falconer: attacks Mark the target", grunt.marked and grunt.markSource == falconer.id)
	events = act(b, falconer)
	check("Falconer: more damage on a Marked enemy, plus the Mark bonus", near(took(events, grunt), ATK * (1 + bonus) * (1 + Effects.MARK_BONUS)))
	check("Falconer: basic attacks do not use up the Mark", grunt.marked)

	b = fight({ Front = { "Guard" }, Back = { "Falconer" } })
	falconer, grunt = get(b, "Falconer"), get(b, "Grunt", "E")
	events = act(b, falconer) -- target has not acted: counts as Marked
	check("Falconer: acting first counts the target as Marked", near(took(events, grunt), ATK * (1 + bonus) * (1 + Effects.MARK_BONUS)))
end

hero("Mason")
do
	local bonus = value("Mason")
	check("Mason has no abilities", #HeroData.Mason.abilities == 0)
	local b = fight({ Front = { "Mason" }, Back = {} })
	local mason, grunt = get(b, "Mason"), get(b, "Grunt", "E")
	local events = act(b, mason)
	check("Mason: plain damage without a Shield", took(events, grunt) == ATK)
	mason.shield = 1
	events = act(b, mason)
	check("Mason: more damage while shielded", near(took(events, grunt), ATK * (1 + bonus)))

	local share = math.floor(HP * HeroData.Mason.passive.team)
	b = fight({ Front = { "Mason", "Guard" }, Back = { "Stoker" } })
	mason = get(b, "Mason")
	local guard, stoker = get(b, "Guard"), get(b, "Stoker")
	stoker.hp = 5000
	act(b, mason)
	check("Mason: no Shield for allies while he has none", stoker.shield == 0)
	mason.shield = 100
	act(b, mason)
	check("Mason: while shielded, his attacks shield the weakest ally", stoker.shield == share and guard.shield == 0)
	act(b, mason)
	check("Mason: the Shield does not stack", stoker.shield == share)
	stoker.shield = share + 50
	act(b, mason)
	check("Mason: he never lowers a bigger Shield", stoker.shield == share + 50)
end

hero("Brawler")
do
	local cap = value("Brawler")
	check("Brawler has no abilities", #HeroData.Brawler.abilities == 0)
	local b = fight({ Front = { "Brawler" }, Back = {} })
	local brawler, grunt = get(b, "Brawler"), get(b, "Grunt", "E")
	local events = act(b, brawler)
	check("Brawler: plain damage at full health", took(events, grunt) == ATK)
	brawler.hp = HP / 2
	events = act(b, brawler)
	check("Brawler: half the bonus at half health", near(took(events, grunt), ATK * (1 + cap / 2)))
	brawler.hp = 1
	events = act(b, brawler)
	check("Brawler: close to the full bonus near 0 health", near(took(events, grunt), ATK * (1 + cap * (1 - 1 / HP))))
	check("Brawler: never more than the cap", took(events, grunt) <= ATK * (1 + cap))
end

-------------------------------------------------------------------------------
-- Rare
-------------------------------------------------------------------------------

hero("Tracker")
do
	local b = fight({ Front = { "Guard" }, Back = { "Tracker" } }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	local tracker = get(b, "Tracker")
	local grunt, s1, s2 = get(b, "Grunt", "E"), get(b, "Slinger", "E", 1), get(b, "Slinger", "E", 2)
	local events = act(b, tracker)
	check("Tracker: basic attack hits the front row", took(events, grunt) == ATK)
	check("Tracker: hits Poison", #grunt.poisons == 1 and grunt.poisons[1].dmg == math.floor(ATK * Effects.POISON_RATIO))
	check("Tracker: Poison lasts its normal turns", grunt.poisons[1].ticks == Effects.POISON_TICKS)
	check("Tracker: basic attacks Mark", grunt.marked)
	events = act(b, tracker)
	check("Mark: a Marked enemy takes more damage", near(took(events, grunt), ATK * (1 + Effects.MARK_BONUS)))

	events = act(b, tracker, "Volley")
	local v = value("Tracker", "Volley")
	check("Tracker: Volley hits every enemy", near(took(events, s1), ATK * v) and near(took(events, s2), ATK * v))
	check("Tracker: Volley uses the Mark bonus once, then the Mark is gone", near(took(events, grunt), ATK * v * (1 + Effects.MARK_BONUS)) and not grunt.marked)
	check("Tracker: Volley Poisons (his hits Poison)", #s1.poisons == 1 and #s2.poisons == 1)
	check("Tracker: Volley does not Mark", not s1.marked and not s2.marked)

	-- Poison weakens the poisoned unit's own hits (and does not stack).
	events = act(b, grunt)
	check("Poison: a Poisoned unit deals less damage", took(events, get(b, "Guard")) == math.floor(math.floor(ATK * (1 - Effects.POISON_WEAKEN)) * (1 - T.GUARD_DAMAGE_REDUCTION)))
	local guard = get(b, "Guard")
	local before = guard.hp
	events = turn(b, grunt)
	check("Poison: ticks on the target's turn", took(events, grunt, "poison") == 3 * math.floor(ATK * Effects.POISON_RATIO))
	check("Poison: the Poisoned unit is not healed by it", guard.hp == before)
end

hero("Acrobat")
do
	local ambush = HeroData.Acrobat.passive.ambush.value
	local b = fight({ Front = { "Acrobat" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	local acro, grunt, s1 = get(b, "Acrobat"), get(b, "Grunt", "E"), get(b, "Slinger", "E", 1)
	for _, f in foes(b) do
		f.actedRound = b.round
	end
	local events = act(b, acro)
	check("Acrobat: attacks skip the front row", took(events, grunt) == 0 and took(events, s1) == ATK)
	s1.actedRound = 0
	events = act(b, acro)
	check("Acrobat: more damage when acting before the target", near(took(events, s1), ATK * (1 + ambush)))

	b = fight({ Front = { "Acrobat" }, Back = {} })
	acro, grunt = get(b, "Acrobat"), get(b, "Grunt", "E")
	grunt.actedRound = b.round
	events = act(b, acro)
	check("Acrobat: with no back row, the front row is hit", took(events, grunt) == ATK)

	b = fight({ Front = { "Acrobat" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	acro = get(b, "Acrobat")
	for _, f in foes(b) do
		f.actedRound = b.round
	end
	local low = get(b, "Grunt", "E")
	low.hp = 500
	events = act(b, acro, "RibbonDance")
	check("Acrobat: Ribbon Dance hits the enemy with the least health", near(took(events, low), ATK * value("Acrobat", "RibbonDance")))
	check("Acrobat: Ribbon Dance hits only one enemy", count(events, "damage") == 1)

	local speed = HeroData.Acrobat.passive.triggers[1]
	b = fight({ Front = { "Acrobat" }, Back = { "Stoker" } }, nil, nil, true)
	acro = get(b, "Acrobat")
	local stoker = get(b, "Stoker")
	turn(b, acro)
	check("Acrobat: the team starts faster", stoker.haste == speed.turns and stoker.hasteShare == speed.value and acro.haste == speed.turns - 1)
	check("Acrobat: enemies don't", get(b, "Grunt", "E").haste == 0)
	b = fight({ Front = { "Guard" }, Back = {} }, { Front = { "Grunt" }, Back = { "Lurker" } }, nil, true)
	turn(b, get(b, "Guard"))
	check("Acrobat: the Lurker shares her aim, not her speed", get(b, "Lurker", "E").haste == 0)
end

hero("Beekeeper")
do
	local b = fight({ Front = { "Guard" }, Back = { "Beekeeper" } }, { Front = { "Grunt", "Grunt" }, Back = { "Slinger" } })
	local bee = get(b, "Beekeeper")
	local a, c, s = get(b, "Grunt", "E", 1), get(b, "Grunt", "E", 2), get(b, "Slinger", "E")
	local events = act(b, bee, "Swarm")
	local v = value("Beekeeper", "Swarm")
	check("Beekeeper: Swarm hits every enemy", near(took(events, a), ATK * v) and near(took(events, c), ATK * v) and near(took(events, s), ATK * v))
	check("Beekeeper: Swarm Poisons every enemy", #a.poisons == 1 and #c.poisons == 1 and #s.poisons == 1)
	check("Beekeeper: basic attacks do not Poison", (function()
		local before = #a.poisons
		act(b, bee)
		return #a.poisons == before
	end)())

	-- Poison that hurts an enemy on its turn heals the ally with the least health.
	local share = value("Beekeeper")
	b = fight({ Front = { "Guard" }, Back = { "Beekeeper" } }, { Front = { "Grunt", "Grunt" }, Back = {} })
	bee = get(b, "Beekeeper")
	local guard = get(b, "Guard")
	a = get(b, "Grunt", "E", 1)
	guard.hp, bee.hp = 4000, 5000
	dot(a, "poisons", 200, 2, guard)
	dot(a, "burns", 100, 2, guard)
	events = turn(b, a)
	check("Beekeeper: Poison ticks heal the ally with the least health", guard.hp == 4000 + math.floor(200 * share) and bee.hp == 5000)
	check("Beekeeper: Burn ticks heal nobody", count(events, "heal") == 1)
	a.shield = 1000
	turn(b, a)
	check("Beekeeper: only the health the enemy lost counts", guard.hp == 4000 + math.floor(200 * share) + math.floor(100 * share))
	dot(guard, "poisons", 200, 1, a)
	check("Beekeeper: Poison on an ally heals nobody", count(turn(b, guard), "heal") == 0)
	bee.alive = false
	dot(a, "poisons", 200, 1, guard)
	a.shield = 0
	local before = guard.hp
	turn(b, a)
	check("Beekeeper: no healing once she has fallen", guard.hp == before)
end

hero("IceFisher")
do
	local b = fight({ Front = { "Guard" }, Back = { "IceFisher" } })
	local fisher, grunt = get(b, "IceFisher"), get(b, "Grunt", "E")
	act(b, fisher)
	check("Ice Fisher: attacks Chill the target", grunt.chill == Effects.CHILL_TICKS and not grunt.marked)
	for _ = 2, Effects.CHILL_TICKS do
		turn(b, grunt)
	end
	check("Ice Fisher: no Mark while the Chill lasts", not grunt.marked)
	turn(b, grunt)
	check("Ice Fisher: a Chill that runs out leaves a Mark", grunt.chill == 0 and grunt.marked and grunt.markSource == fisher.id)

	b = fight({ Front = { "Guard" }, Back = { "IceFisher" } })
	fisher, grunt = get(b, "IceFisher"), get(b, "Grunt", "E")
	local events = act(b, fisher, "IceHook")
	check("Ice Fisher: Ice Hook hits for its share of attack", near(took(events, grunt), ATK * value("IceFisher", "IceHook")))
	check("Ice Fisher: Ice Hook Chills", grunt.chill == Effects.CHILL_TICKS)
	local guard = get(b, "Guard")
	guard.chill = 1
	turn(b, guard)
	check("Ice Fisher: an ally's Chill leaves no Mark", not guard.marked)
	fisher.alive = false
	grunt.chill = 1
	turn(b, grunt)
	check("Ice Fisher: no Mark once she has fallen", not grunt.marked)

	-- Deep Freeze (evolution B): attacking a Chilled enemy freezes it.
	local evo = { heroEvo = { IceFisher = "B" } }
	b = fight({ Front = { "Guard" }, Back = { "IceFisher" } }, nil, evo)
	fisher, grunt = get(b, "IceFisher"), get(b, "Grunt", "E")
	act(b, fisher)
	check("Ice Fisher: Deep Freeze does nothing to an enemy that isn't Chilled yet", not grunt.frozen)
	act(b, fisher)
	check("Ice Fisher: Deep Freeze freezes a Chilled enemy", grunt.frozen)
	local _, canAct = turn(b, grunt, "attack")
	check("Ice Fisher: a frozen enemy skips its next turn", not canAct and not grunt.frozen)
	grunt.chill = 2
	act(b, fisher)
	check("Ice Fisher: an enemy never skips two turns in a row", not grunt.frozen)
	turn(b, grunt, "attack")
	grunt.chill = 2
	act(b, fisher)
	check("Ice Fisher: it can be frozen again after a normal turn", grunt.frozen)

	b = fight({ Front = { "Guard" }, Back = { "IceFisher" } }, { Front = { "ClockBoss" }, Back = {} }, evo)
	fisher = get(b, "IceFisher")
	local clock = get(b, "ClockBoss", "E")
	clock.chill = 2
	act(b, fisher)
	check("Ice Fisher: the Clock Boss is never frozen", not clock.frozen)

	-- A globe break is a skipped turn too, so a freeze right after it is a second skip in a row.
	b = fight({ Front = { "Guard" }, Back = { "IceFisher", "SnowglobeKeeper" } }, nil, evo)
	fisher, grunt = get(b, "IceFisher"), get(b, "Grunt", "E")
	trapFoe(b, grunt, get(b, "SnowglobeKeeper"), 1)
	local _, actedInGlobe = turn(b, grunt, "attack")
	grunt.chill = 2
	act(b, fisher)
	local _, actedAfter = turn(b, grunt, "attack")
	check("Snowglobe: the globe turn is skipped", not actedInGlobe)
	check("Ice Fisher: no freeze right after a globe turn (never two skipped turns in a row)", actedAfter)
end

hero("Baker")
do
	local turns = HeroData.Baker.passive.turns
	says("Baker", "passive", turns, " turns")
	local b = fight({ Front = { "Guard" }, Back = { "Baker", "Stoker" } }, nil, nil, true)
	local guard, baker, stoker = get(b, "Guard"), get(b, "Baker"), get(b, "Stoker")
	turn(b, stoker)
	check("Baker: the whole team starts with Regen", guard.regen and baker.regen and stoker.regen)
	check("Baker: the start Regen lasts its turns (one used on this turn)", guard.regen.ticks == turns and stoker.regen.ticks == turns - 1)
	check("Baker: enemies get no Regen", get(b, "Grunt", "E").regen == nil)
	guard.rally = 0
	turn(b, guard)
	check("Baker: no Rally while the Regen lasts", guard.rally == 0)
	guard.regen.ticks = 1
	table.insert(b.queue, 1, guard.id)
	b:startTurn()
	check("Baker: an ally whose Regen runs out gets Rally for that turn", guard.regen == nil and guard.rally == 1)
	b:endTurn()
	check("Baker: that Rally ends with the turn", guard.rally == 0)

	b = fight({ Front = { "Guard" }, Back = { "Baker", "Stoker" } })
	guard, baker, stoker = get(b, "Guard"), get(b, "Baker"), get(b, "Stoker")
	guard.hp, stoker.hp = 1000, 9990
	local v = value("Baker", "FreshBread")
	act(b, baker, "FreshBread")
	check("Baker: Fresh Bread heals every ally by a share of max health", guard.hp == 1000 + math.floor(HP * v))
	check("Baker: Fresh Bread never heals past max health", stoker.hp == HP)
	check("Baker: Fresh Bread gives everyone Regen", guard.regen and baker.regen and stoker.regen and guard.regen.ticks == Effects.REGEN_TICKS)
end

hero("Bellringer")
do
	local b = fight({ Front = { "Guard" }, Back = { "Bellringer", "Herbalist" } })
	local guard, bell, herb, grunt = get(b, "Guard"), get(b, "Bellringer"), get(b, "Herbalist"), get(b, "Grunt", "E")
	dot(guard, "burns", 10, 3, grunt)
	dot(guard, "poisons", 10, 3, grunt)
	guard.marked, guard.chill = true, 2
	herb.marked = true
	turn(b, bell)
	check("Bellringer: clears every debuff from the ally with the most", #guard.burns == 0 and #guard.poisons == 0 and not guard.marked and guard.chill == 0)
	check("Bellringer: only one ally per turn", herb.marked)
	check("Bellringer: the cleansed ally also gets Rally for 1 turn", guard.rally == 1 and herb.rally == 0)
	turn(b, bell)
	check("Bellringer: the next turn clears the next ally", not herb.marked)
	guard.rally = 0
	turn(b, bell)
	check("Bellringer: no Rally when there is nothing to clear", guard.rally == 0)

	b = fight({ Front = { "Guard" }, Back = { "Bellringer", "Herbalist" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	guard, bell, herb = get(b, "Guard"), get(b, "Bellringer"), get(b, "Herbalist")
	grunt = get(b, "Grunt", "E")
	guard.marked = true
	dot(herb, "poisons", 10, 3, grunt)
	bell.chill = 2
	local events = act(b, bell, "GreatBell")
	check("Bellringer: Great Bell clears the whole team", not guard.marked and #herb.poisons == 0 and bell.chill == 0)
	local v = value("Bellringer", "GreatBell")
	check("Bellringer: Great Bell hits every enemy", near(took(events, grunt), ATK * v) and near(took(events, get(b, "Slinger", "E")), ATK * v))
end

hero("Lancer")
do
	local pierce = value("Lancer")
	local extra = HeroData.Lancer.passive.team
	local b = fight({ Front = { "Lancer" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	local lancer, grunt, s1, s2 = get(b, "Lancer"), get(b, "Grunt", "E"), get(b, "Slinger", "E", 1), get(b, "Slinger", "E", 2)
	local events = act(b, lancer)
	check("Lancer: hits the front-row target", took(events, grunt) == ATK)
	check("Lancer: also hits one back-row enemy", near(took(events, s1), ATK * pierce) and took(events, s2) == 0)
	grunt.chill = 2
	events = act(b, lancer)
	check("Lancer: more damage to enemies with a debuff", near(took(events, grunt), ATK * (1 + extra)) and near(took(events, s1), ATK * pierce))

	b = fight({ Front = { "Lancer" }, Back = {} }, { Front = { "Grunt", "Grunt" }, Back = { "Slinger" } })
	lancer = get(b, "Lancer")
	local g1, g2, s = get(b, "Grunt", "E", 1), get(b, "Grunt", "E", 2), get(b, "Slinger", "E")
	events = act(b, lancer, "Charge")
	local v = value("Lancer", "Charge")
	check("Lancer: Charge hits every front-row enemy", near(took(events, g1), ATK * v) and near(took(events, g2), ATK * v))
	check("Lancer: Charge leaves the back row alone", took(events, s) == 0)

	b = fight({ Front = { "Lancer" }, Back = {} }, { Front = {}, Back = { "Slinger", "Slinger" } })
	lancer = get(b, "Lancer")
	events = act(b, lancer, "Charge")
	check("Lancer: Charge with no front row hits only one back-row enemy",
		near(took(events, get(b, "Slinger", "E", 1)), ATK * v) and took(events, get(b, "Slinger", "E", 2)) == 0)
end

-------------------------------------------------------------------------------
-- Epic
-------------------------------------------------------------------------------

hero("Warden")
do
	says("Warden", "passive", T.FRONT_SHIELD_RATIO * 100, "%")
	says("Warden", "Taunt", T.TAUNT_TURNS, " turns")
	says("Warden", "Bulwark", T.BULWARK_SHIELD_RATIO * 100, "%")
	local b = fight({ Front = { "Guard", "Warden" }, Back = { "Herbalist" } }, nil, nil, true)
	local guard, warden, herb = get(b, "Guard"), get(b, "Warden"), get(b, "Herbalist")
	turn(b, herb)
	check("Warden: the front row starts with a Shield", guard.shield == math.floor(HP * T.FRONT_SHIELD_RATIO) and warden.shield == guard.shield)
	check("Warden: the back row gets no start Shield", herb.shield == 0)

	b = fight({ Front = { "Guard", "Warden" }, Back = { "Herbalist" } }, { Front = { "Grunt" }, Back = { "Lurker" } })
	guard, warden, herb = get(b, "Guard"), get(b, "Warden"), get(b, "Herbalist")
	local grunt, lurker = get(b, "Grunt", "E"), get(b, "Lurker", "E")
	local events = act(b, grunt)
	check("Taunt: without it the front slot 1 is hit", took(events, guard) > 0)
	act(b, warden, "Taunt")
	check("Warden: Taunt lasts its turns", warden.taunt == T.TAUNT_TURNS)
	events = act(b, grunt)
	check("Warden: Taunt draws single-target attacks", took(events, warden) > 0 and took(events, guard) == 0)
	events = act(b, lurker)
	check("Warden: Taunt also draws an enemy that skips the front row", took(events, warden) > 0 and took(events, herb) == 0)
	turn(b, warden)
	check("Warden: Taunt counts down on his turn", warden.taunt == T.TAUNT_TURNS - 1)
	events = turn(b, warden)
	check("Warden: Taunt ends after its turns", warden.taunt == 0 and count(events, "tauntEnd") == 1)

	-- Last Bastion (evolution): the Warden takes the hit for an ally, and its effects too (Earl 2026-12-22).
	b = fight({ Front = { "Guard", "Warden" }, Back = {} }, { Front = { "Tracker" }, Back = {} }, { enemyHeroMult = 1 })
	guard, warden = get(b, "Guard"), get(b, "Warden")
	local tracker = get(b, "Tracker", "E")
	warden.evoState.bastionEnd = warden.turnsTaken + 5
	events = act(b, tracker)
	check("Last Bastion: the Warden takes the hit", took(events, warden) > 0 and took(events, guard) == 0)
	check("Last Bastion: the Warden takes its Poison and Mark", #warden.poisons > 0 and warden.marked and #guard.poisons == 0 and not guard.marked)

	-- Effects that evolutions add after a whole basic attack go to the Warden as well.
	b = fight({ Front = { "Guard", "Warden" }, Back = {} }, { Front = { "Lancer" }, Back = {} }, { enemyHeroMult = 1, enemyEvo = { Lancer = "B" } })
	guard, warden = get(b, "Guard"), get(b, "Warden")
	warden.evoState.bastionEnd = warden.turnsTaken + 5
	act(b, get(b, "Lancer", "E"))
	check("Last Bastion: the Warden takes an evolution's Mark", warden.marked and not guard.marked)

	-- Taunt also draws abilities with their own aim (Earl 2026-12-22).
	b = fight({ Front = { "Warden" }, Back = { "Herbalist" } }, { Front = { "Grunt" }, Back = { "Sniper" } }, { enemyHeroMult = 1 })
	warden, herb = get(b, "Warden"), get(b, "Herbalist")
	local esniper = get(b, "Sniper", "E")
	herb.hp = 50
	warden.taunt = 2
	events = act(b, esniper, "LongShot")
	check("Warden: Taunt draws Long Shot away from the weakest", took(events, warden) > 0 and took(events, herb) == 0)

	b = fight({ Front = { "Warden" }, Back = {} })
	warden = get(b, "Warden")
	act(b, warden, "Bulwark")
	check("Warden: Bulwark shields himself", warden.shield == math.floor(HP * T.BULWARK_SHIELD_RATIO))
	warden.cooldowns[index(warden, "Bulwark")] = 0
	check("Warden: Bulwark can't be used while he has a Shield", not ready(b, warden, "Bulwark"))
	warden.shield = 0
	check("Warden: Bulwark is ready again once the Shield breaks", ready(b, warden, "Bulwark"))
	-- Taunt on a fallen unit ends.
	warden.taunt = 2
	warden.hp = 1
	b:applyDamage(warden, 100, get(b, "Grunt", "E").id, "attack", {})
	check("Warden: a fallen Warden no longer Taunts", not warden.alive and warden.taunt == 0)
end

hero("StormCaller")
do
	local chain = value("StormCaller")
	local b = fight({ Front = { "Guard" }, Back = { "StormCaller" } }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	local storm, grunt, s1, s2 = get(b, "StormCaller"), get(b, "Grunt", "E"), get(b, "Slinger", "E", 1), get(b, "Slinger", "E", 2)
	dot(s1, "poisons", 1, 3, get(b, "Guard"))
	local events = act(b, storm)
	check("Storm Caller: basic attack hits the target", took(events, grunt) == ATK)
	local each = HeroData.StormCaller.passive.team
	check("Storm Caller: lightning hits other enemies with a debuff", near(took(events, s1), ATK * (chain + each)))
	check("Storm Caller: no lightning on enemies without a debuff", took(events, s2) == 0)
	s1.chill, s1.marked = 2, true
	events = act(b, storm)
	check("Storm Caller: more lightning damage for each debuff", near(took(events, s1), ATK * (chain + each * 3) * (1 + Effects.MARK_BONUS)))
	s1.chill, s1.marked = 0, false
	events = act(b, storm, "Thunderclap")
	local v = value("StormCaller", "Thunderclap")
	check("Storm Caller: Thunderclap hits every enemy", near(took(events, grunt), ATK * v) and near(took(events, s2), ATK * v))
	check("Storm Caller: Thunderclap deals double to debuffed enemies", near(took(events, s1), ATK * v * 2))
	check("Storm Caller: abilities don't set off the lightning", count(events, "damage") == 3)

	b = fight({ Front = { "Guard" }, Back = { "StormCaller" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	storm = get(b, "StormCaller")
	events = act(b, storm, "StaticField")
	v = value("StormCaller", "StaticField")
	check("Storm Caller: Static Field hits every enemy", near(took(events, get(b, "Grunt", "E")), ATK * v) and near(took(events, get(b, "Slinger", "E")), ATK * v))
	check("Storm Caller: Static Field Marks every enemy", get(b, "Grunt", "E").marked and get(b, "Slinger", "E").marked)
end

hero("Duelist")
do
	local back = value("Duelist")
	local b = fight({ Front = { "Duelist" }, Back = {} })
	local duelist, grunt = get(b, "Duelist"), get(b, "Grunt", "E")
	local events = act(b, grunt)
	check("Duelist: strikes back when hit", near(took(events, grunt), ATK * back))
	check("Duelist: one strike back per hit", count(events, "damage", grunt) == 1)
	b.turn += 1
	events = act(b, grunt)
	check("Duelist: again in the next turn", count(events, "damage", grunt) == 1)
	events = act(b, grunt)
	check("Duelist: only once per turn", count(events, "damage", grunt) == 0)
	dot(duelist, "burns", 50, 1, grunt)
	events = turn(b, duelist)
	check("Duelist: no strike back on Burn ticks", took(events, grunt) == 0)

	b = fight({ Front = { "Guard", "Duelist" }, Back = { "Stoker" } }, { Front = { "Grunt" }, Back = { "Lurker" } })
	local ally, back1 = get(b, "Guard"), get(b, "Stoker")
	duelist, grunt = get(b, "Duelist"), get(b, "Grunt", "E")
	ally.slot, duelist.slot = 1, 2
	events = act(b, grunt)
	check("Duelist: strikes back for a front-row ally", took(events, ally) > 0 and near(took(events, grunt), ATK * back))
	b.turn += 1
	local lurker = get(b, "Lurker", "E")
	events = act(b, lurker)
	check("Duelist: not for the back row", took(events, back1) > 0 and took(events, lurker) == 0)

	-- Two Duelists: a strike back never sets off another strike back.
	b = fight({ Front = { "Duelist" }, Back = {} }, { Front = { "Duelist" }, Back = {} }, { pvp = {} })
	local mine, theirs = get(b, "Duelist"), get(b, "Duelist", "E")
	events = act(b, mine)
	check("Duelist: strike backs don't chain", count(events, "damage", mine) == 1 and count(events, "damage", theirs) == 1)

	b = fight({ Front = { "Duelist", "Guard" }, Back = {} })
	duelist, grunt = get(b, "Duelist"), get(b, "Grunt", "E")
	local guard = get(b, "Guard")
	duelist.slot, guard.slot = 2, 1
	act(b, duelist, "EnGarde")
	check("Duelist: En Garde Taunts for its turns", duelist.taunt == T.TAUNT_TURNS)
	events = act(b, grunt)
	check("Duelist: En Garde draws attacks (and he strikes back)", took(events, duelist) > 0 and took(events, guard) == 0 and took(events, grunt) > 0)

	b = fight({ Front = { "Duelist" }, Back = {} })
	duelist, grunt = get(b, "Duelist"), get(b, "Grunt", "E")
	events = act(b, duelist, "Flurry")
	local v = value("Duelist", "Flurry")
	check("Duelist: Flurry hits one enemy 3 times", count(events, "damage", grunt) == 3 and near(took(events, grunt), 3 * math.floor(ATK * v)))
	b = fight({ Front = { "Duelist" }, Back = {} }, { Front = { "Grunt", "Grunt" }, Back = {} })
	duelist = get(b, "Duelist")
	local g1, g2 = get(b, "Grunt", "E", 1), get(b, "Grunt", "E", 2)
	g1.hp = 1
	events = act(b, duelist, "Flurry")
	check("Duelist: Flurry's later hits are lost if the target falls (not passed on)", not g1.alive and took(events, g2) == 0)
end

hero("Puppeteer")
do
	local b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	local pup, guard = get(b, "Puppeteer"), get(b, "Guard")
	local grunt, s1, s2 = get(b, "Grunt", "E"), get(b, "Slinger", "E", 1), get(b, "Slinger", "E", 2)
	dot(grunt, "burns", 30, 2, guard)
	grunt.marked = true
	s1.chill = 2 -- s1 has one debuff, s2 none: s2 gets the copies
	local events = act(b, pup)
	check("Puppeteer: copies the target's Burn to the enemy with the fewest debuffs", #s2.burns == 1 and s2.burns[1].dmg == 30 and s2.burns[1].ticks == 2)
	check("Puppeteer: copies the Mark too", s2.marked)
	check("Puppeteer: the target keeps its own debuffs", #grunt.burns == 1 and grunt.marked)
	check("Puppeteer: copies go to one enemy only", #s1.burns == 0)
	check("Puppeteer: the hit itself is a plain attack plus the Mark bonus", near(took(events, grunt), ATK * (1 + Effects.MARK_BONUS)))

	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	pup = get(b, "Puppeteer")
	grunt, s1 = get(b, "Grunt", "E"), get(b, "Slinger", "E")
	act(b, pup)
	check("Puppeteer: nothing is copied from a target with no debuffs", #s1.burns == 0 and not s1.marked and s1.chill == 0)

	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	pup = get(b, "Puppeteer")
	grunt, s1 = get(b, "Grunt", "E"), get(b, "Slinger", "E")
	s1.atk = 200
	events = act(b, pup, "PullStrings")
	check("Puppeteer: Pull Strings makes the strongest enemy hit an ally of its own", near(took(events, grunt), 200 * value("Puppeteer", "PullStrings")))
	check("Puppeteer: the puppet does not hit itself when it has allies", took(events, s1) == 0)

	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } })
	pup, grunt = get(b, "Puppeteer"), get(b, "Grunt", "E")
	check("Puppeteer: Pull Strings is not offered against a lone enemy, which would hit itself", not ready(b, pup, "PullStrings"))
	events = {}
	b:runAbility(pup, pup.def.abilities[index(pup, "PullStrings")], events)
	check("Puppeteer: Pull Strings never makes an enemy hit itself", took(events, grunt) == 0)

	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	pup, guard = get(b, "Puppeteer"), get(b, "Guard")
	grunt, s1, s2 = get(b, "Grunt", "E"), get(b, "Slinger", "E", 1), get(b, "Slinger", "E", 2)
	check("Puppeteer: Tangle is not offered when no enemy has a debuff", not ready(b, pup, "Tangle"))
	dot(s1, "poisons", 12, 3, guard)
	s1.marked = true
	grunt.chill = 2
	act(b, pup, "Tangle")
	check("Puppeteer: Tangle copies the debuffs of the enemy with the most onto every other enemy",
		#grunt.poisons == 1 and grunt.marked and #s2.poisons == 1 and s2.marked)
	check("Puppeteer: Tangle keeps the copied Poison's numbers", s2.poisons[1].dmg == 12)

	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	pup, guard = get(b, "Puppeteer"), get(b, "Guard")
	grunt, s1 = get(b, "Grunt", "E"), get(b, "Slinger", "E")
	for i = 1, 3 do
		dot(grunt, "burns", i, 3, guard)
		dot(grunt, "poisons", 10 * i, 3, guard)
	end
	act(b, pup)
	check("Puppeteer: a copy carries only the newest Burn and Poison",
		#s1.burns == 1 and s1.burns[1].dmg == 3 and #s1.poisons == 1 and s1.poisons[1].dmg == 30)
	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } })
	pup, grunt = get(b, "Puppeteer"), get(b, "Grunt", "E")
	grunt.marked = true
	check("Puppeteer: Tangle is not offered against a single enemy", not ready(b, pup, "Tangle"))

	-- A Burn-proof floor keeps Burn off enemies; a copied Burn should not get through either.
	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Front = { "Grunt" }, Back = { "Slinger" } }, { rules = { "BurnProof" } })
	pup, guard = get(b, "Puppeteer"), get(b, "Guard")
	grunt, s1 = get(b, "Grunt", "E"), get(b, "Slinger", "E")
	dot(grunt, "burns", 30, 2, guard)
	act(b, pup)
	check("Puppeteer: copied Burn respects a Burn-proof floor", #s1.burns == 0)
end

hero("Sniper")
do
	local b = fight({ Front = { "Guard" }, Back = { "Sniper" } }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	local sniper, grunt, s1, s2 = get(b, "Sniper"), get(b, "Grunt", "E"), get(b, "Slinger", "E", 1), get(b, "Slinger", "E", 2)
	s2.hp = 4000
	local events = act(b, sniper)
	check("Sniper: always targets the enemy with the least health, even in the back", took(events, s2) == ATK and took(events, grunt) == 0)

	-- An extra action after defeating a Marked enemy, once per round.
	s2.hp, s2.marked = 50, true
	b.queue = {}
	events = act(b, sniper)
	check("Sniper: defeating a Marked enemy gives an extra action", not s2.alive and b.queue[1] == sniper.id and count(events, "extraTurn") == 1)
	s1.hp, s1.marked = 50, true
	b.queue = {}
	act(b, sniper)
	check("Sniper: only once per round", not s1.alive and #b.queue == 0)
	b.round += 1
	grunt.hp, grunt.marked = 50, true
	act(b, sniper)
	check("Sniper: again in the next round", #b.queue == 1)

	b = fight({ Front = { "Guard" }, Back = { "Sniper" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	sniper, grunt, s1 = get(b, "Sniper"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	grunt.hp = 50
	b.queue = {}
	act(b, sniper)
	check("Sniper: no extra action after defeating an unmarked enemy", not grunt.alive and #b.queue == 0)

	b = fight({ Front = { "Guard" }, Back = { "Sniper" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	sniper, grunt, s1 = get(b, "Sniper"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	s1.hp = 5000
	events = act(b, sniper, "LineUp")
	check("Sniper: Line Up hits the weakest enemy and Marks it", near(took(events, s1), ATK * value("Sniper", "LineUp")) and s1.marked)
	events = act(b, sniper, "LongShot")
	check("Sniper: Long Shot hits the weakest enemy and keeps the Mark", near(took(events, s1), ATK * value("Sniper", "LongShot") * (1 + Effects.MARK_BONUS)) and s1.marked)

	-- Taunt beats his targeting on basic attacks and on his abilities (Earl 2026-12-22, replacing Gabr's 2026-12-19 call).
	b = fight({ Front = { "Guard" }, Back = { "Sniper" } }, { Front = { "Duelist" }, Back = { "Slinger" } }, { enemyHeroMult = 1 })
	sniper = get(b, "Sniper")
	local duelist, slinger = get(b, "Duelist", "E"), get(b, "Slinger", "E")
	slinger.hp = 100
	duelist.taunt = 2
	events = act(b, sniper)
	check("Sniper: a Taunting enemy draws his basic attack", took(events, duelist) > 0)
	events = act(b, sniper, "LongShot")
	check("Sniper: a Taunting enemy draws his abilities too", took(events, duelist) > 0 and took(events, slinger) == 0)
end

hero("Lamplighter")
do
	local cap = value("Lamplighter")
	local b = fight({ Front = { "Guard" }, Back = { "Lamplighter", "Herbalist" } })
	local lamp, guard, herb = get(b, "Lamplighter"), get(b, "Guard"), get(b, "Herbalist")
	local heal = value("Lamplighter", "WarmLight")
	guard.hp, herb.hp = 2000, 9000
	act(b, lamp, "WarmLight")
	check("Lamplighter: Warm Light heals the weakest ally", guard.hp == 2000 + math.floor(HP * heal) and herb.hp == 9000)
	check("Lamplighter: no Shield when nothing overheals", guard.shield == 0)

	b = fight({ Front = { "Guard" }, Back = { "Lamplighter", "Herbalist" } })
	lamp, guard = get(b, "Lamplighter"), get(b, "Guard")
	guard.hp = HP - 500
	b:heal(guard, 1000, lamp.id, {})
	check("Lamplighter: healing past full becomes a Shield", guard.hp == HP and guard.shield == 500)
	b:heal(guard, HP, lamp.id, {})
	check("Lamplighter: the Shield stops at its cap", guard.shield == math.floor(HP * cap))
	b:heal(get(b, "Herbalist"), 300, get(b, "Herbalist").id, {})
	check("Lamplighter: works on anyone's healing", get(b, "Herbalist").shield == 300)

	local burnTurns = HeroData.Lamplighter.passive.triggers[1].turns
	local function broken(who: string?, how: ((any, any, any) -> ())?): any
		local f = fight({ Front = { "Guard" }, Back = { "Lamplighter", "Herbalist" } })
		local g, foe = get(f, "Guard"), get(f, "Grunt", "E")
		g.shield, g.shieldSource = 20, get(f, who or "Lamplighter").id
		if how then
			how(f, g, foe)
		end
		act(f, foe)
		return foe
	end
	local foe = broken()
	check("Lamplighter: an enemy that breaks a Shield she gave is Burned", #foe.burns == 1 and foe.burns[1].ticks == burnTurns)
	check("Lamplighter: not for a Shield another hero gave", #broken("Herbalist").burns == 0)
	check("Lamplighter: not while the Shield holds", #broken(nil, function(_, g)
		g.shield = 5000
	end).burns == 0)
	b = fight({ Front = { "Guard" }, Back = { "Lamplighter" } })
	lamp, guard = get(b, "Lamplighter"), get(b, "Guard")
	guard.shield, guard.shieldSource = 20, lamp.id
	dot(guard, "burns", 100, 2, get(b, "Grunt", "E"))
	turn(b, guard)
	check("Lamplighter: a Burn that breaks it is no hit", guard.shield == 0 and #get(b, "Grunt", "E").burns == 0)

	b = fight({ Front = { "Guard" }, Back = { "Lamplighter", "Herbalist" } })
	lamp, guard = get(b, "Lamplighter"), get(b, "Guard")
	lamp.hp = 1
	b:applyDamage(lamp, 50, get(b, "Grunt", "E").id, "attack", {})
	b:heal(guard, 1000, guard.id, {})
	check("Lamplighter: no overheal Shield once she has fallen", guard.shield == 0)

	b = fight({ Front = { "Guard" }, Back = { "Lamplighter", "Herbalist" } })
	lamp, guard, herb = get(b, "Lamplighter"), get(b, "Guard"), get(b, "Herbalist")
	guard.hp, herb.hp, lamp.hp = 1000, 2000, 3000
	act(b, lamp, "Fireflies")
	local f = math.floor(HP * value("Lamplighter", "Fireflies"))
	check("Lamplighter: Fireflies heals the whole team", guard.hp == 1000 + f and herb.hp == 2000 + f and lamp.hp == 3000 + f)
end

-------------------------------------------------------------------------------
-- Legendary
-------------------------------------------------------------------------------

hero("Pyre")
do
	local team = HeroData.Pyre.passive.team or 0
	local burn = math.floor(ATK * Effects.BURN_RATIO * (1 + team))
	local b = fight({ Front = { "Guard" }, Back = { "Pyre", "Stoker" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	local pyre, stoker, grunt, s = get(b, "Pyre"), get(b, "Stoker"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	act(b, pyre)
	check("Pyre: attacks Burn for her longer time", #grunt.burns == 1 and grunt.burns[1].ticks == Effects.PYRE_ATTACK_BURN_TICKS)
	check("Pyre: her own Burns get the team bonus", grunt.burns[1].dmg == burn)
	act(b, stoker)
	check("Pyre: allies' Burns get the team bonus while she stands", grunt.burns[2].dmg == burn and grunt.burns[2].ticks == Effects.BURN_TICKS)

	act(b, pyre, "Flare")
	check("Pyre: Flare Burns every enemy for its turns", #s.burns == 1 and s.burns[1].ticks == Effects.FLARE_BURN_TICKS)

	b = fight({ Front = { "Guard" }, Back = { "Pyre" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	pyre, grunt, s = get(b, "Pyre"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	local events = act(b, pyre, "Flare")
	check("Pyre: Flare deals no direct damage", count(events, "damage") == 0)

	b = fight({ Front = { "Guard" }, Back = { "Pyre" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	pyre, grunt, s = get(b, "Pyre"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	local guard = get(b, "Guard")
	dot(grunt, "burns", 20, 1, guard)
	dot(s, "burns", 80, 3, guard)
	events = act(b, pyre, "Detonate")
	check("Pyre: Detonate picks the enemy with the most Burn left and deals it all", took(events, s) == 240 and took(events, grunt) == 0)
	check("Pyre: Detonate ends that enemy's Burns", #s.burns == 0 and #grunt.burns == 1)
	check("Pyre: Detonate does not Burn again", #s.burns == 0)
	b = fight({ Front = { "Guard" }, Back = { "Pyre" } })
	pyre, grunt = get(b, "Pyre"), get(b, "Grunt", "E")
	events = act(b, pyre, "Detonate")
	check("Pyre: Detonate deals at least its minimum", near(took(events, grunt), ATK * value("Pyre", "Detonate")))

	-- Her team bonus stops once she falls.
	b = fight({ Front = { "Guard" }, Back = { "Pyre", "Stoker" } })
	pyre, stoker, grunt = get(b, "Pyre"), get(b, "Stoker"), get(b, "Grunt", "E")
	pyre.hp = 1
	b:applyDamage(pyre, 50, grunt.id, "attack", {})
	act(b, stoker)
	check("Pyre: no team bonus once she has fallen", grunt.burns[1].dmg == math.floor(ATK * Effects.BURN_RATIO))
end

hero("Alchemist")
do
	local team = HeroData.Alchemist.passive.team or 0
	local poison = math.floor(ATK * Effects.POISON_RATIO * (1 + team))
	local b = fight({ Front = { "Guard" }, Back = { "Alchemist", "Tracker" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	local alch, tracker, grunt, s = get(b, "Alchemist"), get(b, "Tracker"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	act(b, alch)
	check("Alchemist: attacks Poison", #grunt.poisons == 1 and grunt.poisons[1].source == alch.id)
	check("Alchemist: her Poisons get the team bonus", grunt.poisons[1].dmg == poison)
	act(b, tracker)
	check("Alchemist: allies' Poisons get the team bonus", grunt.poisons[2].dmg == poison)

	local events = act(b, alch, "ToxicCloud")
	local v = value("Alchemist", "ToxicCloud")
	check("Alchemist: Toxic Cloud hits every enemy", near(took(events, s), ATK * v))
	check("Alchemist: Toxic Cloud Poisons every enemy", #s.poisons == 1 and #grunt.poisons == 3)

	b = fight({ Front = { "Guard" }, Back = { "Alchemist", "Herbalist" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	alch = get(b, "Alchemist")
	local guard, herb = get(b, "Guard"), get(b, "Herbalist")
	grunt, s = get(b, "Grunt", "E"), get(b, "Slinger", "E")
	check("Alchemist: Catalyst is not offered when no enemy is Poisoned", not ready(b, alch, "Catalyst"))
	dot(grunt, "poisons", 50, 3, alch)
	dot(grunt, "poisons", 20, 2, guard)
	dot(s, "poisons", 30, 1, alch)
	guard.hp, herb.hp, alch.hp = 5000, 5000, 5000
	events = act(b, alch, "Catalyst")
	check("Alchemist: Catalyst deals every enemy's remaining Poison at once", took(events, grunt) == 190 and took(events, s) == 30)
	check("Alchemist: Catalyst ends the Poisons", #grunt.poisons == 0 and #s.poisons == 0)
	local share = math.floor(220 * value("Alchemist", "Catalyst") / 3)
	check("Alchemist: the team shares healing from the damage dealt", guard.hp == 5000 + share and herb.hp == 5000 + share and alch.hp == 5000 + share)

	b = fight({ Front = { "Guard" }, Back = { "Alchemist" } })
	alch, grunt = get(b, "Alchemist"), get(b, "Grunt", "E")
	grunt.shield = 1000
	dot(grunt, "poisons", 100, 2, alch)
	get(b, "Guard").hp = 5000
	act(b, alch, "Catalyst")
	check("Alchemist: Catalyst heals only for health the enemies lost", get(b, "Guard").hp == 5000 + math.floor(100 * value("Alchemist", "Catalyst") / 2))
end

-- Catalyst counts as ready when the only Poisoned enemy sits in a snow globe, then does nothing.
do
	local b = fight({ Front = { "Guard" }, Back = { "Alchemist", "SnowglobeKeeper" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	local alch, s = get(b, "Alchemist"), get(b, "Slinger", "E")
	trapFoe(b, s, get(b, "SnowglobeKeeper"))
	dot(s, "poisons", 50, 3, alch)
	local offered = ready(b, alch, "Catalyst")
	local events = if offered then act(b, alch, "Catalyst") else {}
	check("Alchemist: Catalyst is not offered when the only Poison is inside a snow globe", not offered or count(events, "damage") > 0)
end

hero("FrostKnight")
do
	local own = value("FrostKnight")
	local team = HeroData.FrostKnight.passive.team or 0
	local b = fight({ Front = { "FrostKnight" }, Back = { "Stoker" } })
	local fk, stoker, grunt = get(b, "FrostKnight"), get(b, "Stoker"), get(b, "Grunt", "E")
	grunt.chill = 2
	local events = act(b, stoker)
	check("Frost Knight: the team deals more to Chilled enemies", near(took(events, grunt), ATK * (1 + team)))
	events = act(b, fk)
	check("Frost Knight: front row, he deals more again to Chilled enemies", near(took(events, grunt), ATK * (1 + team) * (1 + own)))
	grunt.chill = 0
	events = act(b, fk)
	check("Frost Knight: no bonus on enemies that aren't Chilled", took(events, grunt) == ATK)

	b = fight({ Front = { "Guard" }, Back = { "FrostKnight" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	fk = get(b, "FrostKnight")
	act(b, fk)
	check("Frost Knight: back row, his attacks Chill every enemy", get(b, "Grunt", "E").chill > 0 and get(b, "Slinger", "E").chill > 0)
	get(b, "Grunt", "E").chill = 2
	events = act(b, fk)
	check("Frost Knight: back row, no extra damage of his own", near(took(events, get(b, "Grunt", "E")), ATK * (1 + team)))

	b = fight({ Front = { "FrostKnight" }, Back = {} })
	fk, grunt = get(b, "FrostKnight"), get(b, "Grunt", "E")
	events = act(b, fk, "GlacierCut")
	check("Frost Knight: Glacier Cut hits and Chills", near(took(events, grunt), ATK * value("FrostKnight", "GlacierCut")) and grunt.chill == Effects.CHILL_TICKS)
	act(b, fk, "IceArmor")
	check("Frost Knight: Ice Armor shields himself", fk.shield == math.floor(HP * value("FrostKnight", "IceArmor")))
	fk.cooldowns[index(fk, "IceArmor")] = 0
	check("Frost Knight: Ice Armor can't be used while he has a Shield", not ready(b, fk, "IceArmor"))

	-- The team bonus also helps Burn? No: only hits. Burn ticks stay plain.
	b = fight({ Front = { "FrostKnight" }, Back = {} })
	grunt = get(b, "Grunt", "E")
	grunt.chill = 3
	dot(grunt, "burns", 100, 1, get(b, "FrostKnight"))
	events = turn(b, grunt)
	check("Frost Knight: the team bonus is for hits, not Burn ticks", took(events, grunt, "burn") == 100)
end

hero("Conductor")
do
	local turns = HeroData.Conductor.passive.turns
	local team = HeroData.Conductor.passive.team or 0
	says("Conductor", "passive", turns, " turns")
	local b = fight({ Front = { "Guard" }, Back = { "Conductor", "Stoker" } }, nil, nil, true)
	local cond, guard, stoker, grunt = get(b, "Conductor"), get(b, "Guard"), get(b, "Stoker"), get(b, "Grunt", "E")
	turn(b, cond)
	check("Conductor: the whole team starts with Rally", guard.rally > 0 and stoker.rally == turns and cond.rally == turns - 1)
	check("Conductor: enemies get no Rally", grunt.rally == 0)
	local events = act(b, stoker)
	check("Conductor: Rally deals its bonus plus his team bonus", near(took(events, grunt), ATK * (1 + Effects.RALLY_BONUS + team)))

	b = fight({ Front = { "Guard" }, Back = { "Conductor", "Stoker" } })
	cond, guard, stoker = get(b, "Conductor"), get(b, "Guard"), get(b, "Stoker")
	act(b, cond, "Crescendo")
	check("Conductor: Crescendo Rallies the whole team", guard.rally == Effects.RALLY_TICKS and stoker.rally == Effects.RALLY_TICKS and cond.rally == Effects.RALLY_TICKS)

	b = fight({ Front = { "Guard" }, Back = { "Conductor", "Tracker" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	cond = get(b, "Conductor")
	local tracker = get(b, "Tracker")
	check("Conductor: Encore is not offered before an ally used an ability", not ready(b, cond, "Encore"))
	act(b, tracker, "Volley")
	cond.atk = 200
	grunt = get(b, "Grunt", "E")
	local before = #grunt.poisons
	events = act(b, cond, "Encore")
	check("Conductor: Encore repeats the ally's last ability with his own attack", near(took(events, get(b, "Slinger", "E")), 200 * value("Tracker", "Volley")))
	check("Conductor: Encore uses his own passive, not the ally's (no Poison)", #grunt.poisons == before)
	check("Conductor: Encore goes on its own cooldown", cond.cooldowns[index(cond, "Encore")] > 0)
	check("Conductor: his own abilities are never the one Encore repeats", b.lastAbility.P.id == "Volley")
	act(b, cond, "Crescendo")
	check("Conductor: Crescendo is not saved for Encore", b.lastAbility.P.id == "Volley")

	usedAbility.Encore = true
end

-- Encore of Snowglobe globes and heals the Conductor's own most hurt ally.
do
	local b = fight({ Front = { "Guard" }, Back = { "Conductor", "SnowglobeKeeper" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	local cond, keeper, guard = get(b, "Conductor"), get(b, "SnowglobeKeeper"), get(b, "Guard")
	keeper.hp = 3000
	act(b, keeper, "Snowglobe")
	turn(b, keeper) -- the globe breaks
	guard.hp = 2000
	act(b, cond, "Encore")
	check("Conductor: Encore of Snowglobe globes and heals the most hurt ally", guard.trapped == T.GLOBE_TURNS and guard.hp == 2000 + math.floor(HP * value("SnowglobeKeeper", "Snowglobe")))
end

-- Copied Poison respects a Poison-proof floor too.
do
	local b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Front = { "Grunt" }, Back = { "Slinger" } }, { rules = { "PoisonProof" } })
	local pup, grunt, s = get(b, "Puppeteer"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	dot(grunt, "poisons", 30, 2, get(b, "Guard"))
	grunt.marked = true
	act(b, pup)
	check("Puppeteer: copied Poison respects a Poison-proof floor, the Mark still copies", #s.poisons == 0 and s.marked)
end

-------------------------------------------------------------------------------
-- Mythic
-------------------------------------------------------------------------------

hero("Riftwalker")
do
	local per = value("Riftwalker")
	local b = fight({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger" } })
	local rift, grunt, s = get(b, "Riftwalker"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	local events = act(b, rift)
	check("Riftwalker: plain damage with no debuffs on the enemy team", took(events, grunt) == ATK)
	dot(grunt, "burns", 1, 5, rift)
	grunt.chill = 3
	dot(s, "poisons", 1, 5, rift)
	dot(s, "poisons", 1, 5, rift) -- two Poisons on one enemy count once
	events = act(b, rift)
	check("Riftwalker: more damage for each debuff kind on each enemy", near(took(events, grunt), ATK * (1 + per * 3)))

	b = fight({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger" } })
	rift, grunt, s = get(b, "Riftwalker"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	events = act(b, rift, "Unravel")
	check("Riftwalker: Unravel hits before its debuffs land", near(took(events, grunt), ATK * value("Riftwalker", "Unravel")))
	check("Riftwalker: Unravel Burns, Poisons and Chills the target", #grunt.burns == 1 and #grunt.poisons == 1 and grunt.chill > 0)
	events = act(b, rift, "RiftTear")
	local v = value("Riftwalker", "RiftTear")
	check("Riftwalker: Rift Tear hits every enemy with the debuff bonus", near(took(events, s), ATK * v * (1 + per * 3)))

	-- Rift Power counts debuffs only up to its cap.
	local cap = HeroData.Riftwalker.passive.cap
	check("Riftwalker: Rift Power has a debuff cap in its text", cap ~= nil and string.find(HeroData.Riftwalker.passive.text, "up to " .. cap .. " debuffs", 1, true) ~= nil)
	b = fight({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	rift = get(b, "Riftwalker")
	for _, foe in foes(b) do
		dot(foe, "burns", 1, 5, rift)
		dot(foe, "poisons", 1, 5, rift)
		foe.chill = 3
	end
	events = act(b, rift)
	check("Riftwalker: Rift Power stops at its cap", near(took(events, get(b, "Grunt", "E")), ATK * (1 + per * math.min(9, cap))))

	-- Rift Tear: every enemy with no debuff copies one from the enemy with the most.
	b = fight({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } })
	rift, grunt = get(b, "Riftwalker"), get(b, "Grunt", "E")
	local s1, s2 = get(b, "Slinger", "E", 1), get(b, "Slinger", "E", 2)
	dot(grunt, "burns", 4, 2, rift)
	dot(grunt, "burns", 7, 3, rift)
	dot(grunt, "poisons", 5, 3, rift)
	s1.chill = 2
	act(b, rift, "RiftTear")
	check("Riftwalker: Rift Tear copies the newest Burn onto a clean enemy", #s2.burns == 1 and s2.burns[1].dmg == 7 and s2.burns[1].ticks == 3 and #s2.poisons == 0)
	check("Riftwalker: Rift Tear copies only one debuff, and only onto enemies with none", #s1.burns == 0 and #s1.poisons == 0 and #grunt.burns == 2)

	-- Void Step: the enemy with the most debuffs, more damage for each (up to 3), then they are spent.
	local w = HeroData.Riftwalker.abilities[3].bonus or 0
	v = value("Riftwalker", "VoidStep")
	b = fight({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger" } })
	rift, grunt, s = get(b, "Riftwalker"), get(b, "Grunt", "E"), get(b, "Slinger", "E")
	events = act(b, rift, "VoidStep")
	check("Riftwalker: Void Step with no debuffs is a plain hit", near(took(events, grunt), ATK * v) and count(events, "damage") == 1)
	rift.cooldowns[index(rift, "VoidStep")] = 0
	dot(s, "burns", 1, 5, rift)
	dot(s, "poisons", 1, 5, rift)
	s.chill = 2
	grunt.chill = 2
	events = act(b, rift, "VoidStep")
	check("Riftwalker: Void Step hits the enemy with the most debuffs, more for each", near(took(events, s), ATK * (v + w * 3) * (1 + per * math.min(4, cap))))
	check("Riftwalker: Void Step spends the debuffs it counted", #s.burns == 0 and #s.poisons == 0 and s.chill == 0 and grunt.chill > 0)
	rift.cooldowns[index(rift, "VoidStep")] = 0
	dot(s, "burns", 1, 5, rift)
	dot(s, "poisons", 1, 5, rift)
	s.marked, s.chill = true, 2
	act(b, rift, "VoidStep")
	check("Riftwalker: Void Step spends at most 3 debuffs", #s.burns == 0 and #s.poisons == 0 and not s.marked and s.chill > 0)

	-- Evolutions: Convergence uses Rift Power's cap; Rift Anchor lays four debuffs.
	b = fight({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } }, { heroEvo = { Riftwalker = "A" } })
	rift = get(b, "Riftwalker")
	for _, foe in foes(b) do
		dot(foe, "burns", 1, 5, rift)
		dot(foe, "poisons", 1, 5, rift)
		foe.chill = 3
	end
	events = act(b, rift, "EvoConvergence")
	local n = math.min(9, cap)
	check("Riftwalker A, Convergence: counts debuffs up to the cap", near(took(events, get(b, "Slinger", "E", 2)), ATK * 0.2 * n * (1 + per * n)))
	b = fight({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = {} }, { heroEvo = { Riftwalker = "B" } })
	rift, grunt = get(b, "Riftwalker"), get(b, "Grunt", "E")
	act(b, rift, "EvoRiftAnchor")
	check("Riftwalker B, Rift Anchor: Burns, Poisons, Chills and Marks one enemy", #grunt.burns == 1 and #grunt.poisons == 1 and grunt.chill > 0 and grunt.marked)

	-- Two Mythics in one team weaken each other.
	local alone = get(BattleEngine.new({ Front = { "Riftwalker" }, Back = {} }, { Front = { "Grunt" }, Back = {} }), "Riftwalker")
	local pair = get(BattleEngine.new({ Front = { "Riftwalker" }, Back = { "Timekeeper" } }, { Front = { "Grunt" }, Back = {} }), "Riftwalker")
	check("Rift Clash: a second Mythic in the team lowers attack and health",
		pair.atk == math.floor(alone.atk * (1 - T.MYTHIC_CLASH)) and pair.maxHp == math.floor(alone.maxHp * (1 - T.MYTHIC_CLASH)))
end

hero("Timekeeper")
do
	local save = value("Timekeeper")
	local loop = HeroData.Timekeeper.passive.turns
	says("Timekeeper", "passive", loop, "nd round")
	local b = fight({ Front = { "Guard" }, Back = { "Timekeeper", "Stoker" } })
	local tk, guard, stoker, grunt = get(b, "Timekeeper"), get(b, "Guard"), get(b, "Stoker"), get(b, "Grunt", "E")
	dot(guard, "burns", 5, 3, grunt)
	guard.marked = true
	guard.hp = 10
	local events = {}
	b:applyDamage(guard, 500, grunt.id, "attack", events)
	check("Timekeeper: an ally who would fall stays in with a share of health", guard.alive and guard.hp == math.floor(HP * save))
	check("Timekeeper: the rescue clears their debuffs", #guard.burns == 0 and not guard.marked)
	check("Timekeeper: the rescue is announced", count(events, "rescue") == 1)
	stoker.hp = 10
	b:applyDamage(stoker, 500, grunt.id, "attack", {})
	check("Timekeeper: only once per battle", not stoker.alive)
	tk.hp = 10
	b = fight({ Front = { "Guard" }, Back = { "Timekeeper" } })
	tk = get(b, "Timekeeper")
	tk.hp = 10
	b:applyDamage(tk, 500, get(b, "Grunt", "E").id, "attack", {})
	check("Timekeeper: she can't save herself", not tk.alive)
	b = fight({ Front = { "Guard" }, Back = { "Timekeeper" } })
	guard = get(b, "Guard")
	dot(guard, "poisons", 500, 3, get(b, "Grunt", "E"))
	guard.hp = 10
	local _, canAct = turn(b, guard, "attack")
	check("Timekeeper: a rescue also works on a Poison tick", guard.alive and guard.hp == math.floor(HP * save) and #guard.poisons == 0)
	check("Timekeeper: the rescued hero still acts", canAct)

	local start = HeroData.Timekeeper.passive.triggers[1].value
	b = fight({ Front = { "Guard" }, Back = { "Timekeeper" } }, nil, nil, true)
	turn(b, get(b, "Guard"))
	check("Timekeeper: the whole team starts with a Shield",
		get(b, "Guard").shield == math.floor(HP * start) and get(b, "Timekeeper").shield == math.floor(HP * start) and get(b, "Grunt", "E").shield == 0)

	-- Time loop: a hero of every rarity, the team acts twice every 2nd round.
	local function queued(team: any): number
		local fb = fight(team)
		fb.round = loop - 1
		fb.queue = {}
		fb:buildRound()
		local n = 0
		for _, id in fb.queue do
			n += if fb.byId[id].side == "P" then 1 else 0
		end
		return n
	end
	local all = { Front = { "Guard", "Warden" }, Back = { "Tracker", "Pyre", "Timekeeper" } }
	check("Timekeeper: with every rarity, the team acts twice every few rounds", queued(all) == 10)
	check("Timekeeper: without every rarity, no time loop", queued({ Front = { "Guard", "Mason" }, Back = { "Tracker", "Pyre", "Timekeeper" } }) == 5)
	local fb = fight(all)
	fb.round = loop
	fb.queue = {}
	fb:buildRound()
	check("Timekeeper: no time loop on the other rounds", #fb.queue == 6)

	b = fight({ Front = { "Guard" }, Back = { "Timekeeper", "Stoker", "Tracker" } })
	tk, stoker = get(b, "Timekeeper"), get(b, "Stoker")
	local tracker = get(b, "Tracker")
	tracker.atk = 150
	b.queue = {}
	act(b, tk, "FastForward")
	check("Timekeeper: Fast Forward gives the strongest DPS ally the next turn", b.queue[1] == tracker.id)
	b = fight({ Front = { "Guard" }, Back = { "Timekeeper" } })
	tk = get(b, "Timekeeper")
	guard = get(b, "Guard")
	b.queue = {}
	act(b, tk, "FastForward")
	check("Timekeeper: Fast Forward with no DPS ally picks any ally", b.queue[1] == guard.id)
	b = fight({ Front = {}, Back = { "Timekeeper" } })
	check("Timekeeper: Fast Forward is not offered when she is alone", not ready(b, get(b, "Timekeeper"), "FastForward"))

	b = fight({ Front = { "Guard", "Warden" }, Back = { "Timekeeper" } })
	tk, guard = get(b, "Timekeeper"), get(b, "Guard")
	local warden = get(b, "Warden")
	check("Timekeeper: Rewind is not offered when nothing is on cooldown", not ready(b, tk, "Rewind"))
	guard.cooldowns[1] = 2
	warden.cooldowns[1], warden.cooldowns[2] = 3, 1
	act(b, tk, "Rewind")
	check("Timekeeper: Rewind resets every other ally's cooldowns", guard.cooldowns[1] == 0 and warden.cooldowns[1] == 0 and warden.cooldowns[2] == 0)
	check("Timekeeper: Rewind does not reset her own", tk.cooldowns[index(tk, "Rewind")] > 0)

	b = fight({ Front = { "Guard" }, Back = { "Timekeeper" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	tk = get(b, "Timekeeper")
	events = act(b, tk, "SlowTime")
	local v = value("Timekeeper", "SlowTime")
	check("Timekeeper: Slow Time hits and Chills every enemy",
		near(took(events, get(b, "Grunt", "E")), ATK * v) and near(took(events, get(b, "Slinger", "E")), ATK * v)
			and get(b, "Grunt", "E").chill > 0 and get(b, "Slinger", "E").chill > 0)
end

hero("SnowglobeKeeper")
do
	says("SnowglobeKeeper", "Snowglobe", T.GLOBE_TURNS, " turn")
	check("Snowglobe Keeper is an event hero", HeroData.SnowglobeKeeper.event == true)

	-- Winter Hush: Chilled enemies deal less damage, while she stands.
	local hush = value("SnowglobeKeeper")
	local b = fight({ Front = { "Stoker" }, Back = { "SnowglobeKeeper" } }, { Front = { "Grunt" }, Back = {} })
	local keeper, stoker, grunt = get(b, "SnowglobeKeeper"), get(b, "Stoker"), get(b, "Grunt", "E")
	local events = act(b, grunt)
	check("Snowglobe Keeper: an enemy that isn't Chilled hits as hard as ever", took(events, stoker) == ATK)
	grunt.chill = 2
	events = act(b, grunt)
	check("Snowglobe Keeper: Winter Hush cuts a Chilled enemy's damage", took(events, stoker) == math.floor(ATK * (1 - hush)))
	keeper.alive = false
	events = act(b, grunt)
	check("Snowglobe Keeper: no Winter Hush once she has fallen", took(events, stoker) == ATK)

	-- Snowglobe: globe and heal the most hurt ally.
	b = fight({ Front = { "Stoker" }, Back = { "SnowglobeKeeper" } }, { Front = { "Grunt" }, Back = {} })
	keeper, stoker, grunt = get(b, "SnowglobeKeeper"), get(b, "Stoker"), get(b, "Grunt", "E")
	check("Snowglobe Keeper: Snowglobe is not offered when everyone is at full health", not ready(b, keeper, "Snowglobe"))
	stoker.hp, keeper.hp = 2000, 5000
	act(b, keeper, "Snowglobe")
	check("Snowglobe Keeper: Snowglobe heals the most hurt ally at once", stoker.hp == 2000 + math.floor(HP * value("SnowglobeKeeper", "Snowglobe")) and keeper.hp == 5000)
	check("Snowglobe Keeper: Snowglobe globes that ally", stoker.trapped == T.GLOBE_TURNS)
	events = act(b, grunt)
	check("Snowglobe Keeper: an ally in the globe can't be hit", took(events, stoker) == 0 and took(events, keeper) > 0)
	events = turn(b, stoker, "attack")
	check("Snowglobe Keeper: the globe breaks after its turn and gives no Rally without Thaw", stoker.trapped == 0 and count(events, "globeBreak") == 1 and stoker.rally == 0)

	-- Flurry Shake and Snow Dome.
	b = fight({ Front = { "Stoker" }, Back = { "SnowglobeKeeper" } }, { Front = { "Grunt" }, Back = { "Slinger" } })
	keeper, stoker = get(b, "SnowglobeKeeper"), get(b, "Stoker")
	events = act(b, keeper, "FlurryShake")
	local v = value("SnowglobeKeeper", "FlurryShake")
	check("Snowglobe Keeper: Flurry Shake hits and Chills every enemy", near(took(events, get(b, "Grunt", "E")), ATK * v) and get(b, "Grunt", "E").chill > 0 and get(b, "Slinger", "E").chill > 0)
	act(b, keeper, "SnowDome")
	local dome = math.floor(HP * value("SnowglobeKeeper", "SnowDome"))
	check("Snowglobe Keeper: Snow Dome Shields every ally", stoker.shield == dome and keeper.shield == dome)

	-- Evolutions: Glass Shelf globes two allies; Thaw gives Rally to an ally leaving the globe.
	b = fight({ Front = { "Stoker", "Guard" }, Back = { "SnowglobeKeeper" } }, nil, { heroEvo = { SnowglobeKeeper = "A" } })
	keeper, stoker = get(b, "SnowglobeKeeper"), get(b, "Stoker")
	local guard = get(b, "Guard")
	stoker.hp, guard.hp = 2000, 3000
	act(b, keeper, "Snowglobe")
	local heal = math.floor(HP * value("SnowglobeKeeper", "Snowglobe"))
	check("Snowglobe Keeper A, Glass Shelf: the two most hurt allies are globed and healed",
		stoker.trapped > 0 and guard.trapped > 0 and keeper.trapped == 0 and stoker.hp == 2000 + heal and guard.hp == 3000 + heal)
	b = fight({ Front = { "Stoker" }, Back = { "SnowglobeKeeper" } }, nil, { heroEvo = { SnowglobeKeeper = "B" } })
	keeper, stoker = get(b, "SnowglobeKeeper"), get(b, "Stoker")
	stoker.hp = 2000
	act(b, keeper, "Snowglobe")
	events = turn(b, stoker, "attack")
	check("Snowglobe Keeper B, Thaw: an ally leaving the globe gets Rally", stoker.trapped == 0 and stoker.rally > 0 and count(events, "rallyGain", stoker) == 1)
end

-------------------------------------------------------------------------------
-- Coverage: every hero has a section, every ability was used by a check, and every
-- Taunt-like and globe ability is in this file.
-------------------------------------------------------------------------------

local heroes, abilities = 0, 0
for id, def in HeroData do
	heroes += 1
	check(id .. " has hero checks in tests/heroes.luau", covered[id])
	for _, a in def.abilities do
		abilities += 1
		check(id .. "'s " .. a.id .. " is used by a check in tests/heroes.luau", usedAbility[a.id])
	end
end

if #nowMatch > 0 then
	for _, name in nowMatch do
		print("NOW MATCHES ITS TEXT (move it to a plain check): " .. name)
	end
end
for _, line in mismatches do
	print("KNOWN MISMATCH " .. line)
end
if #failures > 0 then
	error(#failures .. " hero check(s) failed:\n  " .. table.concat(failures, "\n  "))
end
print(string.format("hero checks passed: %d heroes, %d abilities, %d known mismatches", heroes, abilities, #mismatches))
