--!strict
-- Turn-based battle rules for the combat test. Runs on the server (D-069).
-- Almost no randomness: the same choices give the same fight, except who wins speed ties in round 1.
--
-- Rules used (decisions in the Riftfall Vault):
--   D-115 speed ties: the side that goes first on a tie is random in round 1, then swaps each round
--   D-011 teams of up to 5: 2 front, 3 back
--   D-012 single-target attacks hit the front row first
--   D-013 visible speed-based turn order (rounds, fastest first)
--   D-015/D-017 safety limit of 60 turns; the attacker (the player) loses
--   D-022 personal row buff when a hero stands in its suggested row
--   D-061/D-062 up to 3 abilities, one action per turn, each ability has its own cooldown,
--                auto uses the first ready ability
--   Echo Duels (live PvP, D-047/D-052): opts.pvp puts a second player's heroes on side E.
--                Both sides can wait for a choice, and the end rules are fair to both sides:
--                sudden death from round 15 (all damage +25% more each round, added up:
--                round 15 = +25%, round 16 = +50%...), then at round 30 the higher share of
--                health left wins; an exact tie or both teams down on the same turn = draw
--                (Earl approved 2026-12-17 via Mechanics; numbers are placeholders).

local Effects = require(script.Parent.Effects)
local HeroData = require(script.Parent.HeroData)
local EnemyData = require(script.Parent.EnemyData)
local Evolutions = require(script.Parent.Evolutions) -- hero evolution options (hooks marked "Evolution")
local SmartAuto = require(script.Parent.SmartAuto)
local Traits = require(script.Parent.Traits) -- Daily Challenge enemy traits (opts.trait)

type UnitDef = HeroData.UnitDef

export type Burn = { dmg: number, ticks: number, source: string, boosted: boolean? } -- boosted: Puppeteer already strengthened this copy
export type Regen = { ratio: number, ticks: number, source: string }

export type Unit = {
	id: string,
	def: UnitDef,
	name: string,
	side: string, -- "P" (player) or "E" (enemy)
	owner: number, -- which player controls it in Duo Tower: 1 or 2 (enemies and solo heroes: 1)
	row: string, -- "Front", "Back", or "Mid" (only for Duo Tower enemies)
	slot: number,
	maxHp: number,
	hp: number,
	atk: number,
	spd: number,
	shield: number,
	burns: { Burn },
	poisons: { Burn }, -- same shape as a Burn; any Poison also weakens its owner
	regen: Regen?,
	chill: number, -- own turns left of being slowed
	frozen: boolean, -- skips the next turn
	skippedLast: boolean, -- skipped the last turn, so it cannot be frozen again yet
	rally: number, -- own turns left of dealing more damage
	rallyPower: number, -- extra damage on top while Rallied, from the giver's stars
	haste: number, -- own turns left of being faster
	hasteShare: number, -- how much faster (0.4 = +40% speed)
	counterTurn: number, -- last battle turn this unit struck back in (Duelist)
	extraRound: number, -- last round this unit earned an extra turn
	undoUsed: boolean, -- Timekeeper's once-per-battle rescue
	enraged: boolean, -- below half health on an Enrage floor (only used to announce it)
	marked: boolean,
	markPower: number, -- extra Mark damage on top, from the marker's stars
	markSource: string?, -- who applied the Mark (Combo Codex)
	chillSource: string?, -- who applied the Chill (Combo Codex)
	shieldSource: string?, -- who gave the current Shield (Combo Codex)
	trapped: number, -- own turns left inside a snow globe: cannot act or be hit
	trapSource: string?, -- the unit whose globe holds this one
	rescued: boolean, -- saved by Timekeeper this battle (Combo Codex: Comeback)
	taunt: number, -- own turns left of drawing enemy attacks
	stars: number, -- the hero's star level (1 for creatures), for the text on its card
	cooldowns: { number },
	alive: boolean,
	turnsTaken: number,
	actedRound: number, -- last round this unit started a turn in (for "acts before my target")
	rowBuffActive: boolean,
	evo: string?, -- evolution option id ("Guard.Tough"), nil if not evolved
	evoState: { [string]: any }, -- per-battle state of the evolution
	triggerState: { [string]: any }?,
	trait: string?, -- Daily Challenge enemy trait (Combat/Traits); nil everywhere else
}

export type Event = { [string]: any }

local BattleEngine = {}
BattleEngine.__index = BattleEngine

-- Placeholder numbers, tuned in playtests.
local Tuning = {
	SAFETY_ROUND_LIMIT = 60, -- D-015: hidden limit far beyond normal fights, counted in rounds
	PROTECT_SHIELD_RATIO = 0.17, -- Guard Protect: share of the receiver's max health
	BULWARK_SHIELD_RATIO = 0.38, -- Warden Bulwark: share of his own max health
	TAUNT_TURNS = 2,
	MYTHIC_CLASH = 0.25, -- health and attack a Mythic loses for each other Mythic in its team
	BOSS_SHIELD = 600,
	RULE_SHIELD_RATIO = 0.25, -- Tower floor rules
	RULE_SWIFT = 0.2,
	RULE_HEALING = 0.5,
	RULE_THORNS = 0.2, -- share of each hit that goes back to the attacker
	RULE_ENRAGE = 0.5, -- extra damage below half health
	RULE_LAST_STAND = 2, -- attack multiplier of the last enemy
	RULE_BACK_SHIELD_RATIO = 0.5,
	RULE_ROUND_LIMIT = 20, -- Short fuse
	GLOBE_TURNS = 1, -- Snowglobe: own turns an ally stays in the globe
}
BattleEngine.Tuning = Tuning

export type Battle = typeof(setmetatable(
	{} :: {
		units: { Unit },
		byId: { [string]: Unit },
		queue: { string },
		turn: number,
		round: number,
		current: Unit?,
		result: string?,
		started: boolean,
		lastAbility: { [string]: HeroData.Ability }, -- per side, for Encore
		healScale: number,
		rules: { [string]: boolean }, -- Tower floor rules by id
		extraTurns: number, -- added to every effect that lasts a number of turns (Rift Surge)
		roundLimit: number,
		lastStandDone: boolean,
		loopedBy: string?, -- the Timekeeper whose time loop has not been announced yet
		globeSkipped: Unit?, -- the unit whose turn a snow globe just skipped: endTurn ticks nothing for it
		allRarities: { [string]: boolean }, -- per side: has a hero of every rarity (Timekeeper)
		pvp: PvpOptions?, -- Echo Duels: side E is another player's heroes
		suddenDeathShown: number, -- last round whose sudden-death notice was sent
		tieFirst: string, -- the side that wins speed ties this round
		focus: { [number]: string }, -- per player (owner number): the enemy they tapped (manual play)
	},
	BattleEngine
))

-- The team bonus a hero's passive gives while that hero stands (Pyre, Alchemist, Frost Knight, Conductor, Herbalist).
local function teamBonus(self: any, side: string, passiveId: string, key: string?): number
	local best = 0
	for _, u in self.units do
		if u.alive and u.side == side and u.def.passive.id == passiveId then
			best = math.max(best, u.def.passive[key or "team"] or 0)
		end
	end
	return best
end

local function firstWith(self: any, side: string, passiveId: string): Unit?
	for _, u in self.units do
		if u.alive and u.side == side and u.def.passive.id == passiveId then
			return u
		end
	end
	return nil
end

-- How much stronger this hero's passive makes the effect it gives (grows with stars; see Effects.POWER_BASE).
local function powerOf(source: Unit?, effect: string): number
	local passive = if source then source.def.passive else nil
	local power = if passive and passive.powers == effect then passive.power or 0 else 0
	return Evolutions.power(source, effect, power) -- Evolution
end

-- Rows in targeting order: single-target attacks hit the nearest row first (D-012).
-- "Mid" sits between the two and is only used by the larger Duo Tower enemy groups.
local ROW_RANK = { Front = 1, Mid = 2, Back = 3 } :: { [string]: number }
BattleEngine.ROWS = { "Front", "Mid", "Back" }

local function makeUnit(def: UnitDef, side: string, row: string, slot: number, id: string, owner: number?): Unit
	local maxHp = def.hp
	local atk = def.atk
	local buff = def.rowBuff[row]
	if buff then
		if buff.hp then
			maxHp = math.floor(maxHp * (1 + buff.hp))
		end
		if buff.atk then
			atk = math.floor(atk * (1 + buff.atk))
		end
	end
	local cooldowns = {}
	for i = 1, #def.abilities do
		cooldowns[i] = 0
	end
	return {
		id = id,
		def = def,
		name = def.name,
		side = side,
		owner = owner or 1,
		row = row,
		slot = slot,
		maxHp = maxHp,
		hp = maxHp,
		atk = atk,
		spd = def.spd,
		shield = 0,
		burns = {},
		poisons = {},
		regen = nil,
		chill = 0,
		frozen = false,
		skippedLast = false,
		rally = 0,
		rallyPower = 0,
		haste = 0,
		hasteShare = 0,
		counterTurn = -1,
		extraRound = 0,
		undoUsed = false,
		enraged = false,
		marked = false,
		markPower = 0,
		markSource = nil,
		chillSource = nil,
		shieldSource = nil,
		trapped = 0,
		trapSource = nil,
		rescued = false,
		taunt = 0,
		stars = 1,
		cooldowns = cooldowns,
		alive = true,
		turnsTaken = 0,
		actedRound = 0,
		rowBuffActive = buff ~= nil,
		evo = (def :: any).evo,
		evoState = {},
		triggerState = if def.passive.triggers then {} else nil,
		trait = nil,
	}
end

-- Duo Tower: one star level for every enemy hero (creatures have no star passives).
local function heroStarsFor(stars: number?): { [string]: number }?
	if not stars or stars <= 1 then
		return nil
	end
	return setmetatable({}, {
		__index = function(_, id)
			return if HeroData[id] and not EnemyData[id] then stars else nil
		end,
	}) :: any
end

local function defAtStars(def: UnitDef, stars: number?): UnitDef
	if not stars or not (stars > 1) then
		return def
	end
	local copy = table.clone(def)
	copy.passive = Effects.atStars(def.passive, stars)
	return copy
end

-- opts.heroMult[heroId] scales a hero's health and attack (levels and stars);
-- opts.heroStars[heroId] is the hero's star level, for passives that grow with stars (default 1);
-- opts.enemyScale scales every enemy (campaign difficulty);
-- opts.enemyHpScale replaces it for enemy health only;
-- opts.rules holds the ids of the Tower floor rules (Progression/Tower).
-- opts.tieFirst sets which side wins speed ties in the first round (default: random).
-- opts.trait gives every enemy one Daily Challenge trait (Combat/Traits).
-- opts.partnerTeam adds a second player's heroes to side P (Duo Tower), scaled by opts.partnerMult.
-- Their slots carry on after the first team's, so every hero has its own place and turn order.
-- opts.enemyHeroMult lets the enemy group hold heroes as well as creatures (Duo Tower); heroes
-- are scaled by it and fight on auto.
-- opts.pvp makes it an Echo Duel: `enemies` is the other player's hero team (HeroData),
-- scaled by opts.enemyMult, and the PvP end rules below apply.
export type PvpOptions = {
	roundLimit: number?, -- rounds before the fight is decided on health (default: the safety limit)
	suddenDeathRound: number?, -- first round of sudden death (nil = none)
	suddenDeathStep: number?, -- extra damage added each sudden-death round (0.25 = +25%)
	limitRule: string?, -- "health": higher share of total health left wins, exact tie = draw; "draw": always a draw
}

export type Options = {
	pvp: PvpOptions?,
	enemyMult: { [string]: number }?,
	heroMult: { [string]: number }?,
	heroStars: { [string]: number }?,
	partnerTeam: { Front: { string }, Back: { string } }?,
	partnerMult: { [string]: number }?,
	partnerStars: { [string]: number }?,
	enemyScale: number?,
	trait: string?, -- Daily Challenge: a trait every enemy has (Combat/Traits)
	enemyHpScale: number?,
	enemyHeroMult: number?, -- Duo Tower: heroes in the enemy group, scaled by this (creatures use enemyScale)
	enemyHeroStars: number?, -- Duo Tower: star level of those heroes' passives (default 1)
	rules: { string }?,
	tieFirst: string?,
	-- Evolution option keys ("Tough"; Combat/Evolutions) by hero id: the player's heroes, the Duo partner's, and the
	-- other player's in an Echo Duel (or hero enemies). Heroes not listed fight unevolved.
	heroEvo: { [string]: string }?,
	partnerEvo: { [string]: string }?,
	enemyEvo: { [string]: string }?,
}

-- The five hero rarities (Timekeeper's time loop needs one of each).
local HERO_RARITIES = { Common = true, Rare = true, Epic = true, Legendary = true, Mythic = true }

function BattleEngine.new(
	team: { Front: { string }, Back: { string } },
	enemies: { Front: { string }, Back: { string }, Mid: { string }? },
	opts: Options?
): Battle
	local self = setmetatable({
		units = {},
		byId = {},
		queue = {},
		turn = 0,
		round = 0,
		current = nil,
		result = nil,
		started = false,
		lastAbility = {},
		healScale = 1,
		rules = {},
		extraTurns = 0,
		roundLimit = Tuning.SAFETY_ROUND_LIMIT,
		lastStandDone = false,
		allRarities = {},
		loopedBy = nil :: string?,
		globeSkipped = nil :: Unit?,
		pvp = if opts then opts.pvp else nil,
		suddenDeathShown = 0,
		tieFirst = if opts and opts.tieFirst then opts.tieFirst elseif math.random(2) == 1 then "P" else "E",
		focus = {},
	}, BattleEngine)

	local count: { [string]: number } = { P = 0, E = 0 }
	local rowUsed: { [string]: number } = {} -- slots taken per side and row, for the Duo partner
	local function add(layout, side, defs, multFor, owner, evo: { [string]: string }?, stars: { [string]: number }?)
		for _, row in BattleEngine.ROWS do
			local key = side .. row
			for _, defId in (layout :: any)[row] or {} do
				local def = defs[defId]
				assert(def, "Unknown unit " .. tostring(defId))
				if evo and evo[defId] then
					def = Evolutions.def(def, Evolutions.pathId(defId, evo[defId]))
				end
				def = defAtStars(def, stars and stars[defId])
				count[side] += 1
				rowUsed[key] = (rowUsed[key] or 0) + 1
				local unit = makeUnit(def, side, row, rowUsed[key], side .. count[side], owner)
				unit.stars = math.max(1, stars and stars[defId] or 1)
				local mult, hpMult = multFor(defId)
				if mult ~= 1 or hpMult ~= 1 then
					unit.maxHp = math.floor(unit.maxHp * hpMult)
					unit.hp = unit.maxHp
					unit.atk = math.floor(unit.atk * mult)
				end
				table.insert(self.units, unit)
				self.byId[unit.id] = unit
			end
		end
	end
	local heroMult = if opts and opts.heroMult then opts.heroMult else {}
	local enemyScale = if opts and opts.enemyScale then opts.enemyScale else 1
	local enemyHpScale = if opts and opts.enemyHpScale then opts.enemyHpScale else enemyScale
	add(team, "P", HeroData, function(id)
		local mult = heroMult[id] or 1
		return mult, mult
	end, 1, opts and opts.heroEvo, opts and opts.heroStars)
	if opts and opts.partnerTeam then
		local partnerMult = opts.partnerMult or {}
		add(opts.partnerTeam, "P", HeroData, function(id)
			local mult = partnerMult[id] or 1
			return mult, mult
		end, 2, opts.partnerEvo, opts.partnerStars)
	end
	if opts and opts.pvp then
		local enemyMult = opts.enemyMult or {}
		add(enemies, "E", HeroData, function(id)
			local mult = enemyMult[id] or 1
			return mult, mult
		end, 1, opts.enemyEvo)
		self.roundLimit = opts.pvp.roundLimit or Tuning.SAFETY_ROUND_LIMIT
	elseif opts and opts.enemyHeroMult then
		-- Duo Tower: enemy groups may mix creatures and heroes. Heroes use enemyHeroMult instead.
		local heroScale = opts.enemyHeroMult
		local mixed = setmetatable({}, {
			__index = function(_, id)
				return EnemyData[id] or HeroData[id]
			end,
		})
		add(enemies, "E", mixed, function(id)
			if EnemyData[id] then
				return enemyScale, enemyHpScale
			end
			return heroScale, heroScale
		end, 1, opts.enemyEvo, heroStarsFor(opts.enemyHeroStars))
	else
		add(enemies, "E", EnemyData, function()
			return enemyScale, enemyHpScale
		end, 1)
	end
	-- Rift Clash: every other Mythic in the same team makes a Mythic weaker.
	for _, u in self.units do
		local rarities, others = {}, 0
		for _, ally in self.units do
			if ally.side == u.side then
				if HERO_RARITIES[ally.def.rarity] then -- the time loop wants a hero of every rarity; creatures and bosses don't count
					rarities[ally.def.rarity] = true
				end
				others += if ally ~= u and ally.owner == u.owner and ally.def.rarity == "Mythic" then 1 else 0
			end
		end
		if u.def.rarity == "Mythic" and others > 0 then
			u.atk = math.floor(u.atk * (1 - Tuning.MYTHIC_CLASH * others))
			u.maxHp = math.floor(u.maxHp * (1 - Tuning.MYTHIC_CLASH * others))
			u.hp = u.maxHp
		end
		local count = 0
		for _ in rarities do
			count += 1
		end
		self.allRarities[u.side] = count == 5
	end
	if opts and opts.rules then
		self:applyRules(opts.rules)
	end
	if opts and opts.trait and Traits.LIST[opts.trait] then
		for _, u in self.units do
			if u.side == "E" then
				u.trait = opts.trait
				if opts.trait == "Cursed" then
					u.marked = true
				end
			end
		end
	end
	return self
end

-- A hero who joins the player's team partway through. They act from the next round on.
function BattleEngine.addHero(self: Battle, heroId: string, row: string)
	local count, slot = 0, 1
	for _, u in self.units do
		if u.side == "P" then
			count += 1
			if u.row == row then
				slot += 1
			end
		end
	end
	local unit = makeUnit(HeroData[heroId], "P", row, slot, "P" .. (count + 1))
	table.insert(self.units, unit)
	self.byId[unit.id] = unit
end

-- Tower floor rules. Most change how a fight starts; the others are checked by name during it:
-- Thorns and Enrage (hit), Last Stand (checkRules), Flipped (pickTarget) and the Proofs (immune).
function BattleEngine.applyRules(self: Battle, rules: { string })
	for _, rule in rules do
		self.rules[rule] = true
	end
	-- First, because the starting effects below also last longer.
	if self.rules.RiftSurge then
		self.extraTurns = 1
	end
	if self.rules.HalfHealing then
		self.healScale = Tuning.RULE_HEALING
	end
	if self.rules.ShortFuse then
		self.roundLimit = Tuning.RULE_ROUND_LIMIT
	end
	for _, u in self.units do
		if u.side == "P" then
			if self.rules.Chilled then
				u.chill = Effects.CHILL_TICKS + self.extraTurns
			end
			if self.rules.Cooldowns then
				for i, ability in u.def.abilities do
					u.cooldowns[i] = ability.cooldown
				end
			end
			if self.rules.Exposed and u.row == "Back" then
				u.marked = true
			end
		else
			if self.rules.Shielded then
				u.shield = math.floor(u.maxHp * Tuning.RULE_SHIELD_RATIO)
			end
			if self.rules.GuardedBack and u.row == "Back" then
				u.shield = math.floor(u.maxHp * Tuning.RULE_BACK_SHIELD_RATIO)
			end
			if self.rules.Rallied then
				u.rally = Effects.RALLY_TICKS + self.extraTurns
			end
			if self.rules.Regrowth then
				u.regen = { ratio = Effects.REGEN_RATIO, ticks = Effects.REGEN_TICKS + self.extraTurns, source = u.id }
			end
			if self.rules.Swift then
				u.spd *= 1 + Tuning.RULE_SWIFT
			end
		end
	end
end

-- Helpers -------------------------------------------------------------------

local function speedOf(u: Unit): number
	local spd = if u.haste > 0 then u.spd * (1 + u.hasteShare) else u.spd
	return if u.chill > 0 then spd * (1 - Effects.CHILL_SLOW) else spd
end

-- tieFirst: the side that goes first when a hero and an enemy have the same speed.
local function speedOrder(a: Unit, b: Unit, tieFirst: string): boolean
	local speedA, speedB = speedOf(a), speedOf(b)
	if speedA ~= speedB then
		return speedA > speedB
	end

	if a.side ~= b.side then
		return a.side == tieFirst
	end
	if a.row ~= b.row then
		return ROW_RANK[a.row] < ROW_RANK[b.row]
	end
	return a.slot < b.slot
end

function BattleEngine.aliveOn(self: Battle, side: string): { Unit }
	local list = {}
	for _, u in self.units do
		if u.alive and u.side == side then
			table.insert(list, u)
		end
	end
	return list
end

local function other(side: string): string
	return if side == "P" then "E" else "P"
end

-- Units on a side that can be targeted or hit: alive and not inside a snow globe.
function BattleEngine.hittable(self: Battle, side: string): { Unit }
	local list = {}
	for _, u in self.units do
		if u.alive and u.side == side and u.trapped <= 0 then
			table.insert(list, u)
		end
	end
	return list
end

-- Combo Codex (D-020): a first-time combo is recorded by the server. Only the player's side counts.
-- Separate from the "combo" event, so the battle log and stats do not change.
local function codex(events: { Event }, name: string, payoff: Unit, target: Unit?)
	if payoff.side == "P" then
		table.insert(events, { type = "codex", combo = name, source = payoff.id, target = if target then target.id else nil })
	end
end

-- True if any Burn or Poison in the list came from someone other than `id`.
local function fromOther(list: { Burn }, id: string): boolean
	for _, b in list do
		if b.source ~= id then
			return true
		end
	end
	return false
end

local function totalBurn(u: Unit): number
	local total = 0
	for _, b in u.burns do
		total += b.dmg * b.ticks
	end
	return total
end

-- Bad effects: Burn, Poison, Mark, Chill and being frozen. Each kind counts once per unit.
local function badEffects(u: Unit): number
	return (if #u.burns > 0 then 1 else 0)
		+ (if #u.poisons > 0 then 1 else 0)
		+ (if u.marked then 1 else 0)
		+ (if u.chill > 0 then 1 else 0)
		+ (if u.frozen then 1 else 0)
end

local function leastHealth(list: { Unit }): Unit?
	local best: Unit? = nil
	for _, u in list do
		if not best or u.hp < best.hp then
			best = u
		end
	end
	return best
end

local function highestAttack(list: { Unit }, except: Unit?): Unit?
	local best: Unit? = nil
	for _, u in list do
		if u ~= except and (not best or u.atk > best.atk) then
			best = u
		end
	end
	return best
end

-- Who Fast Forward and Brewer help: the DPS ally with the highest attack, or anyone if there is no DPS.
local function bestAttacker(list: { Unit }, except: Unit?): Unit?
	local dps = {}
	for _, u in list do
		if u ~= except and u.def.class == "DPS" then
			table.insert(dps, u)
		end
	end
	return highestAttack(if #dps > 0 then dps else list, except)
end

-- Evolution (Extra target): the `count` units with the highest attack.
local function topAttackers(list: { Unit }, except: Unit?, count: number): { Unit }
	local left, top = table.clone(list), {}
	while #top < count do
		local best = highestAttack(left, except)
		if not best then
			break
		end
		table.insert(top, best)
		table.remove(left, table.find(left, best))
	end
	return top
end

local function mostEffects(list: { Unit }): Unit?
	local best: Unit? = nil
	for _, u in list do
		if badEffects(u) > 0 and (not best or badEffects(u) > badEffects(best)) then
			best = u
		end
	end
	return best
end

local function belowHalf(u: Unit): boolean
	return u.hp < u.maxHp * 0.5
end

-- Floor rules that react to what just happened: Last Stand, and the notice for Enrage.
function BattleEngine.checkRules(self: Battle, events: { Event })
	if self.rules.Enrage then
		for _, u in self:aliveOn("E") do
			if belowHalf(u) and not u.enraged then
				table.insert(events, { type = "rule", target = u.id, text = "Enraged!" })
			end
			u.enraged = belowHalf(u)
		end
	end
	if self.rules.LastStand and not self.lastStandDone then
		local enemies = self:aliveOn("E")
		if #enemies == 1 then
			self.lastStandDone = true
			enemies[1].atk *= Tuning.RULE_LAST_STAND
			table.insert(events, { type = "rule", target = enemies[1].id, text = "Last Stand!" })
		end
	end
end

-- True when a floor rule keeps this effect off the target (Burn-proof and so on).
function BattleEngine.immune(self: Battle, target: Unit, effect: string, events: { Event }): boolean
	if target.side ~= "E" or not self.rules[effect .. "Proof"] then
		return false
	end
	table.insert(events, { type = "rule", target = target.id, text = effect .. "-proof!" })
	return true
end

-- The Taunting unit on `side`, if any. It draws every single-target attack and ability, even ones with their
-- own aim (least health, most debuffs, back row). Abilities that hit several enemies still hit them all.
function BattleEngine.taunter(self: Battle, side: string): Unit?
	for _, u in self:hittable(side) do
		if u.taunt > 0 then
			return u
		end
	end
	return nil
end

-- Manual play: the enemy this player tapped. nil clears it. False if it isn't a living enemy.
function BattleEngine.setFocus(self: Battle, owner: number, unitId: any): boolean
	if unitId ~= nil then
		local found = false
		for _, u in self.units do
			found = found or (u.id == unitId and u.side == "E" and u.alive)
		end
		if not found then
			return false
		end
	end
	self.focus[owner] = unitId
	return true
end

-- The enemy this hero's player focused, if it can be hit right now. Row rules are up to the caller.
function BattleEngine.focusOf(self: Battle, attacker: Unit?): Unit?
	local id = if attacker and attacker.side == "P" then self.focus[attacker.owner] else nil
	local focus = if id then self.byId[id] else nil
	return if focus and focus.alive and focus.trapped <= 0 then focus else nil
end

-- Front row first (D-012), then lowest slot, so targeting is easy to read.
-- A focus only picks within the row that may be hit now, so the front row still protects the back.
-- On a Flipped floor, enemies aim at the back row first instead.
function BattleEngine.pickTarget(self: Battle, side: string, attacker: Unit?): Unit?
	-- A Taunting unit draws single-target attacks.
	local taunting = self:taunter(side)
	if taunting then
		return taunting
	end
	local focus = self:focusOf(attacker)
	-- Heroes that break the front-row rule (D-012).
	local passive = if attacker then attacker.def.passive.id else ""
	if passive == "HuntWeakest" then
		return leastHealth(self:hittable(side))
	elseif passive == "JumpToBack" then
		if focus and focus.row == "Back" then
			return focus
		end
		for _, u in self:hittable(side) do
			if u.row == "Back" then
				return u
			end
		end
	end
	local firstRow = if self.rules.Flipped and side == "P" then "Back" else "Front"
	local best: Unit? = nil
	for _, u in self:hittable(side) do
		if not best then
			best = u
		else
			local b = best :: Unit
			-- Normally the nearest row first; Flipped aims at the back row, then the rest from the front.
			local rankU = if u.row == firstRow then 0 else ROW_RANK[u.row]
			local rankB = if b.row == firstRow then 0 else ROW_RANK[b.row]
			if rankU < rankB or (rankU == rankB and u.slot < b.slot) then
				best = u
			end
		end
	end
	if best and focus and focus.row == best.row then
		return focus
	end
	return best
end

local function weakest(list: { Unit }): Unit?
	local best: Unit? = nil
	for _, u in list do
		if not best or (u.hp / u.maxHp) < (best.hp / best.maxHp) then
			best = u
		end
	end
	return best
end

-- Abilities that would do nothing right now are not offered.
local function wouldDoNothing(self: Battle, unit: Unit, id: string): boolean
	local blocked = false
	if id == "Bulwark" or id == "IceArmor" then
		blocked = unit.shield > 0
	elseif id == "Encore" then
		local last = self.lastAbility[unit.side]
		-- Time Break asks for things only the Riftwalker builds up; repeated, it hits without them.
		blocked = not last or (last.id ~= "TimeBreak" and wouldDoNothing(self, unit, last.id))
	elseif id == "Catalyst" then
		blocked = true
		for _, foe in self:hittable(other(unit.side)) do -- Poison inside a snow globe can't be reached
			blocked = blocked and #foe.poisons == 0
		end
	elseif id == "Tangle" then
		local foes = self:aliveOn(other(unit.side))
		blocked = #foes < 2 or mostEffects(foes) == nil
	elseif id == "Rewind" then
		blocked = true
		for _, ally in self:aliveOn(unit.side) do
			for _, left in ally.cooldowns do
				blocked = blocked and (ally == unit or left <= 0)
			end
		end
	elseif id == "TimeBreak" then
		blocked = not (unit.shield > 0 and unit.turnsTaken > 1 and unit.turnsTaken % 3 == 1)
	elseif id == "Mend" then
		blocked = true
		for _, ally in self:aliveOn(unit.side) do
			blocked = blocked and ally.hp >= ally.maxHp
		end
	elseif id == "FastForward" then
		blocked = #self:hittable(unit.side) < 2 -- an ally inside a snow globe can't take the extra turn
	elseif id == "PullStrings" then
		blocked = #self:hittable(other(unit.side)) < 2 -- the puppet needs an ally of its own to hit
	elseif id == "Snowglobe" then
		blocked = true
		for _, ally in self:hittable(unit.side) do
			blocked = blocked and ally.hp >= ally.maxHp
		end
	end
	return blocked
end

function BattleEngine.readyAbilities(self: Battle, unit: Unit): { number }
	local ready = {}
	for i, cd in unit.cooldowns do
		if cd <= 0 and not wouldDoNothing(self, unit, unit.def.abilities[i].id) then
			table.insert(ready, i)
		end
	end
	return ready
end

-- Damage --------------------------------------------------------------------

function BattleEngine.heal(self: Battle, target: Unit, amount: number, sourceId: string, events: { Event })
	if not target.alive then
		return
	end
	local healer = self.byId[sourceId]
	amount = math.floor(amount * Evolutions.healMult(healer) * self.healScale) -- Evolution: Strong heals
	local before = target.hp
	target.hp = math.min(target.maxHp, target.hp + amount)
	local extra = before + amount - target.maxHp
	if extra > 0 then
		local shield = target.shield -- the extra healing counts once, even when Overflow and a passive both use it
		local overflow = math.floor(target.maxHp * Evolutions.overflow(healer)) -- Evolution: Overflow
		if target.shield < overflow then
			self:addShield(target, math.min(overflow, shield + extra), sourceId, events)
		end
		for _, ally in self:aliveOn(target.side) do
			if ally.def.passive.id == "OverhealToShield" then
				if sourceId ~= ally.id and target.shield < math.floor(target.maxHp * (ally.def.passive.value or 0)) then
					codex(events, "Spillover", ally, target)
				end
				local cap = math.floor(target.maxHp * (ally.def.passive.value or 0))
				if target.shield < math.min(cap, shield + extra) then
					self:addShield(target, math.min(cap, shield + extra), ally.id, events)
				end
				break
			end
		end
	end
	table.insert(events, { type = "heal", target = target.id, source = sourceId, amount = target.hp - before })
end

-- Echo Duels sudden death: extra damage this round (0 before it starts, or outside PvP).
function BattleEngine.suddenDeathBonus(self: Battle): number
	local pvp = self.pvp
	if not pvp or not pvp.suddenDeathRound or self.round < pvp.suddenDeathRound then
		return 0
	end
	return (self.round - pvp.suddenDeathRound + 1) * (pvp.suddenDeathStep or 0)
end

-- traitKind: what the target's trait counts it as, when that isn't `kind`.
function BattleEngine.applyDamage(self: Battle, target: Unit, amount: number, sourceId: string, kind: string, events: { Event }, traitKind: string?)
	local guardian, share, hurts = Evolutions.bodyguard(self, target, amount, kind) -- Evolution: Bodyguard
	if guardian and share > 0 then
		amount -= share
		self:applyDamage(guardian, hurts, sourceId, "bodyguard", events)
	end
	local bonus = self:suddenDeathBonus()
	if bonus > 0 then
		amount = math.floor(amount * (1 + bonus))
	end
	if target.trait then
		amount = math.floor(amount * Traits.damageMult(target.trait, traitKind or kind, target.chill > 0))
	end
	local ignored = 0 -- what Guard's passive (or an evolution) took off this hit
	local guard = if target.def.passive.id == "DamageReduction" then target.def.passive.value or 0 else 0
	local reduction = Evolutions.damageReduction(target, guard) -- Evolution
	if reduction > 0 then
		local full = math.floor(amount)
		amount = math.floor(amount * (1 - reduction))
		ignored = full - amount
	end
	local absorbed = 0
	local broke = false
	if target.shield > 0 then
		-- A Shield soaks up half of each hit until its pool runs out.
		absorbed = math.min(target.shield, math.floor(amount * Effects.SHIELD_REDUCTION))
		target.shield -= absorbed
		amount -= absorbed
		broke = target.shield <= 0
	end
	if kind == "thorns" then
		amount = math.min(amount, target.hp - 1) -- Thorns never defeats anyone
	end
	target.hp = math.max(0, target.hp - amount)
	table.insert(events, {
		type = "damage",
		target = target.id,
		source = sourceId,
		amount = amount,
		absorbed = absorbed,
		ignored = ignored,
		kind = kind,
	})
	if broke then
		table.insert(events, { type = "shieldBreak", target = target.id })
	end
	if target.hp <= 0 then
		-- Timekeeper rescues one other ally per battle.
		for _, ally in self:aliveOn(target.side) do
			if ally ~= target and ally.def.passive.id == "UndoDefeat" and not ally.undoUsed then
				ally.undoUsed = true
				target.rescued = true
				target.hp = math.max(1, math.floor(target.maxHp * (ally.def.passive.value or 0)))
				self:cleanse(target)
				table.insert(events, { type = "rescue", target = target.id, source = ally.id })
				return
			end
		end
		target.alive = false
		for owner, id in self.focus do
			if id == target.id then
				self.focus[owner] = nil
			end
		end
		target.chill = 0
		target.frozen = false
		target.rally = 0
		target.haste = 0
		target.burns = {}
		target.poisons = {}
		target.regen = nil
		target.marked = false
		target.taunt = 0
		target.shield = 0
		table.insert(events, { type = "defeat", target = target.id })
	end
end

function BattleEngine.addBurn(self: Battle, target: Unit, source: Unit, events: { Event }, ticks: number?)
	if not target.alive or (target.trapped > 0 and target.side ~= source.side) or self:immune(target, "Burn", events) then
		return
	end
	table.insert(target.burns, {
		dmg = math.max(1, math.floor(source.atk * Effects.BURN_RATIO * (1 + teamBonus(self, source.side, "LongBurnOnAttack")) * (1 + powerOf(source, "Burn")))),
		ticks = (ticks or Effects.BURN_TICKS) + self.extraTurns,
		source = source.id,
	})
	table.insert(events, { type = "burnApplied", target = target.id, source = source.id })
end

-- Each hit adds its own Poison damage. The weakening does not stack (see hit).
function BattleEngine.addPoison(self: Battle, target: Unit, source: Unit, events: { Event })
	if not target.alive or (target.trapped > 0 and target.side ~= source.side) or self:immune(target, "Poison", events) then
		return
	end
	table.insert(target.poisons, {
		dmg = math.max(1, math.floor(source.atk * Effects.POISON_RATIO * (1 + teamBonus(self, source.side, "PoisonOnAttack")) * (1 + powerOf(source, "Poison")))),
		ticks = Effects.POISON_TICKS + self.extraTurns,
		source = source.id,
	})
	table.insert(events, { type = "poisonApplied", target = target.id, source = source.id })
end

-- Regen does not stack: a new one replaces the old one, but never makes it weaker or shorter.
-- power: healed on top each turn (Baker's starting Regen grows with stars).
function BattleEngine.addRegen(self: Battle, target: Unit, sourceId: string, events: { Event }, ticks: number?, power: number?)
	if not target.alive then
		return
	end
	target.regen = {
		ratio = math.max(Effects.REGEN_RATIO + (power or 0), if target.regen then target.regen.ratio else 0),
		ticks = math.max((ticks or Effects.REGEN_TICKS) + self.extraTurns, if target.regen then target.regen.ticks else 0),
		source = sourceId,
	}
	table.insert(events, { type = "regenGain", target = target.id, source = sourceId })
end

function BattleEngine.addMark(self: Battle, target: Unit, source: Unit, events: { Event })
	if not target.alive or (target.trapped > 0 and target.side ~= source.side) then
		return
	end
	target.markPower = math.max(powerOf(source, "Mark"), if target.marked then target.markPower else 0)
	target.marked = true
	target.markSource = source.id
	table.insert(events, { type = "marked", target = target.id, source = source.id })
end

-- A slowed unit moves back in the current round right away if it has not acted yet.
function BattleEngine.addChill(self: Battle, target: Unit, source: Unit, events: { Event })
	if not target.alive or (target.trapped > 0 and target.side ~= source.side) or self:immune(target, "Chill", events) then
		return
	end
	target.chill = Effects.CHILL_TICKS + self.extraTurns
	target.chillSource = source.id
	local at = table.find(self.queue, target.id)
	if at then
		table.remove(self.queue, at)
		local spot = #self.queue + 1
		for i, id in self.queue do
			if speedOrder(target, self.byId[id], self.tieFirst) then
				spot = i
				break
			end
		end
		table.insert(self.queue, spot, target.id)
	end
	table.insert(events, { type = "chillApplied", target = target.id, source = source.id })
end

function BattleEngine.addRally(self: Battle, target: Unit, sourceId: string, events: { Event }, ticks: number?)
	if not target.alive then
		return
	end
	target.rallyPower = math.max(powerOf(self.byId[sourceId], "Rally"), if target.rally > 0 then target.rallyPower else 0)
	target.rally = math.max(target.rally, (ticks or Effects.RALLY_TICKS) + self.extraTurns)
	table.insert(events, { type = "rallyGain", target = target.id, source = sourceId })
end

-- More speed for some turns. Does not stack: the faster one stays.
function BattleEngine.addHaste(self: Battle, target: Unit, sourceId: string, events: { Event }, share: number, ticks: number)
	if not target.alive or (target.haste > 0 and target.hasteShare > share) then
		return
	end
	target.haste = ticks + self.extraTurns
	target.hasteShare = share
	table.insert(events, { type = "hasteGain", target = target.id, source = sourceId })
end

function BattleEngine.cleanse(_self: Battle, target: Unit)
	target.burns = {}
	target.poisons = {}
	target.marked = false
	target.chill = 0
	target.frozen = false
end

-- Copies bad effects without removing them. A copied Burn or Poison keeps its damage and turns.
function BattleEngine.copyEffects(self: Battle, from: Unit, to: Unit, source: Unit, events: { Event })
	-- Copies follow the same rules as new effects: none into a snow globe, none past a Burn- or Poison-proof floor.
	local newest = source.def.passive.id == "CopyEffects" -- Puppeteer: only the newest Burn and the newest Poison
	local function copy(dot: Burn): Burn
		local new = table.clone(dot)
		if newest and not new.boosted then -- a copy of a copy does not grow again
			new.dmg = math.floor(new.dmg * (1 + powerOf(source, "Copy")))
			new.boosted = true
		end
		return new
	end
	local shut = not to.alive or (to.trapped > 0 and to.side ~= source.side)
	if #from.burns > 0 and not shut and not self:immune(to, "Burn", events) then
		for i = if newest then #from.burns else 1, #from.burns do
			table.insert(to.burns, copy(from.burns[i]))
		end
		table.insert(events, { type = "burnApplied", target = to.id, source = source.id })
	end
	if #from.poisons > 0 and not shut and not self:immune(to, "Poison", events) then
		for i = if newest then #from.poisons else 1, #from.poisons do
			table.insert(to.poisons, copy(from.poisons[i]))
		end
		table.insert(events, { type = "poisonApplied", target = to.id, source = source.id })
	end
	if from.marked then
		self:addMark(to, source, events)
	end
	if from.chill > 0 then
		self:addChill(to, source, events)
	end
end

-- Rift Tear: copies one of `from`'s debuffs onto `to`, the first it has of Burn, Poison, Chill and Mark.
-- A copied Burn or Poison is the newest one, with its damage and turns.
function BattleEngine.copyOne(self: Battle, from: Unit, to: Unit, source: Unit, events: { Event })
	if not to.alive or (to.trapped > 0 and to.side ~= source.side) then
		return
	end
	if #from.burns > 0 then
		if not self:immune(to, "Burn", events) then
			table.insert(to.burns, table.clone(from.burns[#from.burns]))
			table.insert(events, { type = "burnApplied", target = to.id, source = source.id })
		end
	elseif #from.poisons > 0 then
		if not self:immune(to, "Poison", events) then
			table.insert(to.poisons, table.clone(from.poisons[#from.poisons]))
			table.insert(events, { type = "poisonApplied", target = to.id, source = source.id })
		end
	elseif from.chill > 0 then
		self:addChill(to, source, events)
	elseif from.marked then
		self:addMark(to, source, events)
	end
end

-- Snow globe (Snowglobe Keeper): the unit skips its own turns and cannot be targeted, hit or given
-- new effects by the other side. Its Burn, Poison, Regen and cooldowns pause until it breaks out.
function BattleEngine.trap(self: Battle, target: Unit, source: Unit, turns: number, events: { Event })
	if not target.alive then
		return
	end
	target.trapped = math.max(target.trapped, turns)
	target.trapSource = source.id
	table.insert(events, { type = "trapped", target = target.id, source = source.id, turns = target.trapped })
end

function BattleEngine.breakOut(self: Battle, u: Unit, events: { Event })
	local keeper = if u.trapSource then self.byId[u.trapSource] else nil
	u.trapSource = nil
	table.insert(events, { type = "globeBreak", target = u.id, source = if keeper then keeper.id else nil })
end

function BattleEngine.addShield(self: Battle, target: Unit, amount: number, sourceId: string, events: { Event })
	if not target.alive then
		return
	end
	amount = math.floor(amount * Evolutions.shieldMult(self.byId[sourceId])) -- Evolution: Stronger effects
	if amount >= target.shield then
		target.shieldSource = sourceId
	end
	target.shield = math.max(target.shield, amount)
	table.insert(events, { type = "shieldGain", target = target.id, source = sourceId, amount = target.shield })
end

-- One hit from attacker to target. Applies Mark bonus, passives, and Mark use-up.
-- counter: this hit is a strike back, which never triggers another strike back.
function BattleEngine.hit(
	self: Battle,
	attacker: Unit,
	target: Unit,
	base: number,
	isAbility: boolean,
	events: { Event },
	counter: boolean?
)
	if not target.alive or not attacker.alive or target.trapped > 0 then
		return
	end
	local dmg = base
	if #attacker.poisons > 0 then
		dmg *= 1 - Effects.POISON_WEAKEN
	end
	if attacker.chill > 0 and attacker.side ~= target.side then -- Snowglobe Keeper's Winter Hush
		dmg *= 1 - teamBonus(self, target.side, "WinterHush", "value")
	end
	if attacker.def.passive.id == "BurnAndDouble" and fromOther(target.burns, attacker.id) then
		codex(events, "Kindling", attacker, target)
		dmg *= 1 + (attacker.def.passive.value or 1)
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Burning: extra damage" })
	end
	if attacker.rally > 0 then
		dmg *= 1 + Effects.RALLY_BONUS + teamBonus(self, attacker.side, "RallyTeamAtStart") + attacker.rallyPower
	end
	if attacker.side ~= target.side then
		if target.chill > 0 then
			dmg *= 1 + teamBonus(self, attacker.side, "FrostStance")
		end
		if #target.poisons > 0 then -- Alchemist and Herbalist: the bigger bonus counts
			dmg *= 1 + math.max(teamBonus(self, attacker.side, "PoisonOnAttack", "value"), teamBonus(self, attacker.side, "RegenOnAttack", "value"))
		end
	end
	if self.rules.Enrage and attacker.side == "E" and belowHalf(attacker) then
		dmg *= 1 + Tuning.RULE_ENRAGE
	end
	local own = attacker.def.passive
	local value = own.value or 0
	-- Turn-order lines on some passives (D-116). "Before my target" = it has not had its turn this round.
	local ambush = own.ambush
	local first = target.side ~= attacker.side and target.actedRound ~= self.round
	local countsMarked = target.marked or (ambush ~= nil and ambush.kind == "mark" and first)
	if ambush and ambush.kind == "damage" and first then
		dmg *= 1 + (ambush.value or 0)
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Acted first: extra damage" })
	end
	if own.id == "MarkAndHunt" and countsMarked then
		if target.marked and target.markSource ~= attacker.id then
			codex(events, "On the Trail", attacker, target)
		end
		dmg *= 1 + value
	elseif own.id == "StrongWhileShielded" and attacker.shield > 0 then
		if attacker.shieldSource and attacker.shieldSource ~= attacker.id then
			codex(events, "Solid Ground", attacker, target)
		end
		dmg *= 1 + value
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Shielded: extra damage" })
	elseif own.id == "StrongWhileHurt" then
		if attacker.rescued and belowHalf(attacker) then
			codex(events, "Comeback", attacker, target)
		end
		dmg *= 1 + value * (1 - attacker.hp / attacker.maxHp)
	elseif own.id == "FrostStance" and attacker.row == "Front" and target.chill > 0 then
		if target.chillSource ~= attacker.id then
			codex(events, "Shatter", attacker, target)
		end
		dmg *= 1 + value
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Chilled: shattered for extra damage" })
	elseif own.id == "RiftPower" then
		local count = 0
		for _, foe in self:aliveOn(target.side) do
			count += badEffects(foe)
		end
		if count >= 6 then
			codex(events, "Piled High", attacker, target)
		end
		dmg *= 1 + value * math.min(count, own.cap or count)
	elseif own.id == "Pierce" and target.side ~= attacker.side and badEffects(target) > 0 then
		dmg *= 1 + (own.team or 0)
	end
	local wasMarked = target.marked
	if countsMarked then
		-- Sniper hits Marked enemies harder with stars.
		dmg *= 1 + Traits.markBonus(target.trait, Effects.MARK_BONUS + (if target.marked then target.markPower else 0)) + (if own.id == "HuntWeakest" then value else 0)
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Marked: extra damage" })
	end
	local markedByOther = target.marked and target.markSource ~= attacker.id
	local hpBefore = target.hp
	self:applyDamage(target, math.floor(dmg), attacker.id, if isAbility then "ability" else "attack", events)
	if self.rules.Thorns and target.side == "E" and attacker.side == "P" then
		-- Only the health the enemy lost counts, and it is plain damage: no effects, no Thorns back.
		local back = math.floor((hpBefore - target.hp) * Tuning.RULE_THORNS)
		if back > 0 then
			self:applyDamage(attacker, back, target.id, "thorns", events)
		end
	end

	if isAbility and wasMarked and target.alive and own.id ~= "HuntWeakest" then
		target.marked = false
		table.insert(events, { type = "markConsumed", target = target.id })
	end

	local passive = attacker.def.passive.id
	if not counter and target.side ~= attacker.side and target.row == "Front" then
		-- Duelist strikes back for anyone in the front row, once per turn, also when the hit defeats them.
		for _, duelist in self:hittable(target.side) do
			if duelist.def.passive.id == "StrikeBack" and duelist.counterTurn ~= self.turn then
				duelist.counterTurn = self.turn
				if duelist == target and target.shield > 0 and target.shieldSource and target.shieldSource ~= target.id then
					codex(events, "Safe Challenge", target, attacker)
				end
				self:hit(duelist, attacker, duelist.atk * (duelist.def.passive.value or 0), false, events, true)
			end
		end
	end
	if not target.alive then
		-- (Only for defeating an enemy: Puppeteer's Pull Strings can make a Sniper hit its own ally.)
		if passive == "HuntWeakest" and wasMarked and target.side ~= attacker.side and attacker.alive and attacker.extraRound ~= self.round then
			if markedByOther then
				codex(events, "One More", attacker, target)
			end
			attacker.extraRound = self.round
			table.insert(self.queue, 1, attacker.id)
			table.insert(events, { type = "extraTurn", target = attacker.id, source = attacker.id })
		end
		return
	end
	if passive == "BurnAndDouble" then
		-- Stoker: the extra damage check above runs first, so only later hits benefit from this Burn.
		self:addBurn(target, attacker, events)
	elseif passive == "PoisonAndMark" then
		self:addPoison(target, attacker, events)
		if not isAbility then
			self:addMark(target, attacker, events)
		end
	elseif passive == "MarkAndHunt" then
		self:addMark(target, attacker, events)
	elseif passive == "PoisonOnAttack" and not isAbility then
		self:addPoison(target, attacker, events)
	elseif passive == "MarkAfterChill" then
		self:addChill(target, attacker, events)
	elseif passive == "ChillOnAttack" then
		self:addChill(target, attacker, events)
		local slowest: Unit? = nil
		for _, ally in self:aliveOn(attacker.side) do
			if ally ~= attacker and (not slowest or speedOf(ally) < speedOf(slowest)) then
				slowest = ally
			end
		end
		if slowest then
			self:addHaste(slowest, attacker.id, events, value, 2)
		end
	elseif passive == "LongBurnOnAttack" and not isAbility then
		-- Pyre: normal attacks Burn. Abilities do not, so Detonate does not re-Burn its target.
		self:addBurn(target, attacker, events, Effects.PYRE_ATTACK_BURN_TICKS)
	end
	Evolutions.afterHit(self, attacker, target, events) -- Evolution: Damage over time
end

-- Passives that follow a whole basic attack rather than each single hit.
function BattleEngine.afterAttack(self: Battle, u: Unit, target: Unit, events: { Event })
	local passive = u.def.passive
	local value = passive.value or 0
	local foes = self:hittable(other(u.side))
	if passive.id == "RegenOnAttack" then
		local ally = weakest(self:aliveOn(u.side))
		if ally then
			self:addRegen(ally, u.id, events, passive.turns)
		end
	elseif passive.id == "RallyOnAttack" then
		local allies = self:aliveOn(u.side)
		local ally = bestAttacker(allies, u)
		if not ally then
			return
		end
		self:addRally(ally, u.id, events, passive.turns)
		if Evolutions.extraTargets(u) > 0 then -- Evolution: Extra target, then the highest attack of the others
			table.remove(allies, table.find(allies, ally))
			for _, other in topAttackers(allies, u, Evolutions.extraTargets(u)) do
				self:addRally(other, u.id, events, passive.turns)
			end
		end
	elseif passive.id == "Pierce" then
		for _, foe in foes do
			if foe ~= target and foe.row == "Back" then
				self:hit(u, foe, u.atk * value, false, events)
				break
			end
		end
	elseif passive.id == "StrongWhileShielded" then
		local ally = if u.shield > 0 then weakest(self:aliveOn(u.side)) else nil
		local amount = if ally then math.floor(ally.maxHp * (passive.team or 0)) else 0
		if ally and amount > ally.shield then
			self:addShield(ally, amount, u.id, events)
		end
	elseif passive.id == "ChainLightning" then
		local carriers = 0
		for _, foe in foes do
			if badEffects(foe) > 0 then
				carriers += 1
			end
		end
		if carriers >= 2 then
			codex(events, "Live Wire", u, target)
		end
		for _, foe in foes do
			if foe ~= target and badEffects(foe) > 0 then
				self:hit(u, foe, u.atk * (value + (passive.team or 0) * badEffects(foe)), false, events)
			end
		end
	elseif passive.id == "CopyEffects" then
		if target.alive and badEffects(target) > 0 then
			local reached: { [Unit]: boolean } = { [target] = true }
			for _ = 1, 1 + Evolutions.extraTargets(u) do -- Evolution: Extra target copies to a second enemy
				local to: Unit? = nil
				for _, foe in foes do
					if not reached[foe] and (not to or badEffects(foe) < badEffects(to)) then
						to = foe
					end
				end
				if not to then
					break
				end
				reached[to] = true
				if fromOther(target.burns, u.id) or fromOther(target.poisons, u.id)
					or (target.marked and target.markSource ~= u.id) or (target.chill > 0 and target.chillSource ~= u.id) then
					codex(events, "Pass It On", u, target)
				end
				self:copyEffects(target, to, u, events)
			end
		end
	elseif passive.id == "FrostStance" and u.row == "Back" then
		for _, foe in foes do
			self:addChill(foe, u, events)
		end
	end
	Evolutions.afterAttack(self, u, target, events) -- Evolution: Extra target
end

-- Passive triggers ------------------------------------------------------------
-- What a trigger does never sets off another trigger, so two of them cannot loop.

BattleEngine.PassiveGives = {
	Heal = function(b: any, owner: Unit, to: Unit, value: number, _turns: number?, events: { Event })
		b:heal(to, math.floor(to.maxHp * value), owner.id, events)
	end,
	Shield = function(b: any, owner: Unit, to: Unit, value: number, _turns: number?, events: { Event })
		b:addShield(to, math.floor(to.maxHp * value), owner.id, events)
	end,
	Regen = function(b: any, owner: Unit, to: Unit, _value: number, turns: number?, events: { Event })
		b:addRegen(to, owner.id, events, turns)
	end,
	Rally = function(b: any, owner: Unit, to: Unit, _value: number, turns: number?, events: { Event })
		b:addRally(to, owner.id, events, turns)
	end,
	Haste = function(b: any, owner: Unit, to: Unit, value: number, turns: number?, events: { Event })
		b:addHaste(to, owner.id, events, value, turns or 1)
	end,
	Burn = function(b: any, owner: Unit, to: Unit, _value: number, turns: number?, events: { Event })
		b:addBurn(to, owner, events, turns)
	end,
	Poison = function(b: any, owner: Unit, to: Unit, _value: number, _turns: number?, events: { Event })
		b:addPoison(to, owner, events)
	end,
	Chill = function(b: any, owner: Unit, to: Unit, _value: number, _turns: number?, events: { Event })
		b:addChill(to, owner, events)
	end,
	Mark = function(b: any, owner: Unit, to: Unit, _value: number, _turns: number?, events: { Event })
		b:addMark(to, owner, events)
	end,
	Damage = function(b: any, owner: Unit, to: Unit, value: number, _turns: number?, events: { Event })
		b:hit(owner, to, owner.atk * value, false, events)
	end,
}

BattleEngine.PassiveTargets = {
	self = function(_b: any, owner: Unit, _target: Unit?): { Unit }
		return { owner }
	end,
	target = function(_b: any, _owner: Unit, target: Unit?): { Unit }
		return { target :: any }
	end,
	weakest = function(b: any, owner: Unit, _target: Unit?): { Unit }
		return { weakest(b:aliveOn(owner.side)) :: any }
	end,
	front = function(b: any, owner: Unit, _target: Unit?): { Unit }
		local list = {}
		for _, ally in b:aliveOn(owner.side) do
			if ally.row == "Front" then
				table.insert(list, ally)
			end
		end
		return list
	end,
	team = function(b: any, owner: Unit, _target: Unit?): { Unit }
		return b:aliveOn(owner.side)
	end,
	foes = function(b: any, owner: Unit, _target: Unit?): { Unit }
		return b:hittable(other(owner.side))
	end,
}

local APPLIED = {
	burnApplied = "Burn", poisonApplied = "Poison", chillApplied = "Chill", marked = "Mark", frozen = "Frozen",
	trapped = "Trapped", regenGain = "Regen", rallyGain = "Rally", shieldGain = "Shield", hasteGain = "Haste",
} :: { [string]: string }

type Moment = { on: string, who: Unit, target: Unit?, effect: string? }

local function addMoments(self: Battle, list: { Moment }, events: { Event })
	local lastHit: { [string]: string } = {}
	for i, e in events :: { any } do
		local source: Unit? = self.byId[e.source or ""]
		local target: Unit? = self.byId[e.target or ""]
		if e.type == "damage" then
			lastHit[e.target] = e.source
			if source and target and source.side ~= target.side and (e.kind == "attack" or e.kind == "ability") then
				table.insert(list, { on = "hit", who = source, target = target })
				table.insert(list, { on = "hurt", who = target, target = source })
			end
		elseif e.type == "defeat" and target then
			local killer = self.byId[lastHit[e.target] or ""]
			if killer and killer.side ~= target.side then
				table.insert(list, { on = "kill", who = killer, target = target })
			end
		elseif e.type == "combo" and source then
			table.insert(list, { on = "combo", who = source, target = target })
		elseif e.type == "shieldBreak" and target then
			-- shortcut: a new Shield in the same move hides who gave the broken one, remember the giver if that ever matters
			local giver = self.byId[target.shieldSource or ""]
			local before = (events :: { any })[i - 1]
			if giver then
				-- Only an enemy's hit "breaks" it: not Burn or Poison, an ally made to hit it, or an ability that takes it away.
				local hit = before and before.type == "damage" and before.target == e.target and (before.kind == "attack" or before.kind == "ability")
				local breaker = if hit then self.byId[before.source] else nil
				table.insert(list, { on = "shieldBreak", who = giver, target = if breaker and breaker.side ~= target.side then breaker else nil })
			end
		elseif APPLIED[e.type] and source and target then
			table.insert(list, { on = "effectApplied", who = source, target = target, effect = APPLIED[e.type] })
		end
	end
end

local function fireTrigger(self: Battle, owner: Unit, index: number, target: Unit?, events: { Event })
	local passive = owner.def.passive
	local t = (passive.triggers :: { HeroData.Trigger })[index]
	local state = owner.triggerState :: { [string]: any }
	local used = state["used" .. index]
	if not owner.alive or owner.trapped > 0
		or (t.every and owner.turnsTaken % t.every ~= 0)
		or (t.limit == "battle" and used) or (t.limit == "round" and used == self.round) then
		return
	end
	for _, to in BattleEngine.PassiveTargets[t.to](self, owner, target) do
		if to.alive then
			state["used" .. index] = self.round
			BattleEngine.PassiveGives[t.give](self, owner, to, t.value or passive.value or 0, t.turns or passive.turns, events)
		end
	end
end

local function runTriggers(self: Battle, events: { Event }, started: boolean, acting: Unit?)
	local owners = {}
	for _, u in self.units do
		if u.triggerState then
			table.insert(owners, u)
		end
	end
	if #owners == 0 then
		return
	end
	local moments: { Moment } = {}
	if started then
		for _, u in owners do
			table.insert(moments, { on = "battleStart", who = u, target = u })
		end
	end
	addMoments(self, moments, events)
	if acting then
		table.insert(moments, { on = "turnStart", who = acting, target = acting })
	end
	for _, m in moments do
		for _, owner in owners do
			for i, t in owner.def.passive.triggers :: { HeroData.Trigger } do
				if t.on == m.on and (m.who == owner or (t.who == "team" and m.who.side == owner.side))
					and (t.effect == nil or t.effect == m.effect) then
					fireTrigger(self, owner, i, m.target, events)
				end
			end
		end
	end
	for _, owner in owners do
		local state = owner.triggerState :: { [string]: any }
		for i, t in owner.def.passive.triggers :: { HeroData.Trigger } do
			if t.on == "lowHealth" then
				for _, u in if t.who == "team" then self:aliveOn(owner.side) else { owner } do
					local key = "low" .. i .. u.id
					local low = u.hp < u.maxHp * (t.below or 0)
					if low and not state[key] then
						fireTrigger(self, owner, i, u, events)
					end
					state[key] = low
				end
			end
		end
	end
end

-- Abilities -----------------------------------------------------------------

function BattleEngine.useAbility(self: Battle, unit: Unit, index: number, events: { Event })
	local ability = unit.def.abilities[index]
	unit.cooldowns[index] = ability.cooldown
	table.insert(events, { type = "ability", source = unit.id, name = ability.name, index = index })
	if ability.id == "Encore" then
		local last = self.lastAbility[unit.side]
		if last then
			codex(events, "Second Verse", unit, nil)
			self:runAbility(unit, last, events)
		end
		return
	end
	self:runAbility(unit, ability, events)
	if unit.def.id ~= "Conductor" then
		self.lastAbility[unit.side] = ability
	end
end

function BattleEngine.runAbility(self: Battle, unit: Unit, ability: HeroData.Ability, events: { Event })
	local foeSide = other(unit.side)
	local id = ability.id
	local power = unit.atk * (ability.value or 0)

	local function hitAll(afterHit: ((Unit) -> ())?)
		for _, foe in self:hittable(foeSide) do
			self:hit(unit, foe, power, true, events)
			if afterHit then
				afterHit(foe)
			end
		end
	end


	if id == "Volley" then
		hitAll()
	elseif id == "Protect" then
		local target = weakest(self:aliveOn(unit.side))
		if target then
			self:addShield(target, math.floor(target.maxHp * Tuning.PROTECT_SHIELD_RATIO), unit.id, events)
		end
	elseif id == "Taunt" then
		unit.taunt = Tuning.TAUNT_TURNS + self.extraTurns
		table.insert(events, { type = "taunt", target = unit.id, source = unit.id })
	elseif id == "Bulwark" then
		self:addShield(unit, math.floor(unit.maxHp * Tuning.BULWARK_SHIELD_RATIO), unit.id, events)
	elseif id == "Flare" then
		for _, foe in self:hittable(foeSide) do
			self:addBurn(foe, unit, events, Effects.FLARE_BURN_TICKS)
		end
	elseif id == "Detonate" then
		-- Picks the enemy with the most Burn left, unless one is Taunting (Earl's Taunt rule, 2026-12-22).
		local target: Unit? = self:taunter(foeSide)
		if not target then
			for _, foe in self:hittable(foeSide) do
				if not target or totalBurn(foe) > totalBurn(target) then
					target = foe
				end
			end
		end
		if target then
			local total = totalBurn(target)
			if fromOther(target.burns, unit.id) then
				codex(events, "Set It Off", unit, target)
			end
			target.burns = {}
			table.insert(events, { type = "detonate", source = unit.id, target = target.id, total = total })
			self:hit(unit, target, math.max(total, power), true, events)
		end
	elseif id == "VoidStep" then
		-- The enemy with the most debuffs: up to 3 of them add damage, then they are spent.
		local target = self:taunter(foeSide) or mostEffects(self:hittable(foeSide)) or self:pickTarget(foeSide, unit)
		if target then
			local spent = {}
			for _, kind in { "Burn", "Poison", "Mark", "Chill", "Frozen" } do
				local on = if kind == "Burn" then #target.burns > 0
					elseif kind == "Poison" then #target.poisons > 0
					elseif kind == "Mark" then target.marked
					elseif kind == "Chill" then target.chill > 0
					else target.frozen
				if on and #spent < 3 then
					table.insert(spent, kind)
				end
			end
			self:hit(unit, target, unit.atk * ((ability.value or 0) + (ability.bonus or 0) * #spent), true, events)
			for _, kind in spent do
				if kind == "Burn" then
					target.burns = {}
				elseif kind == "Poison" then
					target.poisons = {}
				elseif kind == "Mark" then
					target.marked = false
				elseif kind == "Chill" then
					target.chill = 0
				else
					target.frozen = false
				end
			end
		end
	elseif id == "RibbonDance" then
		local target = self:taunter(foeSide) or leastHealth(self:hittable(foeSide))
		if target then
			self:hit(unit, target, power, true, events)
		end
	elseif id == "Swarm" or id == "ToxicCloud" then
		hitAll(function(foe)
			self:addPoison(foe, unit, events)
		end)
	elseif id == "IceHook" or id == "GlacierCut" then
		local target = self:pickTarget(foeSide, unit)
		if target then
			self:hit(unit, target, power, true, events)
			self:addChill(target, unit, events)
			if id == "IceHook" then
				Evolutions.afterHook(self, unit, target, power, events) -- Evolution: Extra target
			end
		end
	elseif id == "FreshBread" then
		for _, ally in self:aliveOn(unit.side) do
			self:heal(ally, math.floor(ally.maxHp * (ability.value or 0)), unit.id, events)
			self:addRegen(ally, unit.id, events)
		end
	elseif id == "GreatBell" then
		for _, ally in self:aliveOn(unit.side) do
			if badEffects(ally) > 0 then
				self:cleanse(ally)
				table.insert(events, { type = "cleanse", target = ally.id, source = unit.id })
			end
		end
		hitAll()
	elseif id == "Charge" then
		local front = {}
		for _, foe in self:hittable(foeSide) do
			if foe.row == "Front" then
				table.insert(front, foe)
			end
		end
		if #front == 0 then
			-- No front row left: Charge hits just one enemy (its usual target), not every one.
			local target = self:pickTarget(foeSide, unit)
			front = if target then { target } else {}
		end
		for _, foe in front do
			self:hit(unit, foe, power, true, events)
		end
	elseif id == "StaticField" then
		hitAll(function(foe)
			self:addMark(foe, unit, events)
		end)
	elseif id == "Thunderclap" then
		for _, foe in self:hittable(foeSide) do
			self:hit(unit, foe, if badEffects(foe) > 0 then power * 2 else power, true, events)
		end
	elseif id == "EnGarde" then
		unit.taunt = Tuning.TAUNT_TURNS + self.extraTurns
		table.insert(events, { type = "taunt", target = unit.id, source = unit.id })
	elseif id == "Flurry" then
		local target = self:pickTarget(foeSide, unit)
		for _ = 1, 3 do
			if target then
				self:hit(unit, target, power, true, events)
			end
		end
	elseif id == "PullStrings" then
		local puppet = highestAttack(self:hittable(foeSide))
		if puppet then
			local victim: Unit? = nil
			for _, foe in self:hittable(foeSide) do
				if foe ~= puppet then
					victim = foe
					break
				end
			end
			if victim then -- never itself
				self:hit(puppet, victim, puppet.atk * (ability.value or 1), true, events)
			end
		end
	elseif id == "Tangle" then
		local foes = self:hittable(foeSide)
		local from = mostEffects(foes)
		if from then
			for _, foe in foes do
				if foe ~= from then
					self:copyEffects(from, foe, unit, events)
				end
			end
		end
	elseif id == "LineUp" or id == "LongShot" then
		local target = self:taunter(foeSide) or leastHealth(self:hittable(foeSide))
		if target then
			self:hit(unit, target, power, true, events)
			if id == "LineUp" then
				self:addMark(target, unit, events)
			end
		end
	elseif id == "TimeBreak" then
		unit.shield = 0
		for _, foe in self:hittable(foeSide) do
			self:hit(unit, foe, unit.atk * (ability.value or 1), true, events)
		end
	elseif id == "WarmLight" or id == "Mend" then
		local target = weakest(self:aliveOn(unit.side))
		if target then
			self:heal(target, math.floor(target.maxHp * (ability.value or 0)), unit.id, events)
		end
	elseif id == "Fireflies" then
		for _, ally in self:aliveOn(unit.side) do
			self:heal(ally, math.floor(ally.maxHp * (ability.value or 0)), unit.id, events)
		end
	elseif id == "Catalyst" then
		local dealt = 0
		for _, foe in self:hittable(foeSide) do
			local total = 0
			for _, p in foe.poisons do
				total += p.dmg * p.ticks
			end
			if total > 0 then
				if fromOther(foe.poisons, unit.id) then
					codex(events, "Bad Medicine", unit, foe)
				end
				foe.poisons = {}
				local before = foe.hp
				self:applyDamage(foe, total, unit.id, "ability", events, "poison") -- it is Poison dealt at once, so Ironhide does not cut it
				dealt += math.max(0, before - foe.hp)
			end
		end
		local team = self:aliveOn(unit.side)
		for _, ally in team do
			self:heal(ally, math.floor(dealt * (ability.value or 0) / #team), unit.id, events)
		end
	elseif id == "IceArmor" then
		self:addShield(unit, math.floor(unit.maxHp * (ability.value or 0)), unit.id, events)
	elseif id == "Crescendo" then
		for _, ally in self:aliveOn(unit.side) do
			self:addRally(ally, unit.id, events)
		end
	elseif id == "Unravel" then
		local target = self:pickTarget(foeSide, unit)
		if target then
			self:hit(unit, target, power, true, events)
			self:addBurn(target, unit, events)
			self:addPoison(target, unit, events)
			self:addChill(target, unit, events)
		end
	elseif id == "RiftTear" then
		hitAll()
		local from = mostEffects(self:aliveOn(foeSide))
		if from then
			for _, foe in self:hittable(foeSide) do
				if badEffects(foe) == 0 then
					self:copyOne(from, foe, unit, events)
				end
			end
		end
	elseif id == "SlowTime" then
		hitAll(function(foe)
			self:addChill(foe, unit, events)
		end)
	elseif id == "FastForward" then
		-- Not an ally inside a snow globe: the extra turn would be skipped and break the globe early.
		local ally = bestAttacker(self:hittable(unit.side), unit)
		if ally then
			table.insert(self.queue, 1, ally.id)
			table.insert(events, { type = "extraTurn", target = ally.id, source = unit.id })
		end
	elseif id == "Rewind" then
		for _, ally in self:aliveOn(unit.side) do
			if ally ~= unit then
				for i in ally.cooldowns do
					ally.cooldowns[i] = 0
				end
			end
		end
	elseif id == "Snowglobe" then
		local ally = weakest(self:hittable(unit.side))
		if ally then
			self:heal(ally, math.floor(ally.maxHp * (ability.value or 0)), unit.id, events)
			self:trap(ally, unit, Tuning.GLOBE_TURNS, events)
		end
	elseif id == "FlurryShake" then
		hitAll(function(foe)
			self:addChill(foe, unit, events)
		end)
	elseif id == "SnowDome" then
		for _, ally in self:aliveOn(unit.side) do
			self:addShield(ally, math.floor(ally.maxHp * (ability.value or 0)), unit.id, events)
		end
	elseif id == "Smash" then
		local foes = {}
		for _, foe in self:hittable(foeSide) do
			if foe.row == "Front" then
				table.insert(foes, foe)
			end
		end
		if #foes == 0 then
			foes = self:hittable(foeSide)
		end
		for _, foe in foes do
			self:hit(unit, foe, power, true, events)
		end
	end
end

-- Turn flow -----------------------------------------------------------------

function BattleEngine.buildRound(self: Battle)
	local list = self:aliveOn("P")
	for _, u in self:aliveOn("E") do
		table.insert(list, u)
	end
	self.round += 1
	if self.round > 1 then
		self.tieFirst = other(self.tieFirst)
	end
	local tieFirst = self.tieFirst
	table.sort(list, function(a, b)
		return speedOrder(a, b, tieFirst)
	end)
	self.queue = {}
	for _, u in list do
		table.insert(self.queue, u.id)
	end
	-- Timekeeper's time loop: with a hero of every rarity, the team acts a second time every few rounds.
	-- One loop per side: two Timekeepers on a team (Duo Tower) still make it act twice, not three times.
	local looped: { [string]: boolean } = {}
	for _, keeper in list do
		local passive = keeper.def.passive
		if passive.id == "UndoDefeat" and not looped[keeper.side] and self.allRarities[keeper.side] and self.round % (passive.turns or math.huge) == 0 then
			looped[keeper.side] = true
			self.loopedBy = keeper.id
			for _, u in list do
				if u.side == keeper.side then
					table.insert(self.queue, u.id)
				end
			end
		end
	end
end

-- Upcoming turn order for the UI: rest of this round, then predicted next rounds.
function BattleEngine.upcoming(self: Battle, count: number): { string }
	local out = {}
	for _, id in self.queue do
		if #out >= count then
			break -- Duo Tower rounds are longer than the strip
		end
		if self.byId[id].alive then
			table.insert(out, id)
		end
	end
	local nextRound = self:aliveOn("P")
	for _, u in self:aliveOn("E") do
		table.insert(nextRound, u)
	end
	local nextFirst = if self.round > 0 then other(self.tieFirst) else self.tieFirst
	table.sort(nextRound, function(a, b)
		return speedOrder(a, b, nextFirst)
	end)
	while #out < count and #nextRound > 0 do
		for _, u in nextRound do
			table.insert(out, u.id)
			if #out >= count then
				break
			end
		end
	end
	return out
end

local function beginTurn(self: Battle): ({ Event }, boolean)
	local unit: Unit? = nil
	while not unit do
		if #self.queue == 0 then
			self:buildRound()
		end
		local id = table.remove(self.queue, 1) :: string
		local candidate = self.byId[id]
		if candidate.alive then
			unit = candidate
		end
	end
	local u = unit :: Unit
	self.current = u
	self.turn += 1
	u.turnsTaken += 1
	u.actedRound = self.round
	local events: { Event } = { { type = "turn", unit = u.id, turn = self.turn } }
	if self.loopedBy then
		table.insert(events, { type = "passive", source = self.loopedBy, text = "Time loops! The whole team acts twice this round." })
		self.loopedBy = nil
	end
	local bonus = self:suddenDeathBonus()
	if bonus > 0 and self.suddenDeathShown < self.round then
		self.suddenDeathShown = self.round
		local first = self.pvp and self.round == self.pvp.suddenDeathRound
		table.insert(events, {
			type = "passive",
			source = u.id,
			text = string.format("%s All damage +%d%% this round.", if first then "Sudden death!" else "Sudden death grows.", math.floor(bonus * 100 + 0.5)),
		})
	end

	-- Start-of-battle passives, once, before anyone acts.
	if not self.started then
		self.started = true
		for _, owner in self.units do
			local start = owner.def.passive
			if start.id == "RallyFrontAtStart" or start.id == "RallyTeamAtStart" or start.id == "RegenTeamAtStart" then
				for _, ally in self:aliveOn(owner.side) do
					if start.id == "RegenTeamAtStart" then
						self:addRegen(ally, owner.id, events, start.turns, powerOf(owner, "Regen"))
					elseif start.id == "RallyTeamAtStart" or ally.row == "Front" then
						self:addRally(ally, owner.id, events, start.turns)
					end
				end
				if start.id == "RallyFrontAtStart" then -- Evolution: Extra target, in the back row
					local back = {}
					for _, ally in self:aliveOn(owner.side) do
						if ally.row == "Back" then
							table.insert(back, ally)
						end
					end
					for _, ally in topAttackers(back, owner, Evolutions.extraTargets(owner)) do
						self:addRally(ally, owner.id, events, start.turns)
					end
				end
			end
			if owner.alive and owner.def.passive.id == "FrontShieldAtStart" then
				for _, ally in self:aliveOn(owner.side) do
					if ally.row == "Front" then
						self:addShield(ally, math.floor(ally.maxHp * (start.value or 0)), owner.id, events)
					end
				end
			end
		end
	end
	self:checkRules(events)
	if u.trapped > 0 then
		-- Inside a snow globe: nothing ticks, the turn is skipped, and the last one breaks it.
		u.trapped -= 1
		self.globeSkipped = u -- endTurn must not tick its Rally or Haste (nor a Rally Thaw gives as it breaks out)
		u.skippedLast = true -- so Ice Fisher can't freeze it straight after: never two skipped turns in a row
		table.insert(events, { type = "skipped", target = u.id, reason = "globe" })
		if u.trapped == 0 then
			self:breakOut(u, events)
		end
		self:checkRules(events)
		return events, false
	end
	if u.taunt > 0 then
		u.taunt -= 1
		if u.taunt == 0 then
			table.insert(events, { type = "tauntEnd", target = u.id })
		end
	end

	for i, cd in u.cooldowns do
		if cd > 0 then
			u.cooldowns[i] = cd - 1
		end
	end

	-- Regen heals before Burn and Poison hurt, so it can save a hero.
	local regen = u.regen
	if regen then
		self:heal(u, math.floor(u.maxHp * regen.ratio), regen.source, events)
		regen.ticks -= 1
		if regen.ticks <= 0 then
			u.regen = nil
			local baker = firstWith(self, u.side, "RegenTeamAtStart")
			if baker then
				self:addRally(u, baker.id, events, 1)
			end
		end
	end

	for _, dot in { { list = "burns", kind = "burn" }, { list = "poisons", kind = "poison" } } do
		local remaining = {}
		local list = (u :: any)[dot.list]
		for _, b in list do
			local before = u.hp
			self:applyDamage(u, b.dmg, b.source, dot.kind, events)
			local keeper = if dot.kind == "poison" and u.hp < before then firstWith(self, other(u.side), "PoisonHeals") else nil
			if keeper then
				if b.source ~= keeper.id then
					codex(events, "Outbreak", keeper, u)
				end
				local ally = leastHealth(self:aliveOn(keeper.side)) :: Unit
				self:heal(ally, math.floor((before - u.hp) * (keeper.def.passive.value or 0)), keeper.id, events)
			end
			if not u.alive then
				return events, false
			end
			if (u :: any)[dot.list] ~= list then
				-- Timekeeper just rescued this unit, which cleared its bad effects.
				remaining = {}
				break
			end
			b.ticks -= 1
			if b.ticks > 0 then
				table.insert(remaining, b)
			end
		end
		(u :: any)[dot.list] = remaining
	end

	if u.chill > 0 then
		u.chill -= 1
		local fisher = if u.chill == 0 then firstWith(self, other(u.side), "MarkAfterChill") else nil
		if fisher then
			if u.chillSource ~= fisher.id then
				codex(events, "Cold Snap", fisher, u)
			end
			self:addMark(u, fisher, events)
		end
	end
	if u.frozen then
		u.frozen = false
		u.skippedLast = true
		table.insert(events, { type = "skipped", target = u.id })
		return events, false
	end
	u.skippedLast = false

	local passive = u.def.passive.id
	if passive == "CleanseOnTurn" then
		for _ = 1, 1 + Evolutions.extraTargets(u) do -- Evolution: Extra target clears a second ally
			local ally = mostEffects(self:aliveOn(u.side))
			if ally then
				self:cleanse(ally)
				table.insert(events, { type = "cleanse", target = ally.id, source = u.id })
				self:addRally(ally, u.id, events, 1)
			end
		end
	end
	if passive == "ShieldEvery3" and u.turnsTaken % 3 == 0 then
		self:addShield(u, Tuning.BOSS_SHIELD, u.id, events)
	elseif passive == "WindUp" and u.turnsTaken % 3 == 0 then
		self:addShield(u, math.floor(u.maxHp * (u.def.passive.value or 0)), u.id, events)
		table.insert(events, { type = "passive", source = u.id, text = u.name .. " is winding up! Break its Shield before its next turn." })
	end
	self:checkRules(events)
	return events, true
end

-- Starts the next unit's turn: cooldowns tick down, Burns tick, start-of-turn passives.
-- Returns events and whether the unit is still able to act.
function BattleEngine.startTurn(self: Battle): ({ Event }, boolean)
	local first = not self.started
	local events, canAct = beginTurn(self)
	local u = self.current :: Unit
	runTriggers(self, events, first, if canAct then u else nil)
	return events, canAct and u.alive
end

-- True when a player hero is waiting for the player to pick (manual mode).
-- In an Echo Duel both sides belong to players.
function BattleEngine.needsChoice(self: Battle, autoOn: boolean): boolean
	local u = self.current
	return u ~= nil and u.alive and (u.side == "P" or self.pvp ~= nil) and not autoOn and #self:readyAbilities(u) > 0
end

-- choice: ability index, 0 for a basic attack, or nil for the auto rule
-- (first ready ability, otherwise a basic attack). Invalid choices fall back to auto.
function BattleEngine.resolveAction(self: Battle, choice: number?): { Event }
	local u = self.current
	local events: { Event } = {}
	if not u or not u.alive then
		return events
	end
	if choice == nil and SmartAuto.appliesTo(self, u) then
		choice = SmartAuto.choose(self, (self :: any).smartWeights) -- Smart Auto picks for the player's heroes
	end
	local ready = self:readyAbilities(u)
	local pick = choice
	if pick ~= 0 and not (pick and table.find(ready, pick)) then
		pick = ready[1] or 0
	end
	if pick and pick > 0 then
		self:useAbility(u, pick, events)
	else
		local target = self:pickTarget(other(u.side), u)
		if target then
			table.insert(events, { type = "attack", source = u.id, target = target.id })
			self:hit(u, target, u.atk, false, events)
			if u.alive then
				self:afterAttack(u, target, events)
			end
		end
	end
	runTriggers(self, events, false, nil)
	self:checkRules(events)
	return events
end

-- Share of a side's total max health still standing (0 to 1).
function BattleEngine.healthShare(self: Battle, side: string): number
	local hp, max = 0, 0
	for _, u in self.units do
		if u.side == side then
			max += u.maxHp
			if u.alive then
				hp += u.hp
			end
		end
	end
	return if max > 0 then hp / max else 0
end

-- Echo Duels: both sides are players, so neither side gets the PvE tie-breaks.
-- Both teams down on the same turn = draw. At the round limit, the side with the larger share of
-- its health left wins; an exact tie is a draw.
local function pvpResult(self: Battle): string?
	local pAlive, eAlive = #self:aliveOn("P") > 0, #self:aliveOn("E") > 0
	if not pAlive and not eAlive then
		return "draw"
	elseif not eAlive then
		return "win"
	elseif not pAlive then
		return "lose"
	elseif self.round > self.roundLimit then
		local rule = if self.pvp then self.pvp.limitRule else nil
		if rule == "draw" then
			return "draw"
		end
		local p, e = self:healthShare("P"), self:healthShare("E")
		return if p > e then "win" elseif e > p then "lose" else "draw"
	end
	return nil
end

-- Checks for a winner after a turn. Returns "win", "lose" or nil ("draw" is possible in Echo Duels).
-- "win" and "lose" are from side P's point of view.
function BattleEngine.endTurn(self: Battle): string?
	local u = self.current
	local globed = u ~= nil and self.globeSkipped == u
	self.globeSkipped = nil
	if u and not globed and u.rally > 0 then
		u.rally -= 1
	end
	if u and not globed and u.haste > 0 then
		u.haste -= 1
	end
	if self.pvp then
		self.result = pvpResult(self)
	elseif #self:aliveOn("E") == 0 then
		self.result = "win"
	elseif #self:aliveOn("P") == 0 then
		self.result = "lose"
	elseif self.round > self.roundLimit then
		self.result = "lose"
	end
	return self.result
end

-- Plain table the server sends to the client.
function BattleEngine.snapshot(self: Battle): { [string]: any }
	local units = {}
	for _, u in self.units do
		local burnTotal = totalBurn(u)
		-- Off cooldown but useless right now, so the button can look unavailable.
		local blocked = {}
		local ready = self:readyAbilities(u)
		for i, cd in u.cooldowns do
			blocked[i] = cd <= 0 and not table.find(ready, i)
		end
		table.insert(units, {
			id = u.id,
			defId = u.def.id,
			name = u.name,
			side = u.side,
			owner = u.owner,
			row = u.row,
			slot = u.slot,
			hp = u.hp,
			maxHp = u.maxHp,
			atk = u.atk,
			spd = u.spd,
			shield = u.shield,
			burnCount = #u.burns,
			burnTotal = burnTotal,
			poisonCount = #u.poisons,
			regen = u.regen ~= nil,
			chill = u.chill > 0,
			frozen = u.frozen,
			rally = u.rally > 0,
			haste = u.haste > 0,
			marked = u.marked,
			trapped = u.trapped,
			taunt = u.taunt,
			cooldowns = table.clone(u.cooldowns),
			blocked = blocked,
			alive = u.alive,
			rowBuffActive = u.rowBuffActive,
			evo = u.evo,
			stars = u.stars,
		})
	end
	return {
		units = units,
		turn = self.turn,
		round = self.round,
		roundLimit = self.roundLimit,
		current = if self.current then self.current.id else nil,
		upcoming = self:upcoming(8),
	}
end

-- Runs a whole fight with the auto rule for both sides. Used for balance checks.
function BattleEngine.simulateAuto(team, enemies): (string, number)
	local battle = BattleEngine.new(team, enemies)
	while true do
		local _, canAct = battle:startTurn()
		if canAct then
			battle:resolveAction(nil)
		end
		local result = battle:endTurn()
		if result then
			return result, battle.turn
		end
	end
end

return BattleEngine
