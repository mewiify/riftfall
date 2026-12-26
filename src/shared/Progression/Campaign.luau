--!strict
-- The campaign: five chapters of 10 stages. Enemy strength rises with `scale`.
-- Placeholder rewards. Stages 1-8 and later are "harder content" and drop Rift Cores (D-036).

export type Stage = {
	name: string,
	enemies: { Front: { string }, Back: { string } },
	scale: number, -- multiplies enemy attack, and health unless hpScale is set
	hpScale: number?, -- separate health multiplier, used to make the early fights last longer
	-- firstGold: extra gold, only the first time the stage is won
	rewards: { gold: number, gems: number, xp: number, cores: number, firstGold: number? },
	roundLimit: number?, -- win within this many rounds for the third star (StageStars.luau)
}

local Campaign: { Stage } = {
	{ name = "1-1", enemies = { Front = { "Grunt" }, Back = { "Slinger" } }, scale = 1.3, hpScale = 1.75, rewards = { gold = 100, gems = 330, xp = 60, cores = 0 } },
	{ name = "1-2", enemies = { Front = { "Grunt", "Grunt" }, Back = { "Slinger" } }, scale = 1.0, hpScale = 1.2, rewards = { gold = 120, gems = 330, xp = 70, cores = 0 } },
	{ name = "1-3", enemies = { Front = { "Grunt", "Brute" }, Back = { "Slinger" } }, scale = 0.85, hpScale = 1.15, rewards = { gold = 140, gems = 330, xp = 80, cores = 0 } },
	{ name = "1-4", enemies = { Front = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger" } }, scale = 1.15, rewards = { gold = 160, gems = 330, xp = 90, cores = 0 } },
	{ name = "1-5", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger" } }, scale = 1.3, rewards = { gold = 180, gems = 330, xp = 100, cores = 0 } },
	{ name = "1-6", enemies = { Front = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger", "Grunt" } }, scale = 1.15, rewards = { gold = 200, gems = 330, xp = 110, cores = 0 } },
	{ name = "1-7", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger" } }, scale = 1.4, rewards = { gold = 230, gems = 330, xp = 120, cores = 0 } },
	-- 1-6 and 1-7 eased (Earl, 2026-12-22, feedback board 1a): 3 starters need about x1.40 and x1.48, was x1.72 and x1.70,
	-- so the step after 1-5 (x1.15) is smooth; 1-8 and 1-9 climb as before.
	-- Chapter 1 is the tutorial: a casual team on Auto gets through, never leveling up hurts (Gabr, 2026-12-17).
	-- 1-10 is the gate: it needs summons, merged duplicates, upgrades and heroes that work together (Gabr, 2026-12-17).
	-- firstGold on 1-10 makes up for the gold players no longer farm.
	{ name = "1-8", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger", "Grunt" } }, scale = 1.5, rewards = { gold = 260, gems = 330, xp = 130, cores = 1 } },
	{ name = "1-9", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger", "Slinger" } }, scale = 1.55, rewards = { gold = 300, gems = 330, xp = 140, cores = 1 } },
	{ name = "1-10 Mini-boss", enemies = { Front = { "Boss" }, Back = { "Slinger", "Slinger" } }, scale = 1.2, rewards = { gold = 500, gems = 330, xp = 200, cores = 2, firstGold = 4000 } },

	-- Chapter 2 introduces Mender, Shieldbearer, Spitter and Lurker one at a time.
	{ name = "2-1", enemies = { Front = { "Brute", "Grunt" }, Back = { "Slinger", "Mender" } }, scale = 2.9, rewards = { gold = 340, gems = 330, xp = 160, cores = 1 } },
	{ name = "2-2", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Mender" } }, scale = 2.9, rewards = { gold = 370, gems = 330, xp = 170, cores = 1 } },
	-- 2-3 and 2-6 hold the monsters their stories talk about: the Mender and the Lurker (audit, 2026-12-26). The scales
	-- were moved to keep both about as hard as before.
	{ name = "2-3", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Slinger", "Mender" } }, scale = 2.6, rewards = { gold = 400, gems = 330, xp = 180, cores = 1 } },
	{ name = "2-4", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Slinger", "Mender" } }, scale = 3.2, rewards = { gold = 430, gems = 330, xp = 190, cores = 1 } },
	{ name = "2-5", enemies = { Front = { "Brute", "Grunt" }, Back = { "Spitter", "Slinger" } }, scale = 3.3, rewards = { gold = 460, gems = 330, xp = 200, cores = 2 } },
	{ name = "2-6", enemies = { Front = { "Shieldbearer", "Lurker" }, Back = { "Spitter", "Spitter", "Mender" } }, scale = 2.8, rewards = { gold = 490, gems = 330, xp = 210, cores = 2 } },
	{ name = "2-7", enemies = { Front = { "Lurker", "Brute" }, Back = { "Slinger", "Slinger" } }, scale = 3.6, rewards = { gold = 520, gems = 330, xp = 220, cores = 2 } },
	{ name = "2-8", enemies = { Front = { "Lurker", "Shieldbearer" }, Back = { "Spitter", "Slinger" } }, scale = 3.9, rewards = { gold = 560, gems = 330, xp = 230, cores = 2 } },
	{ name = "2-9", enemies = { Front = { "Lurker", "Brute" }, Back = { "Spitter", "Slinger", "Mender" } }, scale = 3.35, rewards = { gold = 600, gems = 330, xp = 240, cores = 3 } },
	{ name = "2-10 Boss", enemies = { Front = { "Boss", "Shieldbearer" }, Back = { "Spitter", "Mender" } }, scale = 1.52, rewards = { gold = 1000, gems = 330, xp = 350, cores = 4 } },

	-- Chapter 3: the same enemies in new mixes.
	{ name = "3-1", enemies = { Front = { "Brute", "Brute" }, Back = { "Spitter", "Slinger" } }, scale = 3.65, rewards = { gold = 640, gems = 330, xp = 250, cores = 3 } },
	{ name = "3-2", enemies = { Front = { "Grunt", "Grunt" }, Back = { "Slinger", "Slinger", "Mender" } }, scale = 4.1, rewards = { gold = 680, gems = 330, xp = 260, cores = 3 } },
	{ name = "3-3", enemies = { Front = { "Lurker", "Brute" }, Back = { "Spitter", "Spitter" } }, scale = 4.1, rewards = { gold = 720, gems = 330, xp = 270, cores = 3 } },
	{ name = "3-4", enemies = { Front = { "Shieldbearer", "Grunt" }, Back = { "Slinger", "Slinger", "Spitter" } }, scale = 3.8, rewards = { gold = 760, gems = 330, xp = 280, cores = 3 } },
	{ name = "3-5", enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Mender", "Mender" } }, scale = 3.75, rewards = { gold = 800, gems = 330, xp = 290, cores = 3 } },
	{ name = "3-6", enemies = { Front = { "Lurker", "Lurker" }, Back = { "Spitter", "Slinger" } }, scale = 4.6, rewards = { gold = 840, gems = 330, xp = 300, cores = 4 } },
	{ name = "3-7", enemies = { Front = { "Shieldbearer", "Shieldbearer" }, Back = { "Spitter", "Slinger", "Slinger" } }, scale = 4.1, rewards = { gold = 880, gems = 330, xp = 310, cores = 4 } },
	{ name = "3-8", enemies = { Front = { "Lurker", "Shieldbearer" }, Back = { "Spitter", "Spitter", "Slinger" } }, scale = 4.3, rewards = { gold = 920, gems = 330, xp = 320, cores = 4 } },
	{ name = "3-9", enemies = { Front = { "Brute", "Brute" }, Back = { "Spitter", "Slinger", "Mender" } }, scale = 4.1, rewards = { gold = 960, gems = 330, xp = 330, cores = 4 } },
	{ name = "3-10 Boss", enemies = { Front = { "Boss", "Lurker" }, Back = { "Spitter", "Slinger" } }, scale = 2.45, rewards = { gold = 1500, gems = 330, xp = 500, cores = 5 } },

	-- Chapter 4: the same enemies in new mixes.
	{ name = "4-1", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Slinger", "Slinger", "Slinger" } }, scale = 4.2, rewards = { gold = 1000, gems = 330, xp = 350, cores = 4 } },
	{ name = "4-2", enemies = { Front = { "Lurker", "Grunt" }, Back = { "Spitter", "Slinger", "Mender" } }, scale = 5.2, rewards = { gold = 1040, gems = 330, xp = 360, cores = 4 } },
	{ name = "4-3", enemies = { Front = { "Grunt", "Grunt" }, Back = { "Spitter", "Spitter", "Slinger" } }, scale = 4.9, rewards = { gold = 1080, gems = 330, xp = 370, cores = 4 } },
	{ name = "4-4", enemies = { Front = { "Lurker", "Brute" }, Back = { "Slinger", "Slinger", "Mender" } }, scale = 4.8, rewards = { gold = 1120, gems = 330, xp = 380, cores = 4 } },
	{ name = "4-5", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Spitter", "Spitter", "Spitter" } }, scale = 4.5, rewards = { gold = 1160, gems = 330, xp = 390, cores = 4 } },
	{ name = "4-6", enemies = { Front = { "Lurker", "Lurker" }, Back = { "Slinger", "Slinger", "Mender" } }, scale = 5.2, rewards = { gold = 1200, gems = 330, xp = 400, cores = 5 } },
	{ name = "4-7", enemies = { Front = { "Shieldbearer", "Shieldbearer" }, Back = { "Spitter", "Slinger", "Mender" } }, scale = 5.4, rewards = { gold = 1240, gems = 330, xp = 410, cores = 5 } },
	{ name = "4-8", enemies = { Front = { "Brute", "Brute" }, Back = { "Spitter", "Spitter", "Mender" } }, scale = 4.9, rewards = { gold = 1280, gems = 330, xp = 420, cores = 5 } },
	{ name = "4-9", enemies = { Front = { "Lurker", "Shieldbearer" }, Back = { "Slinger", "Slinger", "Mender" } }, scale = 5.7, rewards = { gold = 1320, gems = 330, xp = 430, cores = 5 } },
	{ name = "4-10 Boss", enemies = { Front = { "Boss", "Brute" }, Back = { "Slinger", "Slinger", "Mender" } }, scale = 2.45, rewards = { gold = 2000, gems = 330, xp = 650, cores = 6 } },

	-- Chapter 5: the same enemies in new mixes.
	{ name = "5-1", enemies = { Front = { "Lurker", "Brute" }, Back = { "Spitter", "Slinger", "Slinger" } }, scale = 5.2, rewards = { gold = 1360, gems = 330, xp = 450, cores = 5 } },
	{ name = "5-2", enemies = { Front = { "Shieldbearer", "Grunt" }, Back = { "Spitter", "Spitter", "Mender" } }, scale = 5.9, rewards = { gold = 1400, gems = 330, xp = 460, cores = 5 } },
	{ name = "5-3", enemies = { Front = { "Brute", "Brute" }, Back = { "Spitter", "Slinger", "Slinger" } }, scale = 5.1, rewards = { gold = 1440, gems = 330, xp = 470, cores = 5 } },
	{ name = "5-4", enemies = { Front = { "Lurker", "Lurker" }, Back = { "Spitter", "Spitter", "Slinger" } }, scale = 5.8, rewards = { gold = 1480, gems = 330, xp = 480, cores = 5 } },
	{ name = "5-5", enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Slinger", "Mender", "Mender" } }, scale = 5.9, rewards = { gold = 1520, gems = 330, xp = 490, cores = 5 } },
	{ name = "5-6", enemies = { Front = { "Lurker", "Brute" }, Back = { "Spitter", "Spitter", "Mender" } }, scale = 6, rewards = { gold = 1560, gems = 330, xp = 500, cores = 6 } },
	{ name = "5-7", enemies = { Front = { "Shieldbearer", "Shieldbearer" }, Back = { "Slinger", "Slinger", "Slinger" } }, scale = 5.95, rewards = { gold = 1600, gems = 330, xp = 510, cores = 6 } },
	{ name = "5-8", enemies = { Front = { "Lurker", "Shieldbearer" }, Back = { "Spitter", "Spitter", "Mender" } }, scale = 6.6, rewards = { gold = 1640, gems = 330, xp = 520, cores = 6 } },
	{ name = "5-9", enemies = { Front = { "Lurker", "Lurker" }, Back = { "Spitter", "Slinger", "Mender" } }, scale = 6.5, rewards = { gold = 1680, gems = 330, xp = 530, cores = 6 } },
	-- 20% weaker so a maxed Auto-fill team can finish the campaign (Gabr, 2026-12-19): 3.2 -> 2.56.
	{ name = "5-10 Boss", enemies = { Front = { "Boss", "Brute" }, Back = { "Spitter", "Slinger", "Slinger" } }, scale = 2.56, rewards = { gold = 2500, gems = 330, xp = 800, cores = 8 } },
}

-- Round limit for the third star, stage by stage (Earl, 2026-12-18: set per stage from the simulator).
-- Each is 25% above the median rounds a sim player on Auto needs when they first win the stage, at the
-- level they normally have by then. Rerun with `lune run tools/sim/round_limits` after balance changes.
-- Chapters 1 to 4 then loosened about 20% (at least +1 round) (Gabr, 2026-12-21).
local ROUND_LIMITS = {
	6, 8, 8, 8, 8, 11, 10, 10, 10, 14, -- chapter 1
	11, 14, 11, 14, 12, 17, 12, 14, 17, 22, -- chapter 2
	11, 12, 11, 12, 16, 11, 16, 16, 18, 17, -- chapter 3
	16, 16, 14, 17, 17, 14, 22, 17, 18, 17, -- chapter 4
	10, 14, 12, 10, 17, 14, 13, 13, 10, 10, -- chapter 5
}
-- Chapters 4 and 5 are a little harder than their scale numbers above: chapter 4 enemies x1.03, chapter 5 x1.06
-- (Gabr, 2026-12-19, D-177). Chapters 1 to 3 are 15% easier, to fit the balanced passives (Gabr, 2026-12-19).
-- Applies to health too. Tune here rather than in each stage.
local CHAPTER_HARDER = { 0.85, 0.85, 0.85, 1.03, 1.06 }

for i, stage in Campaign do
	stage.roundLimit = ROUND_LIMITS[i]
	local harder = CHAPTER_HARDER[math.ceil(i / 10)]
	if harder then
		stage.scale *= harder
		if stage.hpScale then
			stage.hpScale *= harder
		end
	end
end

return Campaign
