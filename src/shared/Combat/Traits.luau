--!strict
-- Enemy traits for the Daily Challenge. Each day's enemies may share one trait, a weakness that a
-- niche synergy can use (Gabr picked all five, 2026-12-19). Traits only exist when a battle is started
-- with opts.trait, so no other mode changes. Numbers are examples, to be tuned in playtests.
-- BattleEngine checks them by id: applyDamage (Frostbitten, Dry Bark, Ironhide), hit (Exposed) and new (Cursed).

local Traits = {}

export type Trait = { id: string, name: string, value: number, text: string }

Traits.LIST = {
	Frostbitten = { id = "Frostbitten", name = "Frostbitten", value = 0.3, text = "Takes 30% more damage while Chilled." },
	DryBark = { id = "DryBark", name = "Dry Bark", value = 0.5, text = "Burns deal 50% more damage to it." },
	Exposed = { id = "Exposed", name = "Exposed", value = 2, text = "The Marked bonus is doubled on it." },
	Ironhide = { id = "Ironhide", name = "Ironhide", value = 0.4, text = "Takes 40% less damage from hits. Burn and Poison still deal full damage." },
	Cursed = { id = "Cursed", name = "Cursed", value = 0, text = "Starts the fight Marked." },
} :: { [string]: Trait }

-- How much a trait changes damage taken in BattleEngine.applyDamage (1 = no change).
function Traits.damageMult(trait: string?, kind: string, chilled: boolean): number
	if trait == "Frostbitten" and chilled and kind ~= "thorns" then
		return 1 + Traits.LIST.Frostbitten.value
	elseif trait == "DryBark" and kind == "burn" then
		return 1 + Traits.LIST.DryBark.value
	elseif trait == "Ironhide" and (kind == "attack" or kind == "ability") then
		return 1 - Traits.LIST.Ironhide.value
	end
	return 1
end

-- The Marked bonus on a target with this trait.
function Traits.markBonus(trait: string?, bonus: number): number
	return if trait == "Exposed" then bonus * Traits.LIST.Exposed.value else bonus
end

return Traits
