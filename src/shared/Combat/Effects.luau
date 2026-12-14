--!strict
-- The 3 shared effects used in the combat test (D-076).
-- Numbers are placeholders to tune during playtesting.

local Effects = {}

Effects.BURN_TICKS = 2 -- how many of the victim's turns a Burn lasts
Effects.BURN_RATIO = 0.3 -- each Burn tick deals this share of the burner's attack
Effects.MARK_BONUS = 0.25 -- Marked targets take this much extra damage from all attacks

-- Plain-language text shown in the UI (pillar 3: readable at a glance).
Effects.Info = {
	Burn = {
		name = "Burn",
		color = Color3.fromRGB(255, 140, 40),
		text = "Takes a little damage at the start of each of its turns, for 2 turns.",
	},
	Shield = {
		name = "Shield",
		color = Color3.fromRGB(90, 170, 255),
		text = "Blocks damage until it breaks.",
	},
	Mark = {
		name = "Mark",
		color = Color3.fromRGB(200, 90, 255),
		text = "Takes extra damage from all attacks until hit by an ability.",
	},
}

return Effects
