--!strict
-- The update log players can read in the game (News button), newest first.
-- With every update players should know about, add an entry at the top. Keep each line short.

export type Entry = { date: string, title: string, lines: { string } }

local LOG: { Entry } = {
	{
		date = "December 27, 2026",
		title = "Auto next skips the story",
		lines = {
			"With Auto next on, campaign fights start without story scenes. Read them any time in the Codex, under Archive.",
		},
	},
	{
		date = "December 25, 2026",
		title = "See a passive at every star",
		lines = {
			"Tap a hero's passive to see its numbers at 1 to 5 stars. Tap a star to read the passive at that star.",
		},
	},
	{
		date = "December 25, 2026",
		title = "New evolutions for every role",
		lines = {
			"A 5-star hero now picks one evolution made for its role, with 2 or 3 to choose from.",
			"DPS: Power or Damage over time. Tanks: Health, Tough or Bodyguard. Healers: Strong heals or Overflow.",
			"Supports: Stronger effects, Quick or Extra target. Changing your pick is always free.",
			"Already evolved a hero? You don't pay again: open its page and choose a new evolution.",
		},
	},
	{
		date = "December 22, 2026",
		title = "Stars make passives stronger",
		lines = {
			"Every star now also makes that hero's passive stronger. Read the new numbers on their page in Units.",
			"Enemy heroes in Duo Tower get this too, from floor 21.",
			"Falconer's Keen Talons evolution now gives 80% bonus damage against Marked enemies, up from 60%.",
		},
	},
	{
		date = "December 22, 2026",
		title = "A handier Units page",
		lines = {
			"Tap the heart on a hero's card to keep that hero at the top of your Units list.",
			"Your campaign party shows the enemies of your next stage. Tap one to read what it does.",
			"Rift Pass owners can keep 3 saved teams for every mode.",
		},
	},
	{
		date = "December 20, 2026",
		title = "Two Mythics reworked",
		lines = {
			"Snowglobe Keeper now guards her team with globes and Shields, and Riftwalker spreads and spends enemy debuffs.",
		},
	},
	{
		date = "December 19, 2026",
		title = "Hero balance",
		lines = {
			"Health, attack and abilities changed for almost every hero, so many more teams are worth playing.",
			"17 heroes have a new or extra passive. Read it on their page in Units.",
			"Beekeeper heals allies with Poison. Ice Fisher Marks enemies when their Chill runs out.",
			"Snowglobe Keeper calls a blizzard every 4th time your team Chills an enemy.",
			"Duelist strikes back for your whole front row, once per turn.",
			"Enemies in chapters 1 to 3 and the last campaign boss are weaker.",
			"Two Mythic heroes in one team now weaken each other by 25% (it was 15%).",
		},
	},
	{
		date = "December 17, 2026",
		title = "A smoother start",
		lines = {
			"The first battle now starts in the middle of a fight. Find out where you landed.",
			"New heroes join your party right away when it has an empty slot.",
			"When a new party slot opens, your strongest unused hero fills it.",
			"Every summoned hero gets a reveal, best first. Tap for the next one.",
			"Auto and battle speed stay the way you left them.",
			"Enter codes under News.",
			"An arrow shows new players where to go after their first summon.",
			"Damage numbers stay on screen longer.",
			"Read a hero's story from their page in Units.",
			"Drag and drop heroes to build your party.",
		},
	},
}

return LOG
