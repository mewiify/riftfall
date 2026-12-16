--!strict
-- Turn-based battle rules for the combat test. Runs on the server (D-069).
-- No randomness: the same choices always give the same fight.
--
-- Rules used (decisions in the Riftfall Vault):
--   D-011 teams of up to 5: 2 front, 3 back
--   D-012 single-target attacks hit the front row first
--   D-013 visible speed-based turn order (rounds, fastest first)
--   D-015/D-017 safety limit of 60 turns; the attacker (the player) loses
--   D-022 personal row buff when a hero stands in its suggested row
--   D-061/D-062 up to 3 abilities, one action per turn, each ability has its own cooldown,
--                auto uses the first ready ability

local Effects = require(script.Parent.Effects)
local HeroData = require(script.Parent.HeroData)
local EnemyData = require(script.Parent.EnemyData)

type UnitDef = HeroData.UnitDef

export type Burn = { dmg: number, ticks: number, source: string }
export type Regen = { ratio: number, ticks: number, source: string }

export type Unit = {
	id: string,
	def: UnitDef,
	name: string,
	side: string, -- "P" (player) or "E" (enemy)
	row: string,
	slot: number,
	maxHp: number,
	hp: number,
	atk: number,
	spd: number,
	shield: number,
	burns: { Burn },
	poisons: { Burn }, -- same shape as a Burn; any Poison also weakens its owner
	regen: Regen?,
	marked: boolean,
	taunt: number, -- own turns left of drawing enemy attacks
	cooldowns: { number },
	alive: boolean,
	turnsTaken: number,
	rowBuffActive: boolean,
}

export type Event = { [string]: any }

local BattleEngine = {}
BattleEngine.__index = BattleEngine

-- Placeholder numbers, tuned in playtests.
local Tuning = {
	SAFETY_ROUND_LIMIT = 60, -- D-015: hidden limit far beyond normal fights, counted in rounds
	GUARD_DAMAGE_REDUCTION = 0.1, -- Guard passive: share of all incoming damage he ignores
	PROTECT_SHIELD_RATIO = 0.15, -- Guard Protect: share of the receiver's max health
	BULWARK_SHIELD_RATIO = 0.35, -- Warden Bulwark: share of his own max health
	FRONT_SHIELD_RATIO = 0.2, -- Warden passive: share of each front-row ally's max health
	TAUNT_TURNS = 2,
	BOSS_SHIELD = 600,
	SMASH_MULT = 4,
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
	},
	BattleEngine
))

local function makeUnit(def: UnitDef, side: string, row: string, slot: number, id: string): Unit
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
		marked = false,
		taunt = 0,
		cooldowns = cooldowns,
		alive = true,
		turnsTaken = 0,
		rowBuffActive = buff ~= nil,
	}
end

-- opts.heroMult[heroId] scales a hero's health and attack (levels and stars);
-- opts.enemyScale scales every enemy (campaign difficulty);
-- opts.enemyHpScale replaces it for enemy health only.
export type Options = { heroMult: { [string]: number }?, enemyScale: number?, enemyHpScale: number? }

function BattleEngine.new(
	team: { Front: { string }, Back: { string } },
	enemies: { Front: { string }, Back: { string } },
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
	}, BattleEngine)

	local function add(layout, side, defs, multFor)
		local n = 0
		for _, row in { "Front", "Back" } do
			for slot, defId in layout[row] do
				local def = defs[defId]
				assert(def, "Unknown unit " .. tostring(defId))
				n += 1
				local unit = makeUnit(def, side, row, slot, side .. n)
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
	end)
	add(enemies, "E", EnemyData, function()
		return enemyScale, enemyHpScale
	end)
	return self
end

-- Helpers -------------------------------------------------------------------

local function speedOrder(a: Unit, b: Unit): boolean
	if a.spd ~= b.spd then
		return a.spd > b.spd
	end
	if a.side ~= b.side then
		return a.side == "P"
	end
	if a.row ~= b.row then
		return a.row == "Front"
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

local function totalBurn(u: Unit): number
	local total = 0
	for _, b in u.burns do
		total += b.dmg * b.ticks
	end
	return total
end

-- Front row first (D-012), then lowest slot, so targeting is easy to read.
function BattleEngine.pickTarget(self: Battle, side: string): Unit?
	-- A Taunting unit draws single-target attacks.
	for _, u in self:aliveOn(side) do
		if u.taunt > 0 then
			return u
		end
	end
	local best: Unit? = nil
	for _, u in self:aliveOn(side) do
		if not best then
			best = u
		else
			local b = best :: Unit
			if (u.row == "Front" and b.row ~= "Front") or (u.row == b.row and u.slot < b.slot) then
				best = u
			end
		end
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

function BattleEngine.readyAbilities(self: Battle, unit: Unit): { number }
	local ready = {}
	for i, cd in unit.cooldowns do
		-- Bulwark cannot be used while its user already has a Shield.
		local blocked = unit.def.abilities[i].id == "Bulwark" and unit.shield > 0
		if cd <= 0 and not blocked then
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
	local before = target.hp
	target.hp = math.min(target.maxHp, target.hp + amount)
	table.insert(events, { type = "heal", target = target.id, source = sourceId, amount = target.hp - before })
end

function BattleEngine.applyDamage(self: Battle, target: Unit, amount: number, sourceId: string, kind: string, events: { Event })
	if target.def.passive.id == "DamageReduction" then
		amount = math.floor(amount * (1 - Tuning.GUARD_DAMAGE_REDUCTION))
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
	target.hp = math.max(0, target.hp - amount)
	table.insert(events, {
		type = "damage",
		target = target.id,
		source = sourceId,
		amount = amount,
		absorbed = absorbed,
		kind = kind,
	})
	if broke then
		table.insert(events, { type = "shieldBreak", target = target.id })
	end
	if target.hp <= 0 then
		target.alive = false
		target.burns = {}
		target.poisons = {}
		target.regen = nil
		target.marked = false
		target.taunt = 0
		target.shield = 0
		table.insert(events, { type = "defeat", target = target.id })
		return
	end
end

function BattleEngine.addBurn(self: Battle, target: Unit, source: Unit, events: { Event }, ticks: number?)
	if not target.alive then
		return
	end
	table.insert(target.burns, {
		dmg = math.max(1, math.floor(source.atk * Effects.BURN_RATIO)),
		ticks = ticks or Effects.BURN_TICKS,
		source = source.id,
	})
	table.insert(events, { type = "burnApplied", target = target.id, source = source.id })
end

-- Each hit adds its own Poison damage. The weakening does not stack (see hit).
function BattleEngine.addPoison(self: Battle, target: Unit, source: Unit, events: { Event })
	if not target.alive then
		return
	end
	table.insert(target.poisons, {
		dmg = math.max(1, math.floor(source.atk * Effects.POISON_RATIO)),
		ticks = Effects.POISON_TICKS,
		source = source.id,
	})
	table.insert(events, { type = "poisonApplied", target = target.id, source = source.id })
end

-- Regen does not stack: a new one replaces the old one.
function BattleEngine.addRegen(self: Battle, target: Unit, sourceId: string, events: { Event })
	if not target.alive then
		return
	end
	target.regen = { ratio = Effects.REGEN_RATIO, ticks = Effects.REGEN_TICKS, source = sourceId }
	table.insert(events, { type = "regenGain", target = target.id, source = sourceId })
end

function BattleEngine.addShield(self: Battle, target: Unit, amount: number, sourceId: string, events: { Event })
	if not target.alive then
		return
	end
	target.shield = math.max(target.shield, amount)
	table.insert(events, { type = "shieldGain", target = target.id, source = sourceId, amount = target.shield })
end

-- One hit from attacker to target. Applies Mark bonus, passives, and Mark use-up.
function BattleEngine.hit(self: Battle, attacker: Unit, target: Unit, base: number, isAbility: boolean, events: { Event })
	if not target.alive then
		return
	end
	local dmg = base
	if #attacker.poisons > 0 then
		dmg *= 1 - Effects.POISON_WEAKEN
	end
	if attacker.def.passive.id == "BurnAndDouble" and #target.burns > 0 then
		dmg *= 2
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Burning: double damage" })
	end
	local wasMarked = target.marked
	if wasMarked then
		dmg *= 1 + Effects.MARK_BONUS
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Marked: extra damage" })
	end
	self:applyDamage(target, math.floor(dmg), attacker.id, if isAbility then "ability" else "attack", events)

	if isAbility and wasMarked and target.alive then
		target.marked = false
		table.insert(events, { type = "markConsumed", target = target.id })
	end

	if not target.alive then
		return
	end
	local passive = attacker.def.passive.id
	if passive == "BurnAndDouble" then
		-- Stoker: the double damage check above runs first, so only later hits benefit from this Burn.
		self:addBurn(target, attacker, events)
	elseif passive == "PoisonOnHit" then
		self:addPoison(target, attacker, events)
	elseif passive == "MarkOnAttack" then
		target.marked = true
		table.insert(events, { type = "marked", target = target.id, source = attacker.id })
	elseif passive == "LongBurnOnAttack" and not isAbility then
		-- Pyre: normal attacks Burn. Abilities do not, so Detonate does not re-Burn its target.
		self:addBurn(target, attacker, events, Effects.PYRE_ATTACK_BURN_TICKS)
	end
end

-- Abilities -----------------------------------------------------------------

function BattleEngine.useAbility(self: Battle, unit: Unit, index: number, events: { Event })
	local ability = unit.def.abilities[index]
	unit.cooldowns[index] = ability.cooldown
	table.insert(events, { type = "ability", source = unit.id, name = ability.name, index = index })
	local foeSide = other(unit.side)
	local id = ability.id

	if id == "Volley" then
		for _, foe in self:aliveOn(foeSide) do
			self:hit(unit, foe, unit.atk * 0.5, true, events)
		end
	elseif id == "Protect" then
		local target = weakest(self:aliveOn(unit.side))
		if target then
			self:addShield(target, math.floor(target.maxHp * Tuning.PROTECT_SHIELD_RATIO), unit.id, events)
		end
	elseif id == "Taunt" then
		unit.taunt = Tuning.TAUNT_TURNS
		table.insert(events, { type = "taunt", target = unit.id, source = unit.id })
	elseif id == "Bulwark" then
		self:addShield(unit, math.floor(unit.maxHp * Tuning.BULWARK_SHIELD_RATIO), unit.id, events)
	elseif id == "Flare" then
		for _, foe in self:aliveOn(foeSide) do
			self:addBurn(foe, unit, events, Effects.FLARE_BURN_TICKS)
		end
	elseif id == "Detonate" then
		-- Picks the enemy with the most Burn left.
		local target: Unit? = nil
		for _, foe in self:aliveOn(foeSide) do
			if not target or totalBurn(foe) > totalBurn(target) then
				target = foe
			end
		end
		if target then
			local total = totalBurn(target)
			target.burns = {}
			table.insert(events, { type = "detonate", source = unit.id, target = target.id, total = total })
			self:hit(unit, target, math.max(total, unit.atk * 0.5), true, events)
		end
	elseif id == "Smash" then
		local foes = {}
		for _, foe in self:aliveOn(foeSide) do
			if foe.row == "Front" then
				table.insert(foes, foe)
			end
		end
		if #foes == 0 then
			foes = self:aliveOn(foeSide)
		end
		for _, foe in foes do
			self:hit(unit, foe, unit.atk * Tuning.SMASH_MULT, true, events)
		end
	end
end

-- Turn flow -----------------------------------------------------------------

function BattleEngine.buildRound(self: Battle)
	local list = self:aliveOn("P")
	for _, u in self:aliveOn("E") do
		table.insert(list, u)
	end
	table.sort(list, speedOrder)
	self.queue = {}
	for _, u in list do
		table.insert(self.queue, u.id)
	end
	self.round += 1
end

-- Upcoming turn order for the UI: rest of this round, then predicted next rounds.
function BattleEngine.upcoming(self: Battle, count: number): { string }
	local out = {}
	for _, id in self.queue do
		if self.byId[id].alive then
			table.insert(out, id)
		end
	end
	local nextRound = self:aliveOn("P")
	for _, u in self:aliveOn("E") do
		table.insert(nextRound, u)
	end
	table.sort(nextRound, speedOrder)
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

-- Starts the next unit's turn: cooldowns tick down, Burns tick, start-of-turn passives.
-- Returns events and whether the unit is still able to act.
function BattleEngine.startTurn(self: Battle): ({ Event }, boolean)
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
	local events: { Event } = { { type = "turn", unit = u.id, turn = self.turn } }

	-- Start-of-battle passives, once, before anyone acts.
	if not self.started then
		self.started = true
		for _, owner in self.units do
			if owner.alive and owner.def.passive.id == "FrontShieldAtStart" then
				for _, ally in self:aliveOn(owner.side) do
					if ally.row == "Front" then
						self:addShield(ally, math.floor(ally.maxHp * Tuning.FRONT_SHIELD_RATIO), owner.id, events)
					end
				end
			end
		end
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
		end
	end

	for _, dot in { { list = "burns", kind = "burn" }, { list = "poisons", kind = "poison" } } do
		local remaining = {}
		for _, b in (u :: any)[dot.list] do
			self:applyDamage(u, b.dmg, b.source, dot.kind, events)
			if not u.alive then
				return events, false
			end
			b.ticks -= 1
			if b.ticks > 0 then
				table.insert(remaining, b)
			end
		end
		(u :: any)[dot.list] = remaining
	end

	local passive = u.def.passive.id
	if passive == "ShieldEvery3" and u.turnsTaken % 3 == 0 then
		self:addShield(u, Tuning.BOSS_SHIELD, u.id, events)
	end
	return events, true
end

-- True when a player hero is waiting for the player to pick (manual mode).
function BattleEngine.needsChoice(self: Battle, autoOn: boolean): boolean
	local u = self.current
	return u ~= nil and u.alive and u.side == "P" and not autoOn and #self:readyAbilities(u) > 0
end

-- choice: ability index, 0 for a basic attack, or nil for the auto rule
-- (first ready ability, otherwise a basic attack). Invalid choices fall back to auto.
function BattleEngine.resolveAction(self: Battle, choice: number?): { Event }
	local u = self.current
	local events: { Event } = {}
	if not u or not u.alive then
		return events
	end
	local ready = self:readyAbilities(u)
	local pick = choice
	if pick ~= 0 and not (pick and table.find(ready, pick)) then
		pick = ready[1] or 0
	end
	if pick and pick > 0 then
		self:useAbility(u, pick, events)
	else
		local target = self:pickTarget(other(u.side))
		if target then
			table.insert(events, { type = "attack", source = u.id, target = target.id })
			self:hit(u, target, u.atk, false, events)
			if u.def.passive.id == "RegenOnAttack" then
				local ally = weakest(self:aliveOn(u.side))
				if ally then
					self:addRegen(ally, u.id, events)
				end
			end
		end
	end
	return events
end

-- Checks for a winner after a turn. Returns "win", "lose" or nil.
function BattleEngine.endTurn(self: Battle): string?
	if #self:aliveOn("E") == 0 then
		self.result = "win"
	elseif #self:aliveOn("P") == 0 then
		self.result = "lose"
	elseif self.round > Tuning.SAFETY_ROUND_LIMIT then
		self.result = "lose"
	end
	return self.result
end

-- Plain table the server sends to the client.
function BattleEngine.snapshot(self: Battle): { [string]: any }
	local units = {}
	for _, u in self.units do
		local burnTotal = totalBurn(u)
		table.insert(units, {
			id = u.id,
			defId = u.def.id,
			name = u.name,
			side = u.side,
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
			marked = u.marked,
			taunt = u.taunt,
			cooldowns = table.clone(u.cooldowns),
			alive = u.alive,
			rowBuffActive = u.rowBuffActive,
		})
	end
	return {
		units = units,
		turn = self.turn,
		round = self.round,
		roundLimit = Tuning.SAFETY_ROUND_LIMIT,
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
