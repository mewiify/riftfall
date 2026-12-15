--!strict
-- The shared effects every hero draws from (D-020, D-076, D-091).
-- Numbers are placeholders to tune during playtesting.

local Effects = {}

Effects.BURN_TICKS = 2 -- how many of the victim's turns a Burn lasts unless the source says otherwise
Effects.PYRE_ATTACK_BURN_TICKS = 3 -- Pyre's normal attacks Burn for this many turns
Effects.FLARE_BURN_TICKS = 2 -- Flare Burns for this many turns
Effects.BURN_RATIO = 0.5 -- each Burn tick deals this share of the burner's attack
Effects.POISON_RATIO = 0.15 -- each Poison tick deals this share of the poisoner's attack
Effects.POISON_TICKS = 3 -- how many of the victim's turns a Poison lasts
Effects.POISON_WEAKEN = 0.1 -- a Poisoned unit deals this much less damage (does not stack)
Effects.REGEN_RATIO = 0.05 -- each Regen tick heals this share of max health
Effects.REGEN_TICKS = 2 -- how many of the owner's turns a Regen lasts
Effects.CHILL_SLOW = 0.4 -- a Chilled unit loses this share of its speed
Effects.CHILL_TICKS = 2 -- how many of the victim's turns a Chill lasts
Effects.RALLY_BONUS = 0.35 -- a Rallied unit deals this much more damage
Effects.RALLY_TICKS = 2 -- how many of the owner's turns a Rally lasts unless the source says otherwise
Effects.MARK_BONUS = 0.25 -- Marked targets take this much extra damage from all attacks
Effects.SHIELD_REDUCTION = 0.5 -- a Shield blocks this share of each hit until it breaks

-- Plain-language text shown in the UI (pillar 3: readable at a glance).
Effects.Info = {
	Burn = {
		name = "Burn",
		color = Color3.fromRGB(255, 140, 40),
		text = "Deals 50% of the applying unit's attack as damage every turn it is active.",
	},
	Poison = {
		name = "Poison",
		color = Color3.fromRGB(150, 215, 60),
		text = "Deals 15% of the applying unit's attack as damage every turn for 3 turns. A Poisoned unit deals 10% less damage.",
	},
	Regen = {
		name = "Regen",
		color = Color3.fromRGB(90, 230, 150),
		text = "Heals 5% of max health every turn for 2 turns.",
	},
	Chill = {
		name = "Chill",
		color = Color3.fromRGB(140, 220, 255),
		text = "40% less speed for 2 turns, so the unit acts later in the round.",
	},
	Rally = {
		name = "Rally",
		color = Color3.fromRGB(255, 205, 80),
		text = "Deals 35% more damage for 2 turns, unless the text says otherwise.",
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
