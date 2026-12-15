--!strict
-- The 10 prototype campaign stages. Enemy strength rises with `scale`.
-- Placeholder rewards. Stages 8-10 are "harder content" and drop Rift Cores (D-036).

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
}

return Campaign
