--!strict
-- The heroes built so far (working labels, placeholder stats). Full list: Roster Plan in the vault.
-- Each hero: stats, one passive, 0-3 abilities, a suggested row with a personal row buff (D-027, D-061).

export type Ability = {
	id: string,
	name: string,
	cooldown: number, -- counted in the hero's own turns
	text: string,
}

export type UnitDef = {
	id: string,
	name: string,
	rarity: string,
	hp: number,
	atk: number,
	spd: number,
	row: string, -- suggested row: "Front" or "Back"
	rowBuff: { [string]: { hp: number?, atk: number? } },
	rowBuffText: string,
	passive: { id: string, text: string },
	abilities: { Ability },
	color: Color3,
}

local HeroData: { [string]: UnitDef } = {
	Herbalist = {
		id = "Herbalist",
		name = "Herbalist",
		rarity = "Common",
		hp = 950,
		atk = 100,
		spd = 105,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 } },
		rowBuffText = "Back row: +15% attack",
		passive = { id = "RegenOnAttack", text = "My attacks also give the weakest ally Regen." },
		abilities = {},
		color = Color3.fromRGB(110, 190, 110),
	},
	Guard = {
		id = "Guard",
		name = "Guard",
		rarity = "Common",
		hp = 1200,
		atk = 70,
		spd = 95,
		row = "Front",
		rowBuff = { Front = { hp = 0.2 } },
		rowBuffText = "Front row: +20% health",
		passive = { id = "DamageReduction", text = "Takes 10% less damage." },
		abilities = {
			{ id = "Protect", name = "Protect", cooldown = 2, text = "Give the weakest ally a 15% Shield." },
		},
		color = Color3.fromRGB(120, 150, 190),
	},
	Stoker = {
		id = "Stoker",
		name = "Stoker",
		rarity = "Common",
		hp = 850,
		atk = 120,
		spd = 100,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 } },
		rowBuffText = "Back row: +15% attack",
		passive = { id = "BurnAndDouble", text = "My attacks Burn the target. I deal double damage to Burning enemies." },
		abilities = {},
		color = Color3.fromRGB(200, 70, 50),
	},
	Tracker = {
		id = "Tracker",
		name = "Tracker",
		rarity = "Rare",
		hp = 900,
		atk = 100,
		spd = 115,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 } },
		rowBuffText = "Back row: +15% attack",
		passive = { id = "PoisonAndMark", text = "My hits Poison and Mark the target." },
		abilities = {
			{ id = "Volley", name = "Volley", cooldown = 2, text = "Light hit on all enemies." },
		},
		color = Color3.fromRGB(90, 170, 90),
	},
	Warden = {
		id = "Warden",
		name = "Warden",
		rarity = "Epic",
		hp = 1400,
		atk = 75,
		spd = 90,
		row = "Front",
		rowBuff = { Front = { hp = 0.2 } },
		rowBuffText = "Front row: +20% health",
		passive = { id = "FrontShieldAtStart", text = "At the start of the battle, give the front row a 20% Shield." },
		abilities = {
			{ id = "Taunt", name = "Taunt", cooldown = 3, text = "Draw enemy attacks for 2 turns." },
			{
				id = "Bulwark",
				name = "Bulwark",
				cooldown = 2,
				text = "Apply a 35% Shield to himself until it breaks. Cannot be used while he already has a Shield.",
			},
		},
		color = Color3.fromRGB(80, 120, 220),
	},
	Pyre = {
		id = "Pyre",
		name = "Pyre",
		rarity = "Legendary",
		hp = 1000,
		atk = 145,
		spd = 108,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 }, Front = { hp = 0.2 } },
		rowBuffText = "Back row: +15% attack. Front row: +20% health.",
		passive = { id = "LongBurnOnAttack", text = "Attacks apply a Burn over 3 turns." },
		abilities = {
			{ id = "Flare", name = "Flare", cooldown = 3, text = "Apply a Burn to all enemies on the map for 2 turns." },
			{
				id = "Detonate",
				name = "Detonate",
				cooldown = 4,
				text = "Ends all Burn stacks on an enemy and deals the remaining damage.",
			},
		},
		color = Color3.fromRGB(255, 170, 40),
	},
}

return HeroData
