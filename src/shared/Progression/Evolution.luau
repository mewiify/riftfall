--!strict
-- Hero evolution rules (Earl, 2026-12-17): who can evolve, what it costs, and the saved choice.
-- A hero at 5 stars (every rarity) evolves once by paying spare duplicates plus Rift Cores, then
-- picks one option for its role. Swapping to another option later is free. Costs are placeholders.
-- The options themselves and what they do in a fight: Combat/Evolutions.
-- Before 2026-12-25 every hero had its own two paths, saved as "A" or "B". Such a hero already paid, so it
-- picks an option for free, and fights unevolved until it does.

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

-- What the evolve button says: "Evolve", "Choose" (paid for an old path and has not picked again) or "Evolved".
function Evolution.button(heroId: string, evo: string?): string
	return if not evo then "Evolve" elseif Evolutions.pathId(heroId, evo) then "Evolved" else "Choose"
end

-- What this hero still needs before it can evolve, or nil. An evolved hero has already paid.
function Evolution.unaffordable(heroId: string, hero: Save, cores: number): string?
	if hero.evo then
		return nil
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

-- Why this hero can't take the option `key` right now, or nil if it can. cores = the player's Rift Cores.
function Evolution.problem(heroId: string, hero: Save, key: any, cores: number): string?
	if not Evolutions.pathId(heroId, key) then
		return "Unknown evolution"
	end
	if hero.evo == key then
		return "Already chosen"
	end
	return Evolution.unaffordable(heroId, hero, cores)
end

-- The chosen option of every evolved hero, for BattleEngine's heroEvo / partnerEvo / enemyEvo.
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
