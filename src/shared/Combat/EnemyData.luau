--!strict
-- Enemies for the combat test. Same model as heroes. Working labels and placeholder stats.

local HeroData = require(script.Parent.HeroData)

-- Chapter 2 enemies: one simple idea each.
local function enemy(id: string, row: string, hp: number, atk: number, spd: number, rgb: { number }, passive: any, abilities: { any }): HeroData.UnitDef
	return {
		id = id,
		name = id,
		rarity = "Enemy",
		hp = hp,
		atk = atk,
		spd = spd,
		row = row,
		rowBuff = {},
		rowBuffText = "",
		passive = passive,
		abilities = abilities,
		color = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
	}
end
local NO_PASSIVE = { id = "None", text = "No passive." }

local EnemyData: { [string]: HeroData.UnitDef } = {
	Grunt = {
		id = "Grunt",
		name = "Grunt",
		rarity = "Enemy",
		hp = 800,
		atk = 167,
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
		atk = 198,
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
		atk = 209,
		spd = 80,
		row = "Front",
		rowBuff = {},
		rowBuffText = "",
		passive = { id = "None", text = "No passive." },
		abilities = {},
		color = Color3.fromRGB(90, 70, 100),
	},
	-- Boss Challenge. Break its Shield in time, or Time Break hits everyone.
	ClockBoss = {
		id = "ClockBoss",
		name = "Clock Boss",
		rarity = "Boss",
		hp = 35000,
		atk = 900,
		spd = 103,
		row = "Front",
		rowBuff = {},
		rowBuffText = "",
		passive = { id = "WindUp", value = 0.07, text = "Every 3rd turn, I raise a 7% Shield. Break it before my next turn, or I use Time Break. I never skip a turn." },
		abilities = {
			{ id = "TimeBreak", name = "Time Break", cooldown = 1, value = 2.5, text = "Only while the Shield from my passive holds: hit every hero for 250% of my attack." },
		},
		color = Color3.fromRGB(190, 150, 60),
	},
	-- Heals the others, so it is worth defeating first.
	Mender = enemy("Mender", "Back", 650, 120, 102, { 90, 160, 120 }, NO_PASSIVE, {
		{ id = "Mend", name = "Mend", cooldown = 2, value = 0.15, text = "Heal the weakest ally for 15% of their max health." },
	}),
	-- Covers the others with Shields.
	Shieldbearer = enemy("Shieldbearer", "Front", 1200, 130, 94, { 80, 110, 160 }, NO_PASSIVE, {
		{ id = "Protect", name = "Cover", cooldown = 2, text = "Give the weakest ally a 17% Shield." },
	}),
	-- Wears the team down with Poison.
	Spitter = enemy("Spitter", "Back", 600, 150, 106, { 130, 165, 60 }, {
		id = "PoisonOnAttack", text = "My attacks Poison the target.",
	}, {}),
	-- Goes around the front row.
	Lurker = enemy("Lurker", "Front", 850, 150, 112, { 120, 70, 150 }, {
		id = "JumpToBack", text = "My attacks skip the front row and hit the back row.",
	}, {}),
	Boss = {
		id = "Boss",
		name = "Stray Boss",
		rarity = "Mini-boss",
		hp = 7000,
		atk = 220,
		spd = 95,
		row = "Front",
		rowBuff = {},
		rowBuffText = "",
		passive = { id = "ShieldEvery3", text = "Every 3rd turn, I Shield myself." },
		abilities = {
			{ id = "Smash", name = "Smash", cooldown = 3, value = 4, text = "Hit every front-row hero for 400% of my attack." },
		},
		color = Color3.fromRGB(150, 40, 70),
	},
}

return EnemyData
