-- Checks for src/shared/Progression/WelcomeBack.luau (the welcome-back screen). Run: lune run tests/lune/rules
local WelcomeBack = require("../src/shared/Progression/WelcomeBack")
local Config = require("../src/shared/Progression/Config")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

local calm = { loading = false, tutorial = false, fighting = false, otherWindow = false }
local function moment(key: string): any
	local m = table.clone(calm)
	m[key] = true
	return m
end
local ready = { gold = 500, xp = 40, minutes = 90 }

-- Shows only with enough waiting and nothing else on screen
check("shows", WelcomeBack.shouldShow(ready, calm))
check("at threshold", WelcomeBack.shouldShow({ gold = 1, xp = 0, minutes = WelcomeBack.MIN_MINUTES }, calm))
check("short break", not WelcomeBack.shouldShow({ gold = 9, xp = 1, minutes = WelcomeBack.MIN_MINUTES - 1 }, calm))
check("zero", not WelcomeBack.shouldShow({ gold = 0, xp = 0, minutes = 0 }, calm))
for _, key in { "loading", "tutorial", "fighting", "otherWindow" } do
	check("blocked by " .. key, not WelcomeBack.shouldShow(ready, moment(key)))
end
-- Bad or missing data never shows it
check("nil", not WelcomeBack.shouldShow(nil, calm))
check("no minutes", not WelcomeBack.shouldShow({ gold = 5, xp = 5 } :: any, calm))
check("string minutes", not WelcomeBack.shouldShow({ gold = 5, xp = 5, minutes = "90" } :: any, calm))

-- Durations read naturally
check("min", WelcomeBack.duration(45) == "45 min")
check("hours", WelcomeBack.duration(120) == "2 h")
check("mixed", WelcomeBack.duration(185) == "3 h 5 min")
check("negative", WelcomeBack.duration(-3) == "0 min")

-- Cap note only once the timer is full
local capMinutes = math.floor(Config.AfkCapSeconds / 60)
check("not full", not WelcomeBack.full(capMinutes - 1))
check("full", WelcomeBack.full(capMinutes))
local full = WelcomeBack.lines({ gold = 9000, xp = 700, minutes = capMinutes })
check("full note", full.note:find("stop at") ~= nil)
local part = WelcomeBack.lines(ready)
check("part note", part.note:find("keep building") ~= nil)
check("earned", part.earned == "500 gold and 40 XP")
check("away", part.away == "Your heroes kept fighting for 1 h 30 min.")
for _, text in { part.title, part.away, part.earned, part.note, full.note } do
	check("filled " .. text, not text:find("%%[sd]") and not text:find("  "))
end

assert(fails == 0, fails .. " welcome-back check(s) failed")
print("welcome-back: all checks passed")
