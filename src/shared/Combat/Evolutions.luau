--!strict
-- Hero evolution: a hero at 5 stars can evolve once and picks one upgrade from the list for its role
-- (HeroData class). Swapping to another option is free, and evolutions work in every mode, Echo Duels included.
-- Options and numbers approved by Earl on 2026-12-25 (doc "Riftfall role-based evolution"); they replaced
-- the two paths (A and B) every hero had of its own.
--
-- BattleEngine calls the hooks below at a few points, so most of what an evolution does in a fight lives here.
-- The battle is passed in as `b` (BattleEngine cannot be required from here: it requires this module).

local Effects = require(script.Parent.Effects)
local HeroData = require(script.Parent.HeroData)

type UnitDef = HeroData.UnitDef

export type Path = {
	id: string, -- "<HeroId>.<key>", for example "Guard.Tough"
	hero: string,
	key: string, -- the option, saved on the hero as `evo`
	name: string,
	text: string,
}

local Evolutions = {}

-- Every number, kept together so balance passes only touch this table.
local T = {
	POWER = 0.2, -- DPS: extra attack
	DOT = 0.35, -- DPS whose attacks already Burn or Poison: extra damage of both
	HEALTH = 0.15, -- Tank: extra max health
	TOUGH = 0.12, -- Tank: damage ignored
	REDUCTION_CAP = 0.4, -- Tank: most damage ignored in total, with Guard's own passive (Shields not counted)
	BODYGUARD_SELF = 0.08, -- Tank: damage a Bodyguard ignores
	BODYGUARD_SHARE = 0.3, -- Tank: share of a hit on an ally that goes to the Bodyguard
	BODYGUARD_TAKEN = 0.5, -- Tank: how much of that share really hurts
	EFFECTS = 0.35, -- Support: how much stronger Rally, Shield, Mark and copied Burn and Poison are
	QUICK = 1, -- Support: turns off every cooldown
	SECOND_TARGET = 0.6, -- Support: attack share of the hit on a second enemy
	SECOND_HOOK = 0.25, -- Ice Fisher: share of Ice Hook's damage on the second enemy
	HEALS = 0.35, -- Healer: extra healing
	OVERFLOW = 0.15, -- Healer: most Shield from healing past full health, as a share of max health
}
Evolutions.Tuning = T

-- Heroes for whom the normal number was too small to notice.
local OWN_NUMBER: { [string]: number } = {
	["IceFisher.Effects"] = 1,
	["Bellringer.Effects"] = 1,
	["Puppeteer.Effects"] = 0.7,
	["Herbalist.Heals"] = 1,
}

-- DPS whose attacks already Burn or Poison: Damage over time makes those stronger. The others get a Poison.
local OWN_DOT: { [string]: boolean } = { Stoker = true, Tracker = true, Pyre = true, Alchemist = true }

local function percent(share: number): string
	return string.format("%.0f%%", share * 100)
end

local SECOND_ENEMY = `My attacks also hit a second enemy for {percent(T.SECOND_TARGET)} of my attack.`
local EXTRA_TEXT: { [string]: string } = {
	Brewer = "My attacks also Rally a second ally: the one with the next highest attack.",
	Drummer = "My starting Rally also reaches the back-row ally with the highest attack.",
	IceFisher = `Ice Hook also hits a nearby enemy for {percent(T.SECOND_HOOK)} of its damage and Chills it.`,
	Puppeteer = "My attacks copy debuffs to two enemies.",
	Bellringer = "I clear debuffs from two allies each turn. " .. SECOND_ENEMY,
}
-- What Effects makes stronger, for heroes who don't give Rally, Shield or both.
local EFFECTS_TEXT: { [string]: string } = {
	Brewer = "The Rally I give is",
	Drummer = "The Rally I give is",
	Bellringer = "The Rally I give is",
	Conductor = "The Rally I give is",
	IceFisher = "Marks I leave are",
	Puppeteer = "Burn and Poison I copy are",
	Timekeeper = "Shields I give are",
	SnowglobeKeeper = "Shields I give are",
}

type Option = { key: string, name: string, text: (def: UnitDef, number: number) -> string, number: number?, needsAbility: boolean? }

-- The options of each role, in the order the choice screen shows them.
local ROLES: { [string]: { Option } } = {
	DPS = {
		{ key = "Power", name = "Power", number = T.POWER, text = function(_, n)
			return `+{percent(n)} attack.`
		end },
		{ key = "Dot", name = "Damage over time", number = T.DOT, text = function(def, n)
			return if OWN_DOT[def.id]
				then `My Burn and Poison deal {percent(n)} more damage.`
				else "Once per turn, my first hit also Poisons the enemy."
		end },
	},
	Tank = {
		{ key = "Health", name = "Health", number = T.HEALTH, text = function(_, n)
			return `+{percent(n)} max health.`
		end },
		{ key = "Tough", name = "Tough", number = T.TOUGH, text = function(_, n)
			return `I take {percent(n)} less damage.`
		end },
		{ key = "Bodyguard", name = "Bodyguard", number = T.BODYGUARD_SELF, text = function(_, n)
			return `I take {percent(n)} less damage. I also take {percent(T.BODYGUARD_SHARE)} of every hit on an ally, at half damage. Two Bodyguards don't share a hit.`
		end },
	},
	Support = {
		{ key = "Effects", name = "Stronger effects", number = T.EFFECTS, text = function(def, n)
			return `{EFFECTS_TEXT[def.id] or "Rally, Shield and Mark I give are"} {if n == 1 then "twice as strong" else `{percent(n)} stronger`}.`
		end },
		{ key = "Quick", name = "Quick", number = T.QUICK, needsAbility = true, text = function(_, n)
			return `My ability cooldowns are {n} turn shorter.`
		end },
		{ key = "Extra", name = "Extra target", text = function(def)
			return EXTRA_TEXT[def.id] or SECOND_ENEMY
		end },
	},
	Healer = {
		{ key = "Heals", name = "Strong heals", number = T.HEALS, text = function(_, n)
			return `All my healing is {if n == 1 then "twice as strong" else `{percent(n)} stronger`}, Regen included.`
		end },
		{ key = "Overflow", name = "Overflow", number = T.OVERFLOW, text = function(def, n)
			local own = if def.passive.id == "OverhealToShield" then ", on top of what my passive gives" else ""
			return `My healing past full health becomes a Shield, up to {percent(n)} of max health{own}.`
		end },
	},
}

-- Every option by id ("Guard.Tough"), and the options of each hero in order.
Evolutions.Paths = {} :: { [string]: Path }
Evolutions.ByHero = {} :: { [string]: { Path } }
local numbers: { [string]: number } = {}
for heroId, def in HeroData do
	local list: { Path } = {}
	for _, option in ROLES[def.class or ""] or {} do
		if not option.needsAbility or #def.abilities > 0 then
			local id = heroId .. "." .. option.key
			local number = OWN_NUMBER[id] or option.number or 0
			local path = { id = id, hero = heroId, key = option.key, name = option.name, text = option.text(def, number) }
			numbers[id] = number
			Evolutions.Paths[id] = path
			table.insert(list, path)
		end
	end
	Evolutions.ByHero[heroId] = list
end

-- The option id for a hero and a key, or nil if that hero has no such option (the old "A" and "B" included).
function Evolutions.pathId(heroId: string, key: any): string?
	if type(key) ~= "string" then
		return nil
	end
	local id = heroId .. "." .. key
	return if Evolutions.Paths[id] then id else nil
end

-- An effect the option lets a hero give that they may not give otherwise ("Poison" or "Shield"), for the Codex hints.
function Evolutions.newEffect(heroId: string, key: any): string?
	if not Evolutions.pathId(heroId, key) then
		return nil
	elseif key == "Dot" and not OWN_DOT[heroId] then
		return "Poison"
	end
	return if key == "Overflow" then "Shield" else nil
end

-- A copy of the hero's def with the option applied: its health, attack and cooldowns, and its text on the
-- passive. Copies are cached, so units share them.
local cache: { [string]: UnitDef } = {}
function Evolutions.def(def: UnitDef, pathId: string?): UnitDef
	local path = if pathId then Evolutions.Paths[pathId] else nil
	if not path or path.hero ~= def.id then
		return def
	end
	local cached = cache[path.id]
	if cached then
		return cached
	end
	local copy = table.clone(def) :: any
	copy.passive = table.clone(def.passive)
	copy.passive.evolvedText = string.format(" Evolved, %s: %s", path.name, path.text)
	copy.passive.text = def.passive.text .. copy.passive.evolvedText
	local number = numbers[path.id]
	if path.key == "Power" then
		copy.atk = math.floor(def.atk * (1 + number))
	elseif path.key == "Health" then
		copy.hp = math.floor(def.hp * (1 + number))
	elseif path.key == "Quick" then
		copy.abilities = {}
		for i, ability in def.abilities do
			local quick = table.clone(ability)
			quick.cooldown = math.max(1, ability.cooldown - number)
			copy.abilities[i] = quick
		end
	end
	copy.evo = path.id
	cache[path.id] = copy
	return copy
end

-- Hooks ------------------------------------------------------------------------

-- This option's number if the unit evolved into it, else nil.
local function numberOf(u: any, key: string): number?
	if not u or not u.evo then
		return nil
	end
	return if u.evo == u.def.id .. "." .. key then numbers[u.evo] else nil
end

-- How many more targets this unit's effects reach.
function Evolutions.extraTargets(u: any): number
	return if numberOf(u, "Extra") then 1 else 0
end

-- Another unit near `target`: the closest slot in its row, else any other one.
local function nextTo(b: any, target: any): any?
	local best, bestGap = nil, math.huge
	for _, u in b:hittable(target.side) do
		if u ~= target then
			local gap = if u.row == target.row then math.abs(u.slot - target.slot) else 10 + u.slot
			if gap < bestGap then
				best, bestGap = u, gap
			end
		end
	end
	return best
end

-- Share of a hit the target ignores. base: Guard's passive share (0 for everyone else).
function Evolutions.damageReduction(target: any, base: number): number
	local more = numberOf(target, "Tough") or numberOf(target, "Bodyguard")
	if not more then
		return base
	end
	return math.max(base, math.min(T.REDUCTION_CAP, 1 - (1 - base) * (1 - more)))
end

-- Bodyguard: who takes a share of a hit on this ally, how much is taken off the hit, and how much of it hurts.
function Evolutions.bodyguard(b: any, target: any, amount: number, kind: string): (any?, number, number)
	if kind == "attack" or kind == "ability" then
		for _, ally in b:hittable(target.side) do
			if ally ~= target and numberOf(ally, "Bodyguard") then
				local share = math.floor(amount * T.BODYGUARD_SHARE)
				return ally, share, math.floor(share * T.BODYGUARD_TAKEN)
			end
		end
	end
	return nil, 0, 0
end

-- How much stronger an effect is because of who gives it, on top of `power` (its strength from stars).
-- Rally, Mark and Regen add to a normal share (Effects.POWER_BASE); Burn, Poison and Copy multiply damage.
function Evolutions.power(source: any, effect: string, power: number): number
	local more = numberOf(source, "Effects")
	if effect == "Burn" or effect == "Poison" then
		more = if OWN_DOT[source and source.def.id or ""] then numberOf(source, "Dot") else nil
	end
	if not more then
		return power
	end
	return power + ((Effects.POWER_BASE[effect] or 1) + power) * more
end

function Evolutions.shieldMult(source: any): number
	return 1 + (numberOf(source, "Effects") or 0)
end

function Evolutions.healMult(source: any): number
	return 1 + (numberOf(source, "Heals") or 0)
end

-- Overflow: the biggest Shield this healer's extra healing can make, as a share of max health (0 = none).
function Evolutions.overflow(source: any): number
	local share = numberOf(source, "Overflow")
	if not share then
		return 0
	end
	local passive = source.def.passive
	return share + (if passive.id == "OverhealToShield" then passive.value or 0 else 0)
end

-- After a hit that left its target standing: Damage over time's Poison, once per turn.
function Evolutions.afterHit(b: any, attacker: any, target: any, events: { any })
	if numberOf(attacker, "Dot") and not OWN_DOT[attacker.def.id] and attacker.side ~= target.side and attacker.evoState.poisonTurn ~= b.turn then
		attacker.evoState.poisonTurn = b.turn
		b:addPoison(target, attacker, events)
	end
end

-- After a whole basic attack: Extra target for Supports whose other effects already reach the whole team.
function Evolutions.afterAttack(b: any, u: any, target: any, events: { any })
	if numberOf(u, "Extra") and (EXTRA_TEXT[u.def.id] == nil or u.def.id == "Bellringer") then
		local near = nextTo(b, target)
		if near then
			b:hit(u, near, u.atk * T.SECOND_TARGET, false, events)
		end
	end
end

-- After Ice Fisher's Ice Hook: the second enemy. power: the damage of the first hit.
function Evolutions.afterHook(b: any, u: any, target: any, power: number, events: { any })
	local near = if u.def.id == "IceFisher" and numberOf(u, "Extra") then nextTo(b, target) else nil
	if near then
		b:hit(u, near, power * T.SECOND_HOOK, true, events)
		b:addChill(near, u, events)
	end
end

return Evolutions
