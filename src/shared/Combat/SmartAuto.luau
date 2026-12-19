--!strict
-- Smart Auto: how Auto picks a move for the player's heroes (approved by Earl 2026-12-17:
-- "use 2 and 4" = score every choice, with the weights tuned by large simulated sweeps).
--
-- For each choice the hero has right now (a basic attack or any ready ability), Smart Auto tries it
-- on a private copy of the battle, measures what it did (damage, kills, healing, Shields, effects,
-- turns stolen or gained, combos) and gives it a score. The best score wins. Nothing is random, so the
-- same fight still plays the same way. Because it measures results instead of reading ability names,
-- new heroes and evolution abilities are scored without extra code.
--
-- It plays for the player's side only, plus both sides of an Echo Duel. Enemies keep the old rule
-- (first ready ability), so PvE difficulty only changes through the player playing better.
-- The weights live in WEIGHTS and are tuned by tests/lune/smart_auto_tune.luau.
--
-- Some abilities are worth more than they measure right away (Taunt, traps, skipped turns). Each ability has
-- one plain condition in AutoUse.luau; when it holds, the ability gets AutoUse.BONUS on top of its score, so
-- Auto uses it. When no condition holds, the picks are exactly the measured ones.

local AutoUse = require(script.Parent.AutoUse)

local SmartAuto = {}

-- Retuned 2026-12-18 after Gabr's rework (PRs 100/101) and hero evolution (PR 93): 400 mirror teams, every hero
-- on a random evolution path. Smart vs old Auto 69.2% (other teams 67.4%; side bias 47%).
-- Each weight multiplies one measured result. Positive = good for the hero's side.
SmartAuto.WEIGHTS = {
	damage = 1.0, -- enemy health removed, as a share of the enemy team's total max health
	kill = 0.6, -- defeated enemies, weighted by their share of the enemy team's attack
	heal = 2.4, -- ally health restored, as a share of the team's total max health
	shield = 1.6, -- Shield added to allies, weighted toward hurt allies
	allyLoss = 0, -- health our side lost during the move (Thorns, strike-backs); tuned to 0, counting it made picks worse
	dots = 2.0, -- Burn and Poison damage still to come on enemies
	debuff = 0.02, -- new bad effects on enemies (Mark, Chill, Burn, Poison), per effect
	buff = 0.01, -- new good effects on allies (Rally, Regen), per effect
	control = 0, -- enemy turns stopped (frozen or trapped), weighted by their share of attack
	tempo = 0.16, -- extra turns gained for our side
	cooldowns = 0.01, -- ally ability turns given back (Rewind and similar)
	combo = 0.0075, -- combo events (bonus-damage combos) set off by the move
	cost = 0.004, -- per turn of cooldown the move uses, subtracted (saves big abilities for later)
}

-- Who Smart Auto plays for.
function SmartAuto.appliesTo(battle: any, unit: any): boolean
	if battle.smartAuto == false then
		return false
	end
	return unit.side == "P" or battle.pvp ~= nil
end

-- A private copy of the battle. Hero and enemy definitions are shared, not copied.
local SHARED_KEYS = { def = true } :: { [string]: boolean }
local function copy(value: any, memo: { [any]: any }): any
	if type(value) ~= "table" then
		return value
	end
	local done = memo[value]
	if done then
		return done
	end
	local out = {}
	memo[value] = out
	for k, v in value do
		if type(k) == "string" and SHARED_KEYS[k] then
			out[k] = v
		else
			out[copy(k, memo)] = copy(v, memo)
		end
	end
	local mt = getmetatable(value)
	if mt then
		setmetatable(out, mt)
	end
	return out
end

local function clone(battle: any): any
	local memo = {}
	-- Ability definitions remembered for Encore are shared data, not battle state.
	for _, ability in battle.lastAbility do
		memo[ability] = ability
	end
	local sim = copy(battle, memo)
	sim.smartAuto = false -- the copy never asks Smart Auto again
	return sim
end

local function bad(u: any): number
	return (if #u.burns > 0 then 1 else 0)
		+ (if #u.poisons > 0 then 1 else 0)
		+ (if u.marked then 1 else 0)
		+ (if u.chill > 0 then 1 else 0)
end

local function dotTotal(u: any): number
	local total = 0
	for _, b in u.burns do
		total += b.dmg * b.ticks
	end
	for _, p in u.poisons do
		total += p.dmg * p.ticks
	end
	return total
end

local function stopped(u: any): boolean
	return u.frozen or (u.trapped or 0) > 0
end

-- Does an enemy have this effect (AutoUse.EFFECTS)?
local function hasEffect(u: any, effect: string): boolean
	if effect == "Burn" then
		return #u.burns > 0
	elseif effect == "Poison" then
		return #u.poisons > 0
	elseif effect == "Mark" then
		return u.marked == true
	elseif effect == "Chill" then
		return u.chill > 0
	elseif effect == "Shield" then
		return u.shield > 0
	elseif effect == "Rally" then
		return u.rally > 0
	elseif effect == "Regen" then
		return u.regen ~= nil
	elseif effect == "debuff" then
		return bad(u) > 0
	elseif effect == "buff" then
		return u.shield > 0 or u.rally > 0 or u.regen ~= nil
	end
	return false
end

-- True when the ability's AutoUse condition holds right now for this unit. "scored" (and a missing entry) is never true.
function SmartAuto.conditionMet(battle: any, unit: any, abilityId: string): boolean
	local c = AutoUse.Abilities[abilityId]
	if not c or c.when == "scored" then
		return false
	end
	local foeSide = if unit.side == "P" then "E" else "P"
	local foes = battle:aliveOn(foeSide)
	if c.when == "allyLow" then
		for _, ally in battle:aliveOn(unit.side) do
			if ally ~= unit and (c.row == nil or ally.row == c.row) and ally.hp / ally.maxHp < (c.below or 0) then
				return true
			end
		end
		return false
	elseif c.when == "enemyCount" then
		return #foes >= (c.atLeast or 1)
	elseif c.when == "enemiesWith" then
		local n = 0
		for _, foe in foes do
			if hasEffect(foe, c.effect or "") then
				n += 1
			end
		end
		return n >= (c.atLeast or 1)
	elseif c.when == "enemyActsNext" then
		if #foes < (c.atLeast or 1) then
			return false
		end
		-- The strongest enemy that can still be stopped (the one traps and skips pick).
		local strongest: any = nil
		for _, foe in battle:hittable(foeSide) do
			if not stopped(foe) and (not strongest or foe.atk > strongest.atk) then
				strongest = foe
			end
		end
		if not strongest then
			return false
		end
		-- Does it get a turn before mine comes round again?
		for _, id in battle:upcoming(#battle.units * 2 + 2) do
			if id == unit.id then
				return false
			elseif id == strongest.id then
				return true
			end
		end
		return false
	end
	return false
end

-- Measures what one move did, from the mover's side.
function SmartAuto.measure(before: any, after: any, side: string, events: { any }): { [string]: number }
	local f = {
		damage = 0, kill = 0, heal = 0, shield = 0, allyLoss = 0, dots = 0,
		debuff = 0, buff = 0, control = 0, tempo = 0, cooldowns = 0, combo = 0,
	}
	local foeMax, foeAtk, allyMax = 0, 0, 0
	for _, u in before.units do
		if u.alive then
			if u.side == side then
				allyMax += u.maxHp
			else
				foeMax += u.maxHp
				foeAtk += u.atk
			end
		end
	end
	foeMax = math.max(foeMax, 1)
	foeAtk = math.max(foeAtk, 1)
	allyMax = math.max(allyMax, 1)
	for i, u in before.units do
		local v = after.units[i]
		if u.alive and v then
			if u.side == side then
				local gained = v.hp - u.hp
				if gained > 0 then
					f.heal += gained / allyMax
				else
					f.allyLoss += -gained / allyMax
				end
				local addedShield = math.max(0, v.shield - u.shield)
				f.shield += addedShield * (1.25 - u.hp / u.maxHp) / allyMax
				f.buff += (if v.rally > u.rally then 1 else 0) + (if v.regen and not u.regen then 1 else 0)
				for k, left in u.cooldowns do
					f.cooldowns += math.max(0, left - (v.cooldowns[k] or left))
				end
			else
				f.damage += (u.hp - v.hp) / foeMax
				if not v.alive then
					f.kill += u.atk / foeAtk
				end
				f.dots += math.max(0, dotTotal(v) - dotTotal(u)) / foeMax
				f.debuff += math.max(0, bad(v) - bad(u))
				if v.alive and stopped(v) and not stopped(u) then
					f.control += u.atk / foeAtk
				end
			end
		end
	end
	-- Extra turns: our units moved into the queue by the move.
	local function ours(b: any): number
		local n = 0
		for _, id in b.queue do
			local q = b.byId[id]
			if q and q.side == side then
				n += 1
			end
		end
		return n
	end
	f.tempo = math.max(0, ours(after) - ours(before))
	for _, e in events do
		-- Only "combo": Codex events are sent for side P only, and counting them would make Echo Duels unfair.
		if e.type == "combo" then
			f.combo += 1
		end
	end
	return f
end

function SmartAuto.score(f: { [string]: number }, cooldown: number, weights: { [string]: number }?): number
	local w = weights or SmartAuto.WEIGHTS
	local s = 0
	for key, value in f do
		local wk = w[key] or 0
		if key == "allyLoss" then
			s -= wk * value
		else
			s += wk * value
		end
	end
	return s - (w.cost or 0) * cooldown
end

-- The move Smart Auto picks for the hero whose turn it is: an ability index, or 0 for a basic attack.
-- Returns nil when there is nothing to choose (no ready ability), so the old rule applies.
-- plain = true skips the AutoUse conditions (measured scores only), for tests and tuning.
function SmartAuto.choose(battle: any, weights: { [string]: number }?, plain: boolean?): number?
	local u = battle.current
	if not u or not u.alive then
		return nil
	end
	local ready = battle:readyAbilities(u)
	if #ready == 0 then
		return nil
	end
	local best, bestScore = 0, -math.huge
	local options = { 0 }
	for _, i in ready do
		table.insert(options, i)
	end
	for _, option in options do
		local sim = clone(battle)
		local ok, events = pcall(sim.resolveAction, sim, option)
		if ok then
			local cooldown = if option > 0 then (u.def.abilities[option].cooldown or 0) else 0
			local s = SmartAuto.score(SmartAuto.measure(battle, sim, u.side, events), cooldown, weights)
			if option > 0 and not plain and SmartAuto.conditionMet(battle, u, u.def.abilities[option].id) then
				s += AutoUse.BONUS -- its AutoUse condition holds, so use it
			end
			-- Ties keep the earlier option, so a basic attack wins only when it is truly as good.
			if s > bestScore + 1e-9 then
				best, bestScore = option, s
			end
		end
	end
	return best
end

return SmartAuto
