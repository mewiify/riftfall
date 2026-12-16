--!strict
-- The 6 combat-test heroes approved in D-076 (working labels, placeholder stats).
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
	Kindler = {
		id = "Kindler",
		name = "Kindler",
		rarity = "Common",
		hp = 900,
		atk = 110,
		spd = 105,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 } },
		rowBuffText = "Back row: +15% attack",
		passive = { id = "BurnOnAttack", text = "My attacks Burn the target." },
		abilities = {},
		color = Color3.fromRGB(235, 110, 60),
	},
	Guard = {
		id = "Guard",
		name = "Guard",
		rarity = "Common",
		hp = 1500,
		atk = 70,
		spd = 95,
		row = "Front",
		rowBuff = { Front = { hp = 0.2 } },
		rowBuffText = "Front row: +20% health",
		passive = { id = "ShieldWeakestAtTurnStart", text = "At the start of my turn, I Shield the weakest ally." },
		abilities = {},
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
		passive = { id = "DoubleVsBurning", text = "I deal double damage to Burning enemies." },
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
		passive = { id = "MarkOnAttack", text = "My attacks Mark the target." },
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
		passive = { id = "HealOnShieldBreak", text = "When an ally's Shield breaks, that ally heals a little." },
		abilities = {
			{ id = "Bulwark", name = "Bulwark", cooldown = 3, text = "Shield all front-row allies." },
			{ id = "Mend", name = "Mend", cooldown = 2, text = "Heal the weakest ally." },
		},
		color = Color3.fromRGB(80, 120, 220),
	},
	Pyre = {
		id = "Pyre",
		name = "Pyre",
		rarity = "Legendary",
		hp = 1000,
		atk = 130,
		spd = 108,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 }, Front = { hp = 0.2 } },
		rowBuffText = "Back row: +15% attack. Front row: +20% health.",
		passive = { id = "BurnMarkedOnAttack", text = "My attacks on Marked enemies also Burn them." },
		abilities = {
			{ id = "Flare", name = "Flare", cooldown = 3, text = "Burn all enemies." },
			{
				id = "Detonate",
				name = "Detonate",
				cooldown = 4,
				text = "End all Burns on one enemy and deal their remaining damage at once.",
			},
			{ id = "Strike", name = "Strike", cooldown = 1, text = "Heavy hit on one enemy." },
		},
		color = Color3.fromRGB(255, 170, 40),
	},
}

return HeroData
