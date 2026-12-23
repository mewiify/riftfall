--!strict
-- Winter event: the Winter Tower and its Frostfall banner (D-138). Data only; how to make a new event: docs/EVENTS.md.
-- Approved by Earl 2026-12-17: endless tower, heroes heal between floors, a loss ends the run but Snowflakes are
-- kept, no pity on the banner. The rules themselves are in Progression/EventTower.luau.
-- Every number below is a placeholder to tune in playtests.

return {
	id = "Winter",

	-- When the event runs, in UTC seconds: January 10 to the end of January 24, 2027, US Eastern time (Earl,
	-- 2026-12-22: a launch event without Christmas). Live config can still move both (docs/EVENTS.md).
	start = 1799557200 :: number?, -- 2027-01-10 05:00 UTC
	finish = 1800853200 :: number?, -- 2027-01-25 05:00 UTC

	-- Where progress is saved (PlayerData.luau). Never change these once players have the event.
	save = { entry = "winter", team = "winterTeam" },

	-- name: the full name; one and many: in a sentence; label: in front of a number.
	currency = { name = "Snowflakes", one = "Snowflake", many = "Snowflakes", label = "Snowflakes" }, -- Earl, 2026-12-22

	tower = {
		name = "Winter Tower",
		floorName = "Winter Floor",
		text = "Climb forever. Higher floors pay more Snowflakes. Lose and start again.",
		color = Color3.fromRGB(53, 95, 144), -- UIKit blue
		icon = "Tower",

		unlockStage = 30, -- Gabr 2026-12-20: opens at 4-1 (3-10 cleared)
		-- Gabr 2026-12-19: the best team should reach about floor 60-65. Retuned with tests/lune/winter_floors.luau
		-- and tools/sim/winter_sweep.luau (the best possible maxed team reaches floor 60, also when 10% weaker or
		-- stronger). 1,600 random teams (median best floor): level 20 3-star 9, level 25 3-star 17, level 28 4-star 28,
		-- maxed 35. Before: growth 1.025, maxed about 19-24 (D-153).
		firstScale = 4.0, -- enemy strength on floor 1 (the normal Tower starts at 1.1)
		growth = 1.0165, -- each floor is 1.65% stronger than the one before (exponential)
		bossScale = 0.55, -- the boss enemy is already much tougher, same as the Tower

		-- Gabr 2026-12-20: 100 Snowflakes a floor, and every 5th floor (floor / 5) x 500 more, every climb. A 10-pull is
		-- 1,000 Snowflakes, so a first climb to floor 5 pays one.
		payPerFloor = 100,
		bonusEvery = 5,
		bonusPer = 500,

		-- Rule floors (every 5th) take these in order, then start over: floor 5 Cold start, floor 10 Shielded, and so
		-- on. Winter-themed picks from the normal Tower's rules. Claude's default, waiting for the team's OK.
		rules = { "Chilled", "Shielded", "ChillProof", "Swift", "HalfHealing" },

		-- Paid once per event, the first time a player clears the floor. Gabr 2026-12-19: 10,000 Gems and 25 Rift
		-- Cores in all up to floor 50. The split between floors is Claude's example for the balancer.
		milestones = {
			{ floor = 5, gems = 300 },
			{ floor = 10, gems = 500, cores = 2 },
			{ floor = 15, gems = 600 },
			{ floor = 20, gems = 700, cores = 4 },
			{ floor = 25, gems = 800 },
			{ floor = 30, gems = 1000, cores = 5 },
			{ floor = 35, gems = 1200 },
			{ floor = 40, gems = 1400, cores = 6 },
			{ floor = 45, gems = 1500 },
			{ floor = 50, gems = 2000, cores = 8 },
		},
		-- Gabr 2026-12-19: every floor past 50 pays Gems and Gold, also once per event. Amounts are Claude's example.
		everyFloorAfter = { floor = 50, gems = 200, gold = 1500 },
	},

	banner = {
		name = "Frostfall Banner",
		text = "Spend Snowflakes for a chance at the winter Mythic.",
		color = Color3.fromRGB(102, 81, 142), -- UIKit purple
		icon = "Summon",
		heroKind = "a winter event hero", -- "Each pull has a 0.5% chance at ..."
		heroCaption = "Winter Mythic", -- under the hero's card
		noHero = "The winter Mythic is not in the game yet", -- shown while no hero below is in HeroData

		pullCost = 100,
		tenPullCost = 1000,
		-- The chance of an event hero is in Progression/SummonTable.luau.
		-- Event heroes (event = true in HeroData, so they never come from normal summons). Ids not in
		-- HeroData yet are skipped, so listing a hero before it is built is safe.
		heroes = { "SnowglobeKeeper" },
		-- Normal heroes the banner's other pulls give more often, one per rarity (Earl, 2026-12-22).
		featured = { "FrostKnight", "IceFisher" },
	},
}
