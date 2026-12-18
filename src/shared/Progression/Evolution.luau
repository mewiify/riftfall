--!strict
-- Hero evolution rules (Earl, 2026-12-17): who can evolve, what it costs, and the saved choice.
-- A hero at 5 stars (every rarity) evolves once by paying spare duplicates plus Rift Cores, then
-- picks path A or B. Swapping to the other path later is free. Costs are placeholders.
-- The paths themselves and what they do in a fight: Combat/Evolutions.

local Config = require(script.Parent.Config)
local HeroData = require(script.Parent.Parent.Combat.HeroData)
local Evolutions = require(script.Parent.Parent.Combat.Evolutions)

local Evolution = {}

Evolution.STAR_GATE = Config.MaxStars -- 5 stars for every rarity (Earl's pick)

-- Duplicates past 5 stars plus Rift Cores (placeholder).
local COST: { [string]: { dupes: number, cores: number } } = {
	Common = { dupes = 5, cores = 20 },
	Rare = { dupes = 5, cores = 20 },
	Epic = { dupes = 3, cores = 40 },
	Legendary = { dupes = 3, cores = 40 },
	Mythic = { dupes = 3, cores = 40 },
}

type Save = { stars: number, dupes: number, evo: string? }

function Evolution.cost(heroId: string): (number, number)
	local def = HeroData[heroId]
	local cost = def and COST[def.rarity] or COST.Epic
	return cost.dupes, cost.cores
end

-- The two paths of a hero, for the hero card: { key, name, text, kind }.
function Evolution.paths(heroId: string): { { [string]: any } }
	local out = {}
	for _, path in Evolutions.ByHero[heroId] or {} do
		table.insert(out, {
			key = path.key,
			name = path.name,
			text = path.text,
			kind = path.kind,
			cooldown = if path.ability then path.ability.cooldown else nil,
		})
	end
	return out
end

-- Why this hero can't take path `key` right now, or nil if it can. cores = the player's Rift Cores.
-- An evolved hero can always swap to its other path for free.
function Evolution.problem(heroId: string, hero: Save, key: any, cores: number): string?
	if not Evolutions.pathId(heroId, key) then
		return "Unknown evolution"
	end
	if hero.evo then
		return if hero.evo == key then "Already on that path" else nil
	end
	if hero.stars < Evolution.STAR_GATE then
		return string.format("Reach %d stars to evolve", Evolution.STAR_GATE)
	end
	local dupes, coreCost = Evolution.cost(heroId)
	if hero.dupes < dupes then
		return string.format("Needs %d spare duplicate(s)", dupes)
	end
	if cores < coreCost then
		return string.format("Needs %d %s", coreCost, Config.CurrencyNames.cores)
	end
	return nil
end

-- The chosen path key of every evolved hero, for BattleEngine's heroEvo / partnerEvo / enemyEvo.
function Evolution.choices(heroes: { [string]: any }): { [string]: string }
	local out = {}
	for id, hero in heroes do
		if hero.evo and Evolutions.pathId(id, hero.evo) then
			out[id] = hero.evo
		end
	end
	return out
end

return Evolution
