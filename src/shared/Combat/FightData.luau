--!strict
-- The 4 combat-test fights (D-075). Fights 1-2 use the 3 starters (3 team slots),
-- fights 3-4 use a full team of 5 (2 front, 3 back).

export type Layout = { Front: { string }, Back: { string } }

export type Fight = {
	name: string,
	info: string,
	team: Layout,
	enemies: Layout,
}

local FightData: { Fight } = {
	{
		name = "Fight 1",
		info = "Your 3 starter heroes.",
		team = { Front = { "Guard" }, Back = { "Kindler", "Stoker" } },
		enemies = { Front = { "Grunt", "Grunt" }, Back = { "Slinger" } },
	},
	{
		name = "Fight 2",
		info = "Starters again. Tougher enemies.",
		team = { Front = { "Guard" }, Back = { "Kindler", "Stoker" } },
		enemies = { Front = { "Grunt", "Brute" }, Back = { "Slinger", "Slinger" } },
	},
	{
		name = "Fight 3",
		info = "Full team of 5.",
		team = { Front = { "Guard", "Warden" }, Back = { "Tracker", "Pyre", "Stoker" } },
		enemies = { Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger", "Grunt" } },
	},
	{
		name = "Fight 4: Mini-boss",
		info = "The mini-boss.",
		team = { Front = { "Guard", "Warden" }, Back = { "Tracker", "Pyre", "Stoker" } },
		enemies = { Front = { "Boss" }, Back = { "Slinger", "Slinger" } },
	},
}

return FightData
