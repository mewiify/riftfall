--!strict
-- Hero evolution (Earl, 2026-12-17): a hero at 5 stars can evolve once and picks one of two paths.
-- Commons and Rares get a passive upgrade; Epics and up get a new ability. Swapping paths is free,
-- and evolutions work in every mode, Echo Duels included.
-- Paths are drafts built on today's kits (doc "Riftfall hero evolution drafts"); numbers are
-- placeholders and will be redone once Gabr's passive rework lands.
--
-- BattleEngine calls the hooks below at a few points. Everything an evolution does in a fight lives
-- here, so the engine itself only changes by small hook calls. The battle is passed in as `b`
-- (BattleEngine cannot be required from here: it requires this module).

local Effects = require(script.Parent.Effects)
local HeroData = require(script.Parent.HeroData)

type UnitDef = HeroData.UnitDef
type Ability = HeroData.Ability

export type Path = {
	id: string, -- "<HeroId>.A" or "<HeroId>.B"
	hero: string,
	key: string, -- "A" or "B"
	name: string,
	text: string,
	kind: string, -- "passive" (upgrade), "ability" (new tappable ability) or "trigger" (fires by itself)
	ability: Ability?,
	passive: { [string]: any }?, -- values that replace the hero's passive values
}

local Evolutions = {}

-- Placeholder numbers, kept together so balance passes only touch this table.
local T = {
	BODYGUARD_SELF = 0.15, -- Guard A: damage he ignores
	BODYGUARD_BEHIND = 0.1, -- Guard A: damage the ally behind him ignores
	HOLD_LINE = 0.1, -- Guard B: damage he ignores
	HOLD_LINE_SHIELDED = 0.2, -- Guard B: damage he ignores while Shielded
	HUNTERS_EYE_MARK = 0.35, -- Tracker A: Mark bonus on enemies he Marked
	BLACK_ICE = 0.15, -- Skater A
	MORTAR = 0.4, -- Mason B
	CORNERSTONE = 0.15, -- Mason A
	SECOND_WIND_AT = 0.25, -- Brawler A
	SECOND_WIND_HEAL = 0.2,
	TUMBLE = 0.3, -- Acrobat B
	BIG_CATCH = 0.4, -- Ice Fisher A
	DEEP_FREEZE = 0.15, -- Ice Fisher B
	SECOND_BATCH = 0.1, -- Baker A
	TOLL = 0.3, -- Bellringer A
	SANCTUARY = 0.1, -- Bellringer B
	ENCORE_BEAT_EVERY = 3, -- Drummer B
	RALLY_RANKS_SHIELD = 0.2, -- Warden A
	BASTION_SHARE = 0.5, -- Warden B: share of a redirected hit Warden takes
	PHOENIX_HEALTH = 0.3, -- Pyre B
	LIGHTHOUSE = 0.12, -- Lamplighter A
	EMBER_GLOW = 0.25, -- Lamplighter B
	ELIXIR = 0.1, -- Alchemist B
	FORTISSIMO_TURNS = 3, -- Conductor A
	FORTISSIMO_SHIELD = 0.15,
	HOURGLASS = 2, -- Timekeeper B
	PERMAFROST = 2, -- Frost Knight B
	RIPOSTE_TURNS = 2, -- Duelist A
	RIPOSTE_VALUE = 1,
}
Evolutions.Tuning = T

local function passive(hero: string, key: string, name: string, text: string, values: { [string]: any }?): Path
	return { id = hero .. "." .. key, hero = hero, key = key, name = name, text = text, kind = "passive", passive = values }
end

local function ability(hero: string, key: string, name: string, cooldown: number, value: number?, text: string): Path
	local id = "Evo" .. string.gsub(name, "[^%w]", "")
	return {
		id = hero .. "." .. key,
		hero = hero,
		key = key,
		name = name,
		text = text,
		kind = "ability",
		ability = { id = id, name = name, cooldown = cooldown, value = value, text = text },
	}
end

local LIST: { Path } = {
	-- Common
	passive("Guard", "A", "Bodyguard", "I take 15% less damage, and the ally behind me takes 10% less."),
	passive("Guard", "B", "Hold the Line", "I take 10% less damage, and 20% less while I have a Shield."),
	passive("Herbalist", "A", "Deep Roots", "My Regen lasts 1 turn longer and goes to the most hurt ally, never one at full health."),
	passive("Herbalist", "B", "Bitter Herbs", "My attacks also Poison the target."),
	passive("Stoker", "A", "Bellows", "My Burn lasts 1 turn longer."),
	passive("Stoker", "B", "Flashover", "When I hit a Burning enemy, an enemy next to it also starts Burning."),
	passive("Brewer", "A", "Double Shot", "My Rally goes to the two allies with the highest attack."),
	passive("Brewer", "B", "Strong Brew", "My Rally lasts 1 turn longer."),
	passive("Skater", "A", "Black Ice", "I deal 15% more damage to Chilled enemies."),
	passive("Skater", "B", "Snow Drift", "My Chill also hits the enemy behind my target."),
	passive("Drummer", "A", "Full Band", "My starting Rally reaches the whole team, for 2 turns.", { id = "RallyTeamAtStart", turns = 2 }),
	passive("Drummer", "B", "Encore Beat", "Every 3rd turn I give the front row Rally again."),
	passive("Falconer", "A", "Keen Talons", "My bonus against Marked enemies rises to 80%.", { value = 0.8 }),
	passive("Falconer", "B", "Spotter", "My Mark also lands on an enemy next to my target."),
	passive("Mason", "A", "Cornerstone", "I start every battle with a 15% Shield."),
	passive("Mason", "B", "Mortar", "While I have a Shield, my attacks also hit the enemy behind my target for 40% of my attack."),
	passive("Brawler", "A", "Second Wind", "Once per battle, when I drop below 25% health, I heal 20% of my max health."),
	passive("Brawler", "B", "Berserk", "My bonus damage now goes up to 150%.", { value = 1.5 }),
	-- Rare
	passive("Tracker", "A", "Hunter's Eye", "Enemies I Mark take 35% more damage instead of 25%."),
	passive("Tracker", "B", "Venom Darts", "My Poison lasts 1 turn longer."),
	passive("Acrobat", "A", "Encore Flip", "Ribbon Dance's cooldown drops by 1 whenever I defeat an enemy."),
	passive("Acrobat", "B", "Tumble", "The first hit I take each round deals 30% less damage."),
	passive("Beekeeper", "A", "Queen Bee", "Swarm's Poison lasts 1 turn longer."),
	passive("Beekeeper", "B", "Stinger", "My attacks also Poison the target."),
	passive("IceFisher", "A", "Big Catch", "Ice Hook deals 40% more damage to a Chilled enemy."),
	passive("IceFisher", "B", "Deep Freeze", "When I attack a Chilled enemy, it skips its next turn and takes 15% more damage until then. An enemy never skips two turns in a row."),
	passive("Baker", "A", "Second Batch", "Fresh Bread also gives a 10% Shield to anyone already at full health."),
	passive("Baker", "B", "Warm Oven", `My starting Regen lasts 5 turns instead of {HeroData.Baker.passive.turns}.`, { turns = 5 }),
	passive("Bellringer", "A", "Toll", "Each debuff I clear deals 30% of my attack to the enemy with the least health."),
	passive("Bellringer", "B", "Sanctuary", "An ally I cleanse also gets a 10% Shield."),
	passive("Lancer", "A", "Long Reach", "My back-row hit rises to 80% of my attack.", { value = 0.8 }),
	passive("Lancer", "B", "Impale", "My attacks Mark a front-row target."),
	-- Epic
	ability("Warden", "A", "Rally the Ranks", 4, T.RALLY_RANKS_SHIELD, "Give the front row a 20% Shield and Rally."),
	ability("Warden", "B", "Last Bastion", 5, nil, "Until my next turn, I take every hit aimed at my allies, at half damage."),
	ability("StormCaller", "A", "Overcharge", 4, 0.6, "Hit the enemy with the most debuffs for 60% of my attack for every debuff on it."),
	ability("StormCaller", "B", "Storm Front", 5, nil, "Mark and Chill every enemy."),
	ability("Duelist", "A", "Riposte Stance", 4, nil, "For my next 2 turns, I strike back for 100% of my attack."),
	ability("Duelist", "B", "Lunge", 3, 1.4, "Hit a back-row enemy for 140% of my attack."),
	ability("Puppeteer", "A", "Marionette", 5, nil, "The enemy with the highest attack skips its next turn."),
	ability("Puppeteer", "B", "Cut Strings", 4, nil, "Clear every buff (Shield, Rally, Regen) from the enemy with the most."),
	ability("Sniper", "A", "Ricochet", 4, 0.8, "Hit every Marked enemy for 80% of my attack."),
	ability("Sniper", "B", "Execution", 5, 2.5, "Hit the enemy with the least health for 250% of my attack. It can't be saved by a rescue."),
	ability("Lamplighter", "A", "Lighthouse", 4, T.LIGHTHOUSE, "Give the whole team a 12% Shield."),
	ability("Lamplighter", "B", "Ember Glow", 4, T.EMBER_GLOW, "Heal the weakest ally for 25% of their max health and give them Rally."),
	-- Legendary
	ability("Pyre", "A", "Wildfire", 4, nil, "Spread every Burn on the enemy with the most Burn to every other enemy."),
	{
		id = "Pyre.B",
		hero = "Pyre",
		key = "B",
		name = "Phoenix Flame",
		text = "Once per battle, when I would fall, I explode, Burning every enemy, and come back with 30% health.",
		kind = "trigger",
	},
	ability("Alchemist", "A", "Transmute", 5, nil, "Turn every Burn on every enemy into Poison of the same damage."),
	ability("Alchemist", "B", "Elixir", 4, T.ELIXIR, "Clear the team's debuffs and heal everyone 10% of their max health."),
	ability("FrostKnight", "A", "Avalanche", 4, 1, "Hit every front-row enemy for 100% of my attack and Chill them."),
	ability("FrostKnight", "B", "Permafrost", 5, nil, "Every Chilled enemy stays Chilled 2 more turns."),
	ability("Conductor", "A", "Fortissimo", 4, nil, "Give the other ally with the highest attack Rally for 3 turns and a 15% Shield."),
	ability("Conductor", "B", "Overture", 5, nil, "Every other ally's cooldowns drop by 1."),
	-- Mythic
	ability("Riftwalker", "A", "Convergence", 5, 0.2, `Hit every enemy for 20% of my attack for every debuff across the enemy team, up to {HeroData.Riftwalker.passive.cap} debuffs.`),
	ability("Riftwalker", "B", "Rift Anchor", 4, nil, "Burn, Poison, Chill and Mark one enemy."),
	ability("Timekeeper", "A", "Paradox", 5, nil, "Every other ally takes a turn right after mine."),
	ability("Timekeeper", "B", "Hourglass", 5, nil, "Every enemy's cooldowns go up by 2. Bosses are Chilled instead."),
	passive("SnowglobeKeeper", "A", "Glass Shelf", "Snowglobe globes the two allies with the least health."),
	passive("SnowglobeKeeper", "B", "Thaw", "An ally leaving my globe gets Rally."),
}

-- Every path by id ("Guard.A"), and the two paths of each hero.
Evolutions.Paths = {} :: { [string]: Path }
Evolutions.ByHero = {} :: { [string]: { Path } }
-- New ability id -> path, so the engine can tell an evolution ability apart.
Evolutions.Abilities = {} :: { [string]: Path }
for _, path in LIST do
	Evolutions.Paths[path.id] = path
	Evolutions.ByHero[path.hero] = Evolutions.ByHero[path.hero] or {}
	table.insert(Evolutions.ByHero[path.hero], path)
	if path.ability then
		Evolutions.Abilities[path.ability.id] = path
	end
end

-- The path id for a hero and a key, or nil if that hero has no such path.
function Evolutions.pathId(heroId: string, key: string?): string?
	if key ~= "A" and key ~= "B" then
		return nil
	end
	local id = heroId .. "." .. key
	return if Evolutions.Paths[id] then id else nil
end

-- A copy of the hero's def with the path applied: passive values replaced, the new ability added,
-- and the path named on the passive text. Copies are cached, so units share them.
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
	for key, value in path.passive or {} do
		copy.passive[key] = value
	end
	copy.passive.fixed = path.passive
	copy.passive.evolvedText = string.format(" Evolved, %s: %s", path.name, path.text)
	copy.passive.text = def.passive.text .. copy.passive.evolvedText
	copy.abilities = table.clone(def.abilities)
	if path.ability then
		table.insert(copy.abilities, path.ability)
	end
	copy.evo = path.id
	cache[path.id] = copy
	return copy
end

-- Helpers --------------------------------------------------------------------

local function other(side: string): string
	return if side == "P" then "E" else "P"
end

local function badEffects(u: any): number
	return (if #u.burns > 0 then 1 else 0)
		+ (if #u.poisons > 0 then 1 else 0)
		+ (if u.marked then 1 else 0)
		+ (if u.chill > 0 then 1 else 0)
		+ (if u.frozen then 1 else 0)
end

local function buffs(u: any): number
	return (if u.shield > 0 then 1 else 0) + (if u.rally > 0 then 1 else 0) + (if u.regen then 1 else 0)
end

local function isBoss(u: any): boolean
	local def = u.def :: any
	return def.boss == true or def.id == "Boss" or def.id == "ClockBoss"
end

local function weakest(list: { any }): any?
	local best = nil
	for _, u in list do
		if not best or (u.hp / u.maxHp) < (best.hp / best.maxHp) then
			best = u
		end
	end
	return best
end

local function leastHealth(list: { any }): any?
	local best = nil
	for _, u in list do
		if not best or u.hp < best.hp then
			best = u
		end
	end
	return best
end

local function highestAttack(list: { any }, except: any?): any?
	local best = nil
	for _, u in list do
		if u ~= except and (not best or u.atk > best.atk) then
			best = u
		end
	end
	return best
end

local function has(u: any, pathId: string): boolean
	return u ~= nil and u.evo == pathId
end

-- The unit standing behind `target`: same slot in the row behind it, else the first one there.
local function behind(b: any, target: any): any?
	if target.row == "Back" then
		return nil
	end
	local first = nil
	for _, u in b:hittable(target.side) do
		if u ~= target and u.row == "Back" then
			if u.slot == target.slot then
				return u
			end
			first = first or u
		end
	end
	return first
end

-- A unit next to `target` in its row (the next slot, else the one before), else any other one.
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

local function note(events: { any }, u: any, text: string)
	table.insert(events, { type = "passive", source = u.id, text = text })
end

-- Hooks ------------------------------------------------------------------------

-- Share of a hit the target ignores. base: Guard's passive share (0 for everyone else);
-- his paths change it, and Bodyguard and Tumble add to it.
function Evolutions.damageReduction(b: any, target: any, base: number, kind: string): number
	local ratio = base
	if base > 0 then
		if has(target, "Guard.A") then
			ratio = math.max(base, T.BODYGUARD_SELF) -- evolving never takes away what his stars gave
		elseif has(target, "Guard.B") then
			ratio = math.max(base, if target.shield > 0 then T.HOLD_LINE_SHIELDED else T.HOLD_LINE)
		end
	end
	if target.row == "Back" then
		for _, ally in b:aliveOn(target.side) do
			if has(ally, "Guard.A") and behind(b, ally) == target then
				ratio = math.max(ratio, T.BODYGUARD_BEHIND)
				break
			end
		end
	end
	if has(target, "Acrobat.B") and (kind == "attack" or kind == "ability") and target.evoState.tumbleRound ~= b.round then
		target.evoState.tumbleRound = b.round
		ratio = 1 - (1 - ratio) * (1 - T.TUMBLE)
	end
	return ratio
end

-- Warden's Last Bastion: hits aimed at an ally go to Warden at half damage while it is up.
function Evolutions.redirect(b: any, target: any, amount: number, kind: string): (any, number)
	if kind ~= "attack" and kind ~= "ability" then
		return target, amount
	end
	for _, ally in b:aliveOn(target.side) do
		if ally ~= target and (ally.evoState.bastionEnd or 0) > ally.turnsTaken and ally.trapped <= 0 then
			return ally, math.floor(amount * T.BASTION_SHARE)
		end
	end
	return target, amount
end

-- Pyre's Phoenix Flame: once per battle she comes back instead of falling. Returns true if saved.
function Evolutions.onLethal(b: any, target: any, events: { any }): boolean
	if has(target, "Pyre.B") and not target.evoState.phoenixUsed then
		target.evoState.phoenixUsed = true
		target.hp = math.max(1, math.floor(target.maxHp * T.PHOENIX_HEALTH))
		b:cleanse(target)
		note(events, target, target.name .. " rises from the flames!")
		table.insert(events, { type = "rescue", target = target.id, source = target.id })
		for _, foe in b:hittable(other(target.side)) do
			b:addBurn(foe, target, events, Effects.FLARE_BURN_TICKS)
		end
		return true
	end
	return false
end

-- After a unit took damage and is still standing (Brawler's Second Wind).
function Evolutions.afterDamaged(b: any, target: any, events: { any })
	if has(target, "Brawler.A") and not target.evoState.secondWind and target.hp < target.maxHp * T.SECOND_WIND_AT then
		target.evoState.secondWind = true
		note(events, target, target.name .. " gets a second wind!")
		b:heal(target, math.floor(target.maxHp * T.SECOND_WIND_HEAL), target.id, events)
	end
end

-- Extra turns on an effect, by who gave it. effect: "Burn", "Poison", "Regen" or "Rally".
function Evolutions.extraTicks(b: any, sourceId: string?, effect: string): number
	local source = if sourceId then b.byId[sourceId] else nil
	if not source or not source.evo then
		return 0
	end
	local evo = source.evo
	if effect == "Burn" and evo == "Stoker.A" then
		return 1
	elseif effect == "Poison" and (evo == "Tracker.B" or (evo == "Beekeeper.A" and b.usingAbility == "Swarm")) then
		return 1
	elseif effect == "Regen" and evo == "Herbalist.A" then
		return 1
	elseif effect == "Rally" and evo == "Brewer.B" then
		return 1
	end
	return 0
end

-- Mark bonus for this target (Tracker's Hunter's Eye raises it on enemies he Marked).
function Evolutions.markBonus(b: any, target: any): number
	local source = if target.markSource then b.byId[target.markSource] else nil
	if target.marked and has(source, "Tracker.A") then
		return math.max(T.HUNTERS_EYE_MARK, Effects.MARK_BONUS + target.markPower)
	end
	return Effects.MARK_BONUS + if target.marked then target.markPower else 0
end

-- Extra damage multiplier on one hit. counter: a strike back.
function Evolutions.hitMult(b: any, attacker: any, target: any, isAbility: boolean, counter: boolean?, events: { any }): number
	local mult = 1
	if has(attacker, "Skater.A") and target.chill > 0 then
		mult *= 1 + T.BLACK_ICE
	end
	if has(attacker, "IceFisher.A") and b.usingAbility == "IceHook" and target.chill > 0 then
		mult *= 1 + T.BIG_CATCH
		table.insert(events, { type = "combo", source = attacker.id, target = target.id, text = "Big Catch: extra damage" })
	end
	if target.frozen and target.evoState.deepFreeze == target.turnsTaken then
		mult *= 1 + T.DEEP_FREEZE
	end
	if counter and has(attacker, "Duelist.A") and (attacker.evoState.riposteEnd or 0) > attacker.turnsTaken then
		local value = attacker.def.passive.value or 0.5
		mult *= T.RIPOSTE_VALUE / value
	end
	return mult
end

-- A hit just defeated its target.
function Evolutions.onKill(b: any, attacker: any, target: any, events: { any })
	if target.side == attacker.side then
		return -- defeating an ally (Puppeteer's Pull Strings) earns nothing
	end
	if has(attacker, "Acrobat.A") then
		for i, a in attacker.def.abilities do
			if a.id == "RibbonDance" and attacker.cooldowns[i] > 0 then
				attacker.cooldowns[i] -= 1
			end
		end
	end
end

-- After a hit that left its target standing (passive extras that work on every hit).
function Evolutions.afterHit(b: any, attacker: any, target: any, isAbility: boolean, wasBurning: boolean, events: { any })
	if not attacker.evo or not target.alive then
		return
	end
	if has(attacker, "Stoker.B") and wasBurning then
		local near = nextTo(b, target)
		if near then
			b:addBurn(near, attacker, events)
		end
	elseif has(attacker, "Skater.B") then
		local back = behind(b, target)
		if back then
			b:addChill(back, attacker, events)
		end
	elseif has(attacker, "Falconer.B") then
		local near = nextTo(b, target)
		if near then
			b:addMark(near, attacker, events)
		end
	end
end

-- True when the path replaces what the hero's passive does after a basic attack.
function Evolutions.replacesAttackPassive(u: any): boolean
	return u.evo == "Herbalist.A" or u.evo == "Brewer.A"
end

-- After a whole basic attack. `struck` is who took the hit: the target, or a Last Bastion Warden.
function Evolutions.afterAttack(b: any, u: any, target: any, chilledBefore: boolean, events: { any }, struck: any)
	local evo = u.evo
	if not evo then
		return
	end
	if evo == "Herbalist.A" then
		local ally = weakest(b:aliveOn(u.side))
		if ally and ally.hp < ally.maxHp then
			b:addRegen(ally, u.id, events)
		end
	elseif evo == "Herbalist.B" or evo == "Beekeeper.B" then
		if struck.alive then
			b:addPoison(struck, u, events)
		end
	elseif evo == "Brewer.A" then
		local list = {}
		for _, ally in b:aliveOn(u.side) do
			if ally ~= u then
				table.insert(list, ally)
			end
		end
		table.sort(list, function(x: any, y: any)
			return x.atk > y.atk
		end)
		for i = 1, math.min(2, #list) do
			b:addRally(list[i], u.id, events)
		end
	elseif evo == "Mason.B" then
		if u.shield > 0 then
			local back = behind(b, target)
			if back then
				b:hit(u, back, u.atk * T.MORTAR, false, events)
			end
		end
	elseif evo == "Lancer.B" then
		if target.alive and target.row == "Front" then
			b:addMark(struck, u, events)
		end
	elseif evo == "IceFisher.B" then
		-- The Clock Boss cannot be frozen, or skipping turns would cancel its whole trick.
		if chilledBefore and struck.alive and not struck.frozen and not struck.skippedLast and struck.def.passive.id ~= "WindUp" then
			struck.frozen = true
			table.insert(events, { type = "frozen", target = struck.id, source = u.id })
		end
		if struck.alive and struck.frozen then
			-- Only this freeze counts: it ends on the enemy's next turn, when turnsTaken goes up.
			struck.evoState.deepFreeze = struck.turnsTaken
		end
	end
end

-- After a cleanse by `u` that removed `count` debuffs from `ally` (Bellringer's paths).
function Evolutions.onCleanse(b: any, u: any, ally: any, count: number, events: { any })
	if has(u, "Bellringer.A") then
		for _ = 1, count do
			local foes = b:hittable(other(u.side))
			if #foes == 0 then
				break
			end
			b:hit(u, (b:taunter(other(u.side)) or leastHealth(foes)) :: any, u.atk * T.TOLL, true, events) -- fixed rule, so fights stay repeatable
		end
	elseif has(u, "Bellringer.B") then
		b:addShield(ally, math.max(ally.shield, math.floor(ally.maxHp * T.SANCTUARY)), u.id, events)
	end
end

Evolutions.badEffects = badEffects

-- Start of the battle, once per unit.
function Evolutions.battleStart(b: any, u: any, events: { any })
	if has(u, "Mason.A") then
		b:addShield(u, math.floor(u.maxHp * T.CORNERSTONE), u.id, events)
	end
end

-- Start of a unit's own turn, after it is known that it acts.
function Evolutions.turnStart(b: any, u: any, events: { any })
	if has(u, "Drummer.B") and u.turnsTaken % T.ENCORE_BEAT_EVERY == 0 then
		for _, ally in b:aliveOn(u.side) do
			if ally.row == "Front" then
				b:addRally(ally, u.id, events)
			end
		end
	end
end

-- Before and after an ability (Baker's Second Batch needs who was at full health before the heal).
function Evolutions.beforeAbility(b: any, u: any, abilityId: string): any
	if has(u, "Baker.A") and abilityId == "FreshBread" then
		local full = {}
		for _, ally in b:aliveOn(u.side) do
			if ally.hp >= ally.maxHp then
				table.insert(full, ally)
			end
		end
		return full
	end
	return nil
end

function Evolutions.afterAbility(b: any, u: any, abilityId: string, context: any, events: { any })
	if has(u, "SnowglobeKeeper.A") and abilityId == "Snowglobe" then -- Glass Shelf: a second globe
		local ally = weakest(b:hittable(u.side))
		for _, a in u.def.abilities do
			if ally and a.id == "Snowglobe" then
				b:heal(ally, math.floor(ally.maxHp * (a.value or 0)), u.id, events)
				b:trap(ally, u, b.Tuning.GLOBE_TURNS, events)
			end
		end
	end
	if context and has(u, "Baker.A") and abilityId == "FreshBread" then
		for _, ally in context do
			b:addShield(ally, math.max(ally.shield, math.floor(ally.maxHp * T.SECOND_BATCH)), u.id, events)
		end
	end
end

-- Thaw: an ally leaving my globe gets Rally.
function Evolutions.onBreakOut(b: any, u: any, keeper: any?, events: { any })
	if has(keeper, "SnowglobeKeeper.B") and keeper.side == u.side then
		b:addRally(u, keeper.id, events)
	end
end

-- New abilities -----------------------------------------------------------------

-- True when an evolution ability would do nothing right now, so it is not offered.
function Evolutions.blocked(b: any, u: any, id: string): boolean
	local foes = b:hittable(other(u.side))
	if id == "EvoRicochet" then
		for _, foe in foes do
			if foe.marked then
				return false
			end
		end
		return true
	elseif id == "EvoWildfire" then
		if #foes < 2 then
			return true
		end
		for _, foe in foes do
			if #foe.burns > 0 then
				return false
			end
		end
		return true
	elseif id == "EvoTransmute" then
		for _, foe in foes do
			if #foe.burns > 0 then
				return false
			end
		end
		return true
	elseif id == "EvoPermafrost" then
		for _, foe in foes do
			if foe.chill > 0 then
				return false
			end
		end
		return true
	elseif id == "EvoOvercharge" then
		local taunting = b:taunter(other(u.side)) -- it would be pulled there: nothing to do if that one has no debuffs
		for _, foe in if taunting then { taunting } else foes do
			if badEffects(foe) > 0 then
				return false
			end
		end
		return true
	elseif id == "EvoCutStrings" then
		for _, foe in foes do
			if buffs(foe) > 0 then
				return false
			end
		end
		return true
	elseif id == "EvoElixir" then
		for _, ally in b:aliveOn(u.side) do
			if badEffects(ally) > 0 or ally.hp < ally.maxHp then
				return false
			end
		end
		return true
	elseif id == "EvoEmberGlow" then
		local ally = weakest(b:aliveOn(u.side))
		return ally == nil or ally.hp >= ally.maxHp
	elseif id == "EvoParadox" or id == "EvoFortissimo" then
		return #b:aliveOn(u.side) < 2
	elseif id == "EvoOverture" then
		for _, ally in b:aliveOn(u.side) do
			if ally ~= u then
				for _, left in ally.cooldowns do
					if left > 0 then
						return false
					end
				end
			end
		end
		return true
	elseif id == "EvoConvergence" then
		for _, foe in b:aliveOn(other(u.side)) do
			if badEffects(foe) > 0 then
				return false
			end
		end
		return true
	elseif id == "EvoRallytheRanks" then
		for _, ally in b:aliveOn(u.side) do
			if ally.row == "Front" then
				return false
			end
		end
		return true
	elseif id == "EvoLastBastion" then
		return #b:aliveOn(u.side) < 2
	elseif id == "EvoMarionette" then
		for _, foe in foes do
			if not foe.frozen and not foe.skippedLast and foe.def.passive.id ~= "WindUp" then
				return false
			end
		end
		return true
	end
	return #foes == 0
end

function Evolutions.runAbility(b: any, u: any, ability: Ability, events: { any })
	local id = ability.id
	local foeSide = other(u.side)
	local power = u.atk * (ability.value or 0)
	if id == "EvoRallytheRanks" then
		for _, ally in b:aliveOn(u.side) do
			if ally.row == "Front" then
				b:addShield(ally, math.max(ally.shield, math.floor(ally.maxHp * T.RALLY_RANKS_SHIELD)), u.id, events)
				b:addRally(ally, u.id, events)
			end
		end
	elseif id == "EvoLastBastion" then
		u.evoState.bastionEnd = u.turnsTaken + 1 + b.extraTurns -- until my next turn, even a skipped one
		note(events, u, u.name .. " stands in front of the team!")
	elseif id == "EvoOvercharge" then
		local target, most = nil, 0
		local taunting = b:taunter(foeSide)
		for _, foe in if taunting then { taunting } else b:hittable(foeSide) do
			if badEffects(foe) > most then
				target, most = foe, badEffects(foe)
			end
		end
		if target then
			b:hit(u, target, power * most, true, events)
		end
	elseif id == "EvoStormFront" then
		for _, foe in b:hittable(foeSide) do
			b:addMark(foe, u, events)
			b:addChill(foe, u, events)
		end
	elseif id == "EvoRiposteStance" then
		u.evoState.riposteEnd = u.turnsTaken + T.RIPOSTE_TURNS + b.extraTurns
		note(events, u, u.name .. " takes a riposte stance!")
	elseif id == "EvoLunge" then
		local target = b:taunter(foeSide) -- a Taunt pulls the lunge
		local focus = b:focusOf(u)
		if not target and focus and focus.row == "Back" then
			target = focus
		end
		if not target then
			for _, foe in b:hittable(foeSide) do
				if foe.row == "Back" then
					target = foe
					break
				end
			end
		end
		target = target or b:pickTarget(foeSide, u)
		if target then
			b:hit(u, target, power, true, events)
		end
	elseif id == "EvoMarionette" then
		local best = nil
		for _, foe in b:hittable(foeSide) do
			if not foe.frozen and not foe.skippedLast and foe.def.passive.id ~= "WindUp" and (not best or foe.atk > best.atk) then
				best = foe
			end
		end
		if best then
			best.frozen = true
			table.insert(events, { type = "frozen", target = best.id, source = u.id })
		end
	elseif id == "EvoCutStrings" then
		local best = nil
		for _, foe in b:hittable(foeSide) do
			if buffs(foe) > 0 and (not best or buffs(foe) > buffs(best)) then
				best = foe
			end
		end
		if best then
			if best.shield > 0 then
				best.shield = 0
				table.insert(events, { type = "shieldBreak", target = best.id })
			end
			best.rally = 0
			best.regen = nil
			note(events, u, best.name .. " loses its buffs!")
		end
	elseif id == "EvoRicochet" then
		for _, foe in b:hittable(foeSide) do
			if foe.marked then
				b:hit(u, foe, power, true, events)
			end
		end
	elseif id == "EvoExecution" then
		local target = b:taunter(foeSide) or leastHealth(b:hittable(foeSide))
		if target then
			b.noRescue = target.id
			b:hit(u, target, power, true, events)
			b.noRescue = nil
		end
	elseif id == "EvoLighthouse" then
		for _, ally in b:aliveOn(u.side) do
			b:addShield(ally, math.max(ally.shield, math.floor(ally.maxHp * T.LIGHTHOUSE)), u.id, events)
		end
	elseif id == "EvoEmberGlow" then
		local ally = weakest(b:aliveOn(u.side))
		if ally then
			b:heal(ally, math.floor(ally.maxHp * T.EMBER_GLOW), u.id, events)
			b:addRally(ally, u.id, events)
		end
	elseif id == "EvoWildfire" then
		local from, most = nil, 0
		for _, foe in b:hittable(foeSide) do
			local total = 0
			for _, burn in foe.burns do
				total += burn.dmg * burn.ticks
			end
			if total > most then
				from, most = foe, total
			end
		end
		if from then
			for _, foe in b:hittable(foeSide) do
				if foe ~= from and not b:immune(foe, "Burn", events) then
					for _, burn in from.burns do
						table.insert(foe.burns, table.clone(burn))
					end
					table.insert(events, { type = "burnApplied", target = foe.id, source = u.id })
				end
			end
		end
	elseif id == "EvoTransmute" then
		for _, foe in b:hittable(foeSide) do
			if #foe.burns > 0 and not b:immune(foe, "Poison", events) then
				for _, burn in foe.burns do
					table.insert(foe.poisons, { dmg = burn.dmg, ticks = burn.ticks, source = burn.source, boosted = burn.boosted })
				end
				foe.burns = {}
				table.insert(events, { type = "poisonApplied", target = foe.id, source = u.id })
			end
		end
	elseif id == "EvoElixir" then
		for _, ally in b:aliveOn(u.side) do
			if badEffects(ally) > 0 then
				b:cleanse(ally)
				table.insert(events, { type = "cleanse", target = ally.id, source = u.id })
			end
			b:heal(ally, math.floor(ally.maxHp * T.ELIXIR), u.id, events)
		end
	elseif id == "EvoAvalanche" then
		local front = {}
		for _, foe in b:hittable(foeSide) do
			if foe.row == "Front" then
				table.insert(front, foe)
			end
		end
		if #front == 0 then
			front = b:hittable(foeSide)
		end
		for _, foe in front do
			b:addChill(b:hit(u, foe, power, true, events), u, events) -- a Last Bastion Warden takes the Chill
		end
	elseif id == "EvoPermafrost" then
		for _, foe in b:hittable(foeSide) do
			if foe.chill > 0 then
				foe.chill += T.PERMAFROST
				table.insert(events, { type = "chillApplied", target = foe.id, source = u.id })
			end
		end
	elseif id == "EvoFortissimo" then
		local ally = highestAttack(b:aliveOn(u.side), u)
		if ally then
			b:addRally(ally, u.id, events, T.FORTISSIMO_TURNS)
			b:addShield(ally, math.max(ally.shield, math.floor(ally.maxHp * T.FORTISSIMO_SHIELD)), u.id, events)
		end
	elseif id == "EvoOverture" then
		for _, ally in b:aliveOn(u.side) do
			if ally ~= u then
				for i, left in ally.cooldowns do
					if left > 0 then
						ally.cooldowns[i] = left - 1
					end
				end
			end
		end
		note(events, u, "Every ally's cooldowns drop by 1.")
	elseif id == "EvoConvergence" then
		local count = 0
		for _, foe in b:aliveOn(foeSide) do
			count += badEffects(foe)
		end
		-- The cap is Riftwalker's, also when Conductor's Encore repeats it (Conductor has no cap of its own).
		count = math.min(count, HeroData.Riftwalker.passive.cap or count)
		if count > 0 then
			for _, foe in b:hittable(foeSide) do
				b:hit(u, foe, power * count, true, events)
			end
		end
	elseif id == "EvoRiftAnchor" then
		local target = b:pickTarget(foeSide, u)
		if target then
			b:addBurn(target, u, events)
			b:addPoison(target, u, events)
			b:addChill(target, u, events)
			b:addMark(target, u, events)
		end
	elseif id == "EvoParadox" then
		-- Allies go in attack order, so the strongest acts first.
		local list = {}
		for _, ally in b:hittable(u.side) do
			if ally ~= u and not ally.frozen then
				table.insert(list, ally)
			end
		end
		table.sort(list, function(x: any, y: any)
			return x.atk > y.atk
		end)
		for i = #list, 1, -1 do
			table.insert(b.queue, 1, list[i].id)
			table.insert(events, { type = "extraTurn", target = list[i].id, source = u.id })
		end
	elseif id == "EvoHourglass" then
		for _, foe in b:hittable(foeSide) do
			if isBoss(foe) then
				b:addChill(foe, u, events)
			else
				for i, left in foe.cooldowns do
					foe.cooldowns[i] = left + T.HOURGLASS
				end
			end
		end
		note(events, u, "Enemy cooldowns go up by " .. T.HOURGLASS .. ".")
	end
end

return Evolutions
