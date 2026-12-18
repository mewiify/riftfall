--!strict
-- The update log players can read in the game (News button), newest first.
-- With every update players should know about, add an entry at the top. Keep each line short.

export type Entry = { date: string, title: string, lines: { string } }

local LOG: { Entry } = {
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
