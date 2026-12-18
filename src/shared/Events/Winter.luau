--!strict
-- Winter event: the Winter Tower and its Christmas banner (D-138). Data only; how to make a new event: docs/EVENTS.md.
-- Approved by Earl 2026-12-17: endless tower, heroes heal between floors, a loss ends the run but bells are
-- kept, no pity on the banner. The rules themselves are in Progression/EventTower.luau.
-- Every number below is a placeholder to tune in playtests.

local Tower = require(script.Parent.Parent.Progression.Tower)

return {
	id = "Winter",

	-- When the event runs, for example os.time({ year = 2026, month = 12, day = 20, hour = 0 }) (UTC).
	-- nil = not scheduled: only Studio can play it.
	start = nil :: number?,
	finish = nil :: number?,

	-- Where progress is saved (PlayerData.luau). Never change these once players have the event.
	save = { entry = "winter", team = "winterTeam" },

	-- name: the full name; one and many: in a sentence; label: in front of a number.
	currency = { name = "Christmas bells", one = "bell", many = "bells", label = "Bells" },

	tower = {
		name = "Winter Tower",
		floorName = "Winter Floor",
		text = "Climb forever. Higher floors pay more Christmas bells. Lose and start again.",
		color = Color3.fromRGB(53, 95, 144), -- UIKit blue
		icon = "Tower",

		unlockStage = Tower.UNLOCK_STAGE, -- placeholder: opens with the normal Tower
		-- Tuned 2026-12-17 (Earl: almost-maxed heroes should be a soft requirement) with tools/sim/winter_sweep.luau,
		-- 6,000 random teams: level 10 teams clear 0-1 floors, level 20 3-star about 6, level 28 4-star about 17,
		-- maxed about 19-24.
		firstScale = 4.0, -- enemy strength on floor 1 (the normal Tower starts at 1.1)
		growth = 1.025, -- each floor is 2.5% stronger than the one before (exponential)
		bossScale = 0.55, -- the boss enemy is already much tougher, same as the Tower

		payFirst = 5, -- bells for floor 1
		payPerFloor = 1, -- extra bells for each floor above 1
		bossPayMult = 2, -- boss floors pay double
	},

	banner = {
		name = "Christmas Banner",
		text = "Spend bells for a chance at the winter Mythic.",
		color = Color3.fromRGB(102, 81, 142), -- UIKit purple
		icon = "Summon",
		heroKind = "a winter event hero", -- "Each pull has a 0.5% chance at ..."
		heroCaption = "Winter Mythic", -- under the hero's card
		noHero = "The winter Mythic is not in the game yet", -- shown while no hero below is in HeroData

		pullCost = 100,
		tenPullCost = 1000,
		chance = 0.5, -- percent per pull to get an event hero; otherwise a normal summon
		-- Event heroes (event = true in HeroData, so they never come from normal summons). Ids not in
		-- HeroData yet are skipped, so listing a hero before it is built is safe.
		heroes = { "SnowglobeKeeper" },
	},
}
