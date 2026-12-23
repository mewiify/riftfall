-- Checks live event config (Events.setLive, docs/EVENTS.md): dates from the Creator Hub turn the event on only between
-- them, wrong entries are refused with a reason, and removing the entry goes back to what shipped.
-- Part of `lune run tests/lune/rules`.
local Game = require("./roblox")("tests/lune/Game.luau")
local Events, EventTower = Game.Events, Game.EventTower
local Winter = Events.get("Winter")
local shipped = {
	start = Winter.start,
	finish = Winter.finish,
	heroes = table.clone(Winter.banner.heroes),
	pullCost = Winter.banner.pullCost,
	milestones = #(Winter.tower.milestones or {}),
	afterGems = Winter.tower.everyFloorAfter and Winter.tower.everyFloorAfter.gems,
}

-- The launch event (Earl 2026-12-22): January 10 to the end of January 24, 2027, US Eastern time.
assert(Winter.start == Events.parseTime("2027-01-10 05:00") and Winter.finish == Events.parseTime("2027-01-25 05:00"))

-- News lists the running event by itself, first, and only while it runs.
local LiveNews = require("../../src/shared/Progression/LiveNews")
local function news(raw, now)
	return LiveNews.withRunning(LiveNews.clean(raw, now), Events.active(now)).events
end
local first, last = Winter.start :: number, Winter.finish :: number
assert(#news(nil, first - 1) == 0 and #news(nil, first) == 1 and #news(nil, last - 1) == 1 and #news(nil, last) == 0)
local shown = news({ events = { { title = "Double gold" } } }, first)
assert(#shown == 2 and shown[1].title == "Winter Tower and Frostfall Banner" and shown[2].title == "Double gold")
assert(shown[1].ends == os.date("%Y-%m-%d", last - 1), "the last day, in the player's time")
local own = news({ events = { { title = "Frostfall Banner is here" } } }, first)
assert(#own == 1 and own[1].title == "Frostfall Banner is here", "the team's own entry replaces it")
local many = {}
for i = 1, LiveNews.MAX_EVENTS do
	many[i] = { title = `Event {i}` }
end
assert(#news({ events = many }, first) == LiveNews.MAX_EVENTS and news({ events = many }, first)[1].ends)

-- Dates
assert(Events.parseTime("2026-12-21") == 1797811200, "midnight UTC")
assert(Events.parseTime("2026-12-21 18:30") == 1797811200 + 18 * 3600 + 30 * 60)
assert(Events.parseTime("2026-12-21T18:30:00Z") == Events.parseTime("2026-12-21 18:30"))
assert(Events.parseTime(1797811200) == 1797811200)
assert(Events.parseTime("2024-02-29") ~= nil and Events.parseTime("2026-02-29") == nil, "leap days")
for _, bad in { "2026-13-01", "2026-12-32", "21/12/2026", "2026-12-21 25:00", "tomorrow", -5, 1.5, true } do
	assert(Events.parseTime(bad) == nil, `{tostring(bad)} is not a date`)
end

-- The event is off outside its live dates, and on between them.
local start, finish = Events.parseTime("2026-12-21") :: number, Events.parseTime("2027-01-11") :: number
local problems = Events.setLive({ Winter = { start = "2026-12-21", finish = "2027-01-11" } })
assert(#problems == 0, table.concat(problems, "\n"))
assert(Winter.start == start and Winter.finish == finish)
assert(Events.active(start - 1) == nil and not EventTower.open(Winter, start - 1, false), "off before the start")
assert(Events.active(start) == Winter and EventTower.open(Winter, start, false), "on at the start")
assert(Events.active(finish - 1) == Winter, "on until the finish")
assert(Events.active(finish) == nil and not EventTower.open(Winter, finish, false), "off from the finish")

-- Banner heroes, costs and floor rewards
problems = Events.setLive({ Winter = {
	heroes = { "SnowglobeKeeper" }, pullCost = 80, tenPullCost = 800,
	milestones = { { floor = 3, gems = 50 } }, everyFloorAfter = { floor = 40, gold = 900 },
} })
assert(#problems == 0, table.concat(problems, "\n"))
assert(Winter.banner.pullCost == 80 and EventTower.pullCost(Winter, 10) == 800 and Winter.tower.milestones[1].floor == 3)
assert(Winter.tower.everyFloorAfter.floor == 40 and EventTower.nextMilestone(Winter, 45).gold == 900)
assert(Winter.start == shipped.start, "a field left out goes back to what shipped")

-- Wrong entries: refused whole, the event keeps what shipped, and the reason names the field.
local function refused(live, ...)
	Events.setLive({ Winter = { pullCost = 80 } })
	local found = Events.setLive(live)
	assert(#found > 0, "this live config should be refused: " .. table.concat({ ... }, ", "))
	local text = table.concat(found, "\n")
	for _, word in { ... } do
		assert(string.find(text, word, 1, true), `the problem should mention "{word}": {text}`)
	end
	assert(Winter.banner.pullCost == shipped.pullCost and Winter.start == shipped.start, "a refused entry keeps what shipped")
end
refused({ Winter = { start = "2027-02-01" } }, "events.Winter", "finish must be later") -- after the shipped finish
refused({ Winter = { start = "2027-01-11", finish = "2026-12-21" } }, "finish must be later")
refused({ Winter = { start = "soon", finish = "2027-01-11" } }, "start", "not a date")
refused({ Winter = { heroes = { "Guard" } } }, "Guard needs event = true")
refused({ Winter = { heroes = { "Krampus" } } }, "Krampus")
refused({ Winter = { pullCost = 0 } }, "banner.pullCost")
refused({ Winter = { milestones = { { floor = 5 } } } }, "pays nothing")
refused({ Winter = { everyFloorAfter = { floor = 10, gems = 5 } } }, "everyFloorAfter.floor")
refused({ Winter = { growth = 2 } }, "unknown field growth")
refused({ Winter = "on" }, "must be a table")
refused({ Spring = { pullCost = 5 } }, "events.Spring", "no event with that id")

-- No entry at all: back to what shipped.
assert(#Events.setLive(nil) == 0)
assert(Winter.start == shipped.start and Winter.finish == shipped.finish and Winter.banner.pullCost == shipped.pullCost)
assert(#Winter.banner.heroes == #shipped.heroes and #(Winter.tower.milestones or {}) == shipped.milestones)
assert((Winter.tower.everyFloorAfter and Winter.tower.everyFloorAfter.gems) == shipped.afterGems)
print("Live event config checks passed")
