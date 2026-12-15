--!strict
-- The campaign: two chapters of 10 stages. Enemy strength rises with `scale`.
-- Placeholder rewards. Stages 1-8 and later are "harder content" and drop Rift Cores (D-036).

export type Stage = {
	name: string,
	enemies: { Front: { string }, Back: { string } },
	scale: number, -- multiplies enemy attack, and health unless hpScale is set
	hpScale: number?, -- separate health multiplier, used to make the early fights last longer
	rewards: { gold: number, gems: number, xp: number, cores: number },
}

local Campaign: { Stage } = {
	{ name = "1-1", enemies = { Front = { "Grunt" }, Back = { "Slinger" } }, scale = 1.3, hpScale = 1.75, rewards = { gold = 100, gems = 350, xp = 60, cores = 0 } },
	{ name = "1-2", enemies = { Front = { "Grunt", "Grunt" }, Back = { "Slinger" } }, scale = 1.0, hpScale = 1.2, rewards = { gold = 120, gems = 350, xp = 70, cores = 0 } },
	{ name = "1-3", enemies = { Front = { "Grunt", "Brute" }, Back = { "Slinger" } }, scale = 0.85, hpScale = 1.15, rewards = { gold = 140, gems = 350, xp = 80, cores = 0 } },
	{ name = "1-4", enemies = { Front = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger" } }, scale = 1.15, rewards = { gold = 160, gems = 350, xp = 90, cores = 0 } },
	{ name = "1-5", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger" } }, scale = 1.3, rewards = { gold = 180, gems = 350, xp = 100, cores = 0 } },
	{ name = "1-6", enemies = { Front = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger", "Grunt" } }, scale = 1.5, rewards = { gold = 200, gems = 350, xp = 110, cores = 0 } },
	{ name = "1-7", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger" } }, scale = 1.7, rewards = { gold = 230, gems = 350, xp = 120, cores = 0 } },
	{ name = "1-8", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger", "Grunt" } }, scale = 1.9, rewards = { gold = 260, gems = 350, xp = 130, cores = 1 } },
	{ name = "1-9", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger", "Slinger" } }, scale = 2.1, rewards = { gold = 300, gems = 350, xp = 140, cores = 1 } },
	{ name = "1-10 Mini-boss", enemies = { Front = { "Boss" }, Back = { "Slinger", "Slinger" } }, scale = 1.3, rewards = { gold = 500, gems = 350, xp = 200, cores = 2 } },

	-- Chapter 2 introduces Mender, Shieldbearer, Spitter and Lurker one at a time.
	{ name = "2-1", enemies = { Front = { "Brute", "Grunt" }, Back = { "Slinger", "Mender" } }, scale = 2.9, rewards = { gold = 340, gems = 350, xp = 160, cores = 1 } },
	{ name = "2-2", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Mender" } }, scale = 2.9, rewards = { gold = 370, gems = 350, xp = 170, cores = 1 } },
	{ name = "2-3", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Slinger", "Slinger" } }, scale = 2.8, rewards = { gold = 400, gems = 350, xp = 180, cores = 1 } },
	{ name = "2-4", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Slinger", "Mender" } }, scale = 3.2, rewards = { gold = 430, gems = 350, xp = 190, cores = 1 } },
	{ name = "2-5", enemies = { Front = { "Brute", "Grunt" }, Back = { "Spitter", "Slinger" } }, scale = 3.3, rewards = { gold = 460, gems = 350, xp = 200, cores = 2 } },
	{ name = "2-6", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Spitter", "Spitter", "Mender" } }, scale = 2.9, rewards = { gold = 490, gems = 350, xp = 210, cores = 2 } },
	{ name = "2-7", enemies = { Front = { "Lurker", "Brute" }, Back = { "Slinger", "Slinger" } }, scale = 3.7, rewards = { gold = 520, gems = 350, xp = 220, cores = 2 } },
	{ name = "2-8", enemies = { Front = { "Lurker", "Shieldbearer" }, Back = { "Spitter", "Slinger" } }, scale = 3.9, rewards = { gold = 560, gems = 350, xp = 230, cores = 2 } },
	{ name = "2-9", enemies = { Front = { "Lurker", "Brute" }, Back = { "Spitter", "Slinger", "Mender" } }, scale = 3.5, rewards = { gold = 600, gems = 350, xp = 240, cores = 3 } },
	{ name = "2-10 Boss", enemies = { Front = { "Boss", "Shieldbearer" }, Back = { "Spitter", "Mender" } }, scale = 1.7, rewards = { gold = 1000, gems = 350, xp = 350, cores = 4 } },
}

return Campaign
