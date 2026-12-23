--!strict
-- Adds up what each unit did in a fight, from the events BattleEngine already reports.
-- It only reads the battle, so it can never change how a fight plays out.
--
-- Use: local stats = BattleStats.new(battle), then stats:record(events) after every startTurn
-- and resolveAction, then stats:summary().

local BattleEngine = require(script.Parent.BattleEngine)
local Evolutions = require(script.Parent.Evolutions)

export type UnitStats = {
	id: string,
	defId: string,
	name: string,
	side: string, -- "P" (player) or "E" (enemy)
	owner: number, -- which player controls it in Duo Tower: 1 or 2
	turns: number, -- turns started, including ones lost to being frozen
	damage: number, -- health taken from the other side; overkill does not count
	damageByKind: { [string]: number }, -- the same damage split into attack, ability, burn, poison and thorns
	absorbed: number, -- damage the other side's Shields took from this unit
	taken: number, -- own health lost, from any source
	blocked: number, -- damage own Shields took, plus what Guard's passive took off
	healing: number, -- health restored; healing past full does not count
	healedSelf: number, -- the part of healing that went to the unit itself
	shielding: number, -- Shield added beyond what the target already had
	defeats: number, -- enemies defeated, including by Burn and Poison
	rescues: number, -- allies saved from defeat
	effects: number, -- Burn, Poison, Mark, Chill, freeze, Rally, Regen and cleanses given
	combos: number, -- hits that got a combo bonus
	alive: boolean,
	hp: number,
	maxHp: number,
}

-- Events that count as giving an effect to a unit.
local EFFECTS = {
	burnApplied = true,
	poisonApplied = true,
	marked = true,
	chillApplied = true,
	frozen = true,
	rallyGain = true,
	regenGain = true,
	cleanse = true,
}

local BattleStats = {}
BattleStats.__index = BattleStats

export type BattleStats = typeof(setmetatable(
	{} :: {
		battle: BattleEngine.Battle,
		rows: { UnitStats },
		byId: { [string]: UnitStats },
		hp: { [string]: number }, -- health and Shield as of the last event read
		shield: { [string]: number },
	},
	BattleStats
))

function BattleStats.new(battle: BattleEngine.Battle): BattleStats
	local self = setmetatable({
		battle = battle,
		rows = {},
		byId = {},
		hp = {},
		shield = {},
	}, BattleStats)
	self:addRows()
	self:sync()
	return self
end

-- Adds a row for every unit that does not have one yet.
function BattleStats.addRows(self: BattleStats)
	for _, u in self.battle.units do
		if not self.byId[u.id] then
			local row: UnitStats = {
				id = u.id,
				defId = u.def.id,
				name = u.name,
				side = u.side,
				owner = u.owner,
				turns = 0,
				damage = 0,
				damageByKind = {},
				absorbed = 0,
				taken = 0,
				blocked = 0,
				healing = 0,
				healedSelf = 0,
				shielding = 0,
				defeats = 0,
				rescues = 0,
				effects = 0,
				combos = 0,
				alive = true,
				hp = u.maxHp,
				maxHp = u.maxHp,
			}
			self.byId[u.id] = row
			table.insert(self.rows, row)
			-- A hero who joins partway arrives with full health and no Shield.
			self.hp[u.id] = u.maxHp
			self.shield[u.id] = 0
		end
	end
end

-- Copies health and Shields from the battle.
function BattleStats.sync(self: BattleStats)
	for _, u in self.battle.units do
		local row = self.byId[u.id]
		row.alive = u.alive
		row.hp = u.hp
		self.hp[u.id] = u.hp
		self.shield[u.id] = u.shield
	end
end

-- Reads one batch of events, as returned by startTurn or resolveAction.
function BattleStats.record(self: BattleStats, events: { BattleEngine.Event })
	self:addRows() -- before reading, because a hero who just joined may already have acted
	local byId, hp, shield = self.byId, self.hp, self.shield
	local caster: UnitStats? = nil -- who used an ability in this batch
	local lastHit: { [string]: UnitStats? } = {} -- who hurt each unit last

	for _, event in events do
		local kind = event.type
		local source: UnitStats? = byId[event.source]
		local target: UnitStats? = byId[event.target]

		if kind == "turn" then
			byId[event.unit].turns += 1
		elseif kind == "ability" then
			caster = source
		elseif kind == "damage" and target then
			-- Pull Strings makes one enemy hit another, so that damage belongs to whoever used it.
			-- Damage from the target's own side with no such ability counts as taken, but for nobody.
			local by = source
			if by and by.side == target.side then
				by = if caster and caster.side ~= target.side then caster else nil
			end
			local lost = math.min(event.amount, hp[target.id])
			hp[target.id] -= lost
			shield[target.id] -= event.absorbed
			target.taken += lost
			target.blocked += event.absorbed + event.ignored
			if by then
				by.damage += lost
				by.damageByKind[event.kind] = (by.damageByKind[event.kind] or 0) + lost
				by.absorbed += event.absorbed
			end
			lastHit[target.id] = by
		elseif kind == "defeat" and target then
			shield[target.id] = 0
			local by = lastHit[target.id]
			if by then
				by.defeats += 1
			end
		elseif kind == "rescue" and source and target then
			-- The event does not carry the new health, so work it out the way the engine does. A unit that
			-- rescues itself is Pyre's Phoenix Flame (an evolution, not her passive: before, her health was
			-- tracked as 1 here); anyone else was saved by Timekeeper's passive.
			local value = if source == target then Evolutions.Tuning.PHOENIX_HEALTH else self.battle.byId[source.id].def.passive.value or 0
			hp[target.id] = math.max(1, math.floor(target.maxHp * value))
			source.rescues += 1
		elseif kind == "heal" and target then
			hp[target.id] += event.amount
			if source then
				source.healing += event.amount
				if source == target then
					source.healedSelf += event.amount
				end
			end
		elseif kind == "shieldGain" and target then
			-- The event carries the new total, not how much was added.
			if source then
				source.shielding += math.max(0, event.amount - shield[target.id])
			end
			shield[target.id] = event.amount
		elseif kind == "combo" and source then
			source.combos += 1
		elseif EFFECTS[kind] and source then
			source.effects += 1
		end
	end
	self:sync()
end

-- Plain table, safe to send to the client. Heroes first, in team order, then enemies.
function BattleStats.summary(self: BattleStats): { UnitStats }
	local out = {}
	for _, side in { "P", "E" } do
		for _, row in self.rows do
			if row.side == side then
				local copy = table.clone(row)
				copy.damageByKind = table.clone(row.damageByKind)
				table.insert(out, copy)
			end
		end
	end
	return out
end

return BattleStats
