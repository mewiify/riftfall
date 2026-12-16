--!strict
-- Enemies for the combat test. Same model as heroes. Working labels and placeholder stats.

local HeroData = require(script.Parent.HeroData)

local EnemyData: { [string]: HeroData.UnitDef } = {
	Grunt = {
		id = "Grunt",
		name = "Grunt",
		rarity = "Enemy",
		hp = 800,
		atk = 152,
		spd = 90,
		row = "Front",
		rowBuff = {},
		rowBuffText = "",
		passive = { id = "None", text = "No passive." },
		abilities = {},
		color = Color3.fromRGB(110, 90, 120),
	},
	Slinger = {
		id = "Slinger",
		name = "Slinger",
		rarity = "Enemy",
		hp = 600,
		atk = 180,
		spd = 100,
		row = "Back",
		rowBuff = {},
		rowBuffText = "",
		passive = { id = "None", text = "No passive." },
		abilities = {},
		color = Color3.fromRGB(130, 100, 90),
	},
	Brute = {
		id = "Brute",
		name = "Brute",
		rarity = "Enemy",
		hp = 1300,
		atk = 190,
		spd = 80,
		row = "Front",
		rowBuff = {},
		rowBuffText = "",
		passive = { id = "None", text = "No passive." },
		abilities = {},
		color = Color3.fromRGB(90, 70, 100),
	},
	Boss = {
		id = "Boss",
		name = "Mess Boss",
		rarity = "Mini-boss",
		hp = 7000,
		atk = 200,
		spd = 95,
		row = "Front",
		rowBuff = {},
		rowBuffText = "",
		passive = { id = "ShieldEvery3", text = "Every 3rd turn, I Shield myself." },
		abilities = {
			{ id = "Smash", name = "Smash", cooldown = 3, text = "Heavy hit on every front-row hero." },
		},
		color = Color3.fromRGB(150, 40, 70),
	},
}

return EnemyData
