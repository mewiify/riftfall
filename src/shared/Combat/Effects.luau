--!strict
-- The 3 shared effects used in the combat test (D-076).
-- Numbers are placeholders to tune during playtesting.

local Effects = {}

Effects.BURN_TICKS = 2 -- how many of the victim's turns a Burn lasts unless the source says otherwise
Effects.PYRE_ATTACK_BURN_TICKS = 3 -- Pyre's normal attacks Burn for this many turns
Effects.FLARE_BURN_TICKS = 2 -- Flare Burns for this many turns
Effects.BURN_RATIO = 0.5 -- each Burn tick deals this share of the burner's attack
Effects.MARK_BONUS = 0.25 -- Marked targets take this much extra damage from all attacks
Effects.SHIELD_REDUCTION = 0.5 -- a Shield blocks this share of each hit until it breaks

-- Plain-language text shown in the UI (pillar 3: readable at a glance).
Effects.Info = {
	Burn = {
		name = "Burn",
		color = Color3.fromRGB(255, 140, 40),
		text = "Deals 50% of the applying unit's attack as damage every turn it is active.",
	},
	Shield = {
		name = "Shield",
		color = Color3.fromRGB(90, 170, 255),
		text = "Blocks 50% of incoming damage until it breaks. A 20% Shield can soak up damage equal to 20% of its owner's max health.",
	},
	Taunt = {
		name = "Taunt",
		color = Color3.fromRGB(255, 110, 110),
		text = "Enemies must aim their single-target attacks at this unit.",
	},
	Mark = {
		name = "Mark",
		color = Color3.fromRGB(200, 90, 255),
		text = "Takes extra damage from all attacks until hit by an ability.",
	},
}

return Effects
