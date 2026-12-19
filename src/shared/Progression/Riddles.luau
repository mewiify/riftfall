--!strict
-- The Daily Challenge (called riddles in code): one preset puzzle fight a day, with a fixed team and fixed enemies, played with the
-- real battle engine. Smart Auto loses every riddle; the right choices win it. Plan task: riddles.
--
-- The riddles were found by `lune run tests/lune/riddle_search 30 7` and are checked by tests/riddles.luau, which
-- replays every `solution` (the choice at each decision: an ability number, or 0 for a basic attack)
-- and fails if it no longer wins. If a balance change breaks one, run the search again and swap it.
--
-- Progress is kept in the daily save (data.dailies.riddleDay), with Gabr's OK (2026-12-19).
-- Every number here is an example number.

local Dailies = require(script.Parent.Dailies)

local Riddles = {}

export type Layout = { Front: { string }, Back: { string } }
export type Riddle = {
	team: Layout,
	enemies: Layout,
	scale: number, -- enemy strength
	hint: string,
	solution: { number },
}

Riddles.POWER = 3 -- every riddle hero has this power (health and attack), whatever the player owns
Riddles.REWARD = { gems = 500, gold = 1000 } -- paid for the first win of each day

Riddles.LIST = {
	{ team = { Front = { "Guard", "FrostKnight" }, Back = { "Falconer", "Conductor" } }, enemies = { Front = { "Brute", "Shieldbearer" }, Back = { "Spitter" } }, scale = 5.10,
		hint = "Smart Auto loses this one. Think hard about your second choice: Frost Knight's.",
		solution = { 0, 1, 1, 0, 0, 2, 0, 1, 1, 1, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0 } },
	{ team = { Front = { "Mason" }, Back = { "Drummer", "StormCaller" } }, enemies = { Front = { "Brute", "Lurker" }, Back = { "Spitter" } }, scale = 3.75,
		hint = "Smart Auto loses this one. Think hard about your second choice: Storm Caller's.",
		solution = { 1, 0, 2, 0, 0, 0, 0 } },
	{ team = { Front = { "FrostKnight", "Mason" }, Back = { "Skater", "Timekeeper" } }, enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Mender", "Spitter" } }, scale = 3.60,
		hint = "Smart Auto loses this one. Think hard about your first choice: Timekeeper's.",
		solution = { 0, 1, 1, 2, 3, 0, 0, 1, 3, 1, 1 } },
	{ team = { Front = { "Guard", "Lancer" }, Back = { "Beekeeper", "Skater" } }, enemies = { Front = { "Grunt", "Brute" }, Back = {  } }, scale = 6.45,
		hint = "Smart Auto loses this one. Think hard about your second choice: Lancer's.",
		solution = { 1, 0, 1, 1, 1, 1, 1, 0, 0, 1, 0, 0, 1 } },
	{ team = { Front = { "FrostKnight" }, Back = { "Conductor", "Alchemist", "Brewer" } }, enemies = { Front = { "Shieldbearer", "Lurker" }, Back = { "Slinger", "Mender" } }, scale = 4.35,
		hint = "Smart Auto loses this one. Think hard about your third choice: Frost Knight's.",
		solution = { 0, 2, 0, 2, 1, 2, 0, 1, 0, 2, 0, 2 } },
	{ team = { Front = { "Brawler", "Duelist" }, Back = { "Tracker" } }, enemies = { Front = { "Brute" }, Back = { "Slinger", "Mender" } }, scale = 3.60,
		hint = "Smart Auto loses this one. Think hard about your second choice: Duelist's.",
		solution = { 1, 1, 0, 1, 2, 1, 0, 0, 1, 2, 0, 0, 0, 0, 0, 0, 0 } },
	{ team = { Front = { "Riftwalker" }, Back = { "Herbalist", "Pyre", "IceFisher" } }, enemies = { Front = { "Brute", "Shieldbearer" }, Back = { "Slinger", "Spitter" } }, scale = 3.90,
		hint = "Smart Auto loses this one. Think hard about your first choice: Pyre's.",
		solution = { 0, 1, 0, 1, 2, 1, 0, 0, 1, 1, 0, 1, 0, 1 } },
	{ team = { Front = { "Guard" }, Back = { "Stoker", "Lamplighter" } }, enemies = { Front = { "Grunt", "Brute" }, Back = {  } }, scale = 5.85,
		hint = "Smart Auto loses this one. Think hard about your first choice: Lamplighter's.",
		solution = { 0, 1, 1, 2, 1, 1, 1, 1, 2, 1, 1, 1, 0, 1, 2, 1 } },
	{ team = { Front = { "Lancer", "Duelist" }, Back = { "Pyre" } }, enemies = { Front = { "Brute", "Shieldbearer" }, Back = { "Slinger" } }, scale = 3.75,
		hint = "Smart Auto loses this one. Think hard about your first choice: Duelist's.",
		solution = { 1, 1, 0, 2, 0, 0, 0, 0, 1, 0, 2, 0, 0, 0, 0, 1, 0, 0 } },
	{ team = { Front = { "Guard" }, Back = { "StormCaller", "Baker" } }, enemies = { Front = { "Grunt", "Brute" }, Back = {  } }, scale = 4.80,
		hint = "Smart Auto loses this one. Think hard about your third choice: Guard's.",
		solution = { 1, 0, 1, 2, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0 } },
	{ team = { Front = { "Mason", "Duelist" }, Back = { "Alchemist", "Baker", "Lamplighter" } }, enemies = { Front = { "Grunt", "Brute" }, Back = { "Spitter" } }, scale = 6.15,
		hint = "Smart Auto loses this one. Think hard about your first choice: Duelist's.",
		solution = { 1, 0, 0, 2, 0, 2, 1, 1, 0, 0, 2, 0, 1, 0, 2, 1, 2, 0, 0, 1, 2, 0, 0, 0, 1, 0, 0, 0, 0, 0 } },
	{ team = { Front = { "Lancer" }, Back = { "Conductor", "Timekeeper" } }, enemies = { Front = { "Brute" }, Back = {  } }, scale = 6.45,
		hint = "Smart Auto loses this one. Think hard about your second choice: Lancer's.",
		solution = { 1, 1, 0, 0, 0, 0, 0, 0, 1, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 0, 0, 0, 0, 0, 0 } },
	{ team = { Front = { "Acrobat" }, Back = { "Timekeeper", "Baker" } }, enemies = { Front = { "Lurker" }, Back = { "Slinger", "Mender" } }, scale = 4.65,
		hint = "Smart Auto loses this one. Think hard about your second choice: Timekeeper's.",
		solution = { 1, 2, 1, 1, 1, 3, 1, 1, 1, 1, 1, 1, 1, 1 } },
	{ team = { Front = { "Mason" }, Back = { "Baker", "Tracker" } }, enemies = { Front = { "Lurker", "Grunt" }, Back = { "Spitter" } }, scale = 4.05,
		hint = "Smart Auto loses this one. Think hard about your third choice: Tracker's.",
		solution = { 1, 1, 0, 1, 1, 1, 1, 1, 0, 0, 0 } },
	{ team = { Front = { "Brawler", "Acrobat" }, Back = { "Stoker" } }, enemies = { Front = { "Grunt", "Lurker" }, Back = { "Slinger", "Spitter" } }, scale = 3.00,
		hint = "Smart Auto loses this one. Think hard about your first choice: Acrobat's.",
		solution = { 0, 0, 1, 1 } },
	{ team = { Front = { "FrostKnight" }, Back = { "Beekeeper", "Conductor" } }, enemies = { Front = { "Lurker", "Grunt" }, Back = { "Mender" } }, scale = 4.50,
		hint = "Smart Auto loses this one. Think hard about your second choice: Beekeeper's.",
		solution = { 0, 0, 2, 0, 1, 1, 0, 0, 1, 2, 2, 0, 1, 1, 0, 2, 1, 0, 0, 2, 0, 0, 2, 0, 0, 0 } },
	{ team = { Front = { "Duelist", "Lancer" }, Back = { "Beekeeper", "IceFisher", "Alchemist" } }, enemies = { Front = { "Grunt", "Shieldbearer" }, Back = { "Spitter" } }, scale = 7.50,
		hint = "Smart Auto loses this one. Think hard about your first choice: Duelist's.",
		solution = { 1, 2, 1, 0, 1, 0, 1, 0, 1, 0, 1, 2, 0, 1, 1, 1, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1 } },
	{ team = { Front = { "Riftwalker" }, Back = { "Alchemist", "Timekeeper", "Conductor" } }, enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Mender", "Spitter" } }, scale = 4.05,
		hint = "Smart Auto loses this one. Think hard about your first choice: Timekeeper's.",
		solution = { 3, 0, 2, 2, 1, 0, 2, 1, 2, 1, 2, 2, 2, 1, 1, 1, 1, 3, 2, 0, 2, 0, 0 } },
	{ team = { Front = { "FrostKnight" }, Back = { "Timekeeper", "Pyre" } }, enemies = { Front = { "Lurker" }, Back = { "Slinger" } }, scale = 6.45,
		hint = "Smart Auto loses this one. Think hard about your first choice: Timekeeper's.",
		solution = { 0, 0, 0, 1, 1, 0, 2, 3, 0, 0, 1, 0, 0, 1, 0, 0 } },
	{ team = { Front = { "Acrobat", "FrostKnight" }, Back = { "Drummer", "Lamplighter" } }, enemies = { Front = { "Shieldbearer", "Lurker" }, Back = {  } }, scale = 7.50,
		hint = "Smart Auto loses this one. Think hard about your second choice: Frost Knight's.",
		solution = { 1, 0, 2, 1, 1, 1, 1, 1, 2, 1, 0, 0, 1, 1, 0, 2, 0, 1, 1, 1, 1, 2, 1, 1, 1 } },
	{ team = { Front = { "Duelist" }, Back = { "Falconer", "Sniper" } }, enemies = { Front = { "Brute", "Shieldbearer" }, Back = { "Slinger", "Mender" } }, scale = 3.30,
		hint = "Smart Auto loses this one. Think hard about your first choice: Duelist's.",
		solution = { 0, 2, 2, 1, 0, 2, 0, 1, 2, 1, 2, 1, 2, 0 } },
	{ team = { Front = { "Lancer", "FrostKnight" }, Back = { "Brewer", "Bellringer" } }, enemies = { Front = { "Grunt", "Lurker" }, Back = { "Slinger" } }, scale = 5.55,
		hint = "Smart Auto loses this one. Think hard about your first choice: Bellringer's.",
		solution = { 0, 2, 1, 1, 1, 1, 1, 2, 0, 1, 0, 0, 0 } },
	{ team = { Front = { "FrostKnight" }, Back = { "Lamplighter", "Timekeeper" } }, enemies = { Front = { "Brute" }, Back = { "Spitter", "Slinger" } }, scale = 3.30,
		hint = "Smart Auto loses this one. Think hard about your first choice: Timekeeper's.",
		solution = { 3, 1, 0, 1, 1, 2, 2, 2, 2, 1, 1, 2, 1, 1, 3, 1, 0, 2, 2, 1, 1, 1, 0, 1, 3, 0, 1, 1, 2, 0, 1, 0, 1, 1, 2, 3, 1, 0, 1, 1, 2, 0, 1, 0, 1, 1, 2, 0, 0 } },
	{ team = { Front = { "Acrobat", "Duelist" }, Back = { "Puppeteer" } }, enemies = { Front = { "Shieldbearer" }, Back = { "Slinger" } }, scale = 5.25,
		hint = "Smart Auto loses this one. Think hard about your second choice: Duelist's.",
		solution = { 1, 1, 1, 2, 1, 1, 2, 0, 0, 1 } },
	{ team = { Front = { "Riftwalker" }, Back = { "Pyre", "Herbalist" } }, enemies = { Front = { "Shieldbearer", "Brute" }, Back = { "Mender" } }, scale = 3.90,
		hint = "Smart Auto loses this one. Think hard about your first choice: Pyre's.",
		solution = { 0, 1, 1, 2, 0, 0, 0, 0, 1, 0, 0 } },
	{ team = { Front = { "Brawler" }, Back = { "Timekeeper", "Baker" } }, enemies = { Front = { "Grunt" }, Back = { "Spitter", "Slinger" } }, scale = 3.90,
		hint = "Smart Auto loses this one. Think hard about your first choice: Timekeeper's.",
		solution = { 0, 0, 0, 1, 1, 3, 1, 0, 1, 0, 0, 0, 1, 0 } },
	{ team = { Front = { "Warden", "Lancer" }, Back = { "Timekeeper", "IceFisher" } }, enemies = { Front = { "Shieldbearer" }, Back = { "Slinger" } }, scale = 7.20,
		hint = "Smart Auto loses this one. Think hard about your first choice: Timekeeper's.",
		solution = { 3, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 2, 2, 0, 1, 0, 1, 0, 0, 0, 3, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 3, 0, 1, 1, 1, 0, 1 } },
	{ team = { Front = { "Acrobat", "Warden" }, Back = { "Alchemist", "Beekeeper", "Puppeteer" } }, enemies = { Front = { "Grunt", "Shieldbearer" }, Back = { "Mender", "Spitter" } }, scale = 6.00,
		hint = "Smart Auto loses this one. Think hard about your second choice: Alchemist's.",
		solution = { 1, 0, 1, 2, 0, 2, 0, 0, 1, 1, 1, 0, 2, 1, 2, 0, 0, 1 } },
	{ team = { Front = { "Mason", "Brawler" }, Back = { "Bellringer", "Conductor", "StormCaller" } }, enemies = { Front = { "Shieldbearer", "Grunt" }, Back = { "Mender" } }, scale = 6.60,
		hint = "Smart Auto loses this one. Think hard about your second choice: Storm Caller's.",
		solution = { 0, 2, 1, 2, 1, 0, 1, 2, 1, 2, 1, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } },
	{ team = { Front = { "Mason" }, Back = { "Conductor", "Skater" } }, enemies = { Front = { "Shieldbearer" }, Back = { "Mender", "Slinger" } }, scale = 4.05,
		hint = "Smart Auto loses this one. Think hard about your second choice: Conductor's.",
		solution = { 0, 1, 0, 0 } },
} :: { Riddle }

-- The riddle for a day number (Dailies.dayNumber). The 30 riddles take turns.
function Riddles.forDay(day: number): (number, Riddle)
	local index = day % #Riddles.LIST + 1
	return index, Riddles.LIST[index]
end

-- Battle options for a riddle: fixed power, no evolutions, and speed ties always go to the player,
-- so the same choices always give the same fight.
function Riddles.battleOptions(riddle: Riddle): { [string]: any }
	local mult = {}
	for _, row in { riddle.team.Front, riddle.team.Back } do
		for _, id in row do
			mult[id] = Riddles.POWER
		end
	end
	return { heroMult = mult, enemyScale = riddle.scale, tieFirst = "P" }
end

-- True the first time a day's riddle is won, and marks it; false after that, or for an older day.
function Riddles.claim(save: Dailies.Save, day: number): boolean
	if day > save.riddleDay then
		save.riddleDay = day
		return true
	end
	return false
end

-- True while the day's challenge can still be played: once its reward is claimed, it locks until the next day (Gabr's call).
function Riddles.canPlay(save: Dailies.Save, day: number): boolean
	return save.riddleDay < day
end

-- What the Rewards page shows.
function Riddles.view(save: Dailies.Save, now: number): { [string]: any }
	local day = Dailies.dayNumber(now)
	local index, riddle = Riddles.forDay(day)
	return {
		number = index,
		hint = riddle.hint,
		team = riddle.team,
		enemies = riddle.enemies,
		solved = save.riddleDay >= day,
		reward = Riddles.REWARD,
		resetIn = Dailies.secondsToReset(now),
	}
end

return Riddles
