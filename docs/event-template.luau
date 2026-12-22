--!strict
-- Template for a new event. Copy it to src/shared/Events/<Name>.luau and follow docs/EVENTS.md.
-- Every "TODO" and -1 must be replaced: the game and the tests refuse the file until then.
-- Prices, odds, rewards and dates need an OK from Earl or Gabr before they go in.

return {
	id = "TODO", -- the same as the file name, for example "Spring"

	-- UTC, for example os.time({ year = 2027, month = 3, day = 20, hour = 0 }). Leave both nil until the dates are approved.
	start = nil :: number?,
	finish = nil :: number?,

	save = { entry = "TODO", team = "TODO" }, -- names in TEMPLATE in PlayerData.luau

	currency = { name = "TODO", one = "TODO", many = "TODO", label = "TODO" }, -- "Snowflakes", "Snowflake", "Snowflakes", "Snowflakes"

	tower = {
		name = "TODO", -- "Winter Tower"
		floorName = "TODO", -- "Winter Floor"
		text = "TODO", -- one or two short sentences on the Events card
		color = Color3.fromRGB(255, 0, 255), -- TODO: card color
		icon = "Tower", -- a UIKit icon name

		unlockStage = -1, -- the campaign stage to clear first
		firstScale = -1, -- enemy strength on floor 1
		growth = -1, -- 1.025 = every floor 2.5% stronger
		bossScale = -1, -- strength factor for boss floors

		payPerFloor = -1, -- currency for every floor won
		bonusEvery = -1, -- every this many floors pays a bonus too
		bonusPer = -1, -- bonus = (floor / bonusEvery) x bonusPer: 5 and 500 make floor 10 pay 1,000 extra

		-- Optional: delete these three to keep the normal Tower's floor rules and pay no floor rewards.
		rules = { "TODO" } :: { string }?, -- rule ids from Progression/Tower.luau, used in turn on the rule floors
		milestones = { { floor = -1, gems = -1 } } :: { { floor: number, gems: number?, gold: number?, cores: number? } }?, -- paid once per event
		everyFloorAfter = { floor = -1, gems = -1, gold = -1 } :: { floor: number, gems: number?, gold: number?, cores: number? }?, -- each floor above `floor` pays this once per event
	},

	banner = {
		name = "TODO", -- "Frostfall Banner"
		text = "TODO", -- one short sentence on the Events card
		color = Color3.fromRGB(255, 0, 255), -- TODO: card and button color
		icon = "Summon",
		heroKind = "TODO", -- "a winter event hero"
		heroCaption = "TODO", -- "Winter Mythic"
		noHero = "TODO", -- "The winter Mythic is not in the game yet"

		pullCost = -1,
		tenPullCost = -1,
		-- The chance of an event hero goes in Progression/SummonTable.luau.
		heroes = {} :: { string }, -- HeroData ids with event = true
		featured = {} :: { string }?, -- normal heroes the other pulls give more often, one per rarity; may be left out
	},
}
