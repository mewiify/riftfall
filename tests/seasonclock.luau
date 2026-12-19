-- Checks for src/shared/Progression/SeasonClock.luau, the Tower season countdown (Update 1). Run: lune run tests/lune/rules
local SeasonClock = require("../src/shared/Progression/SeasonClock")
local DuoTower = require("../src/shared/Progression/DuoTower")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

check("days", SeasonClock.format(3 * 86400 + 4 * 3600 + 59) == "3d 4h")
check("hours", SeasonClock.format(5 * 3600 + 12 * 60 + 30) == "5h 12m")
check("minutes", SeasonClock.format(8 * 60 + 59) == "8m")
check("seconds", SeasonClock.format(42) == "under 1m")
check("past is zero", SeasonClock.format(-5) == "under 1m")
check("whole days", SeasonClock.format(2 * 86400) == "2d 0h")

local start = DuoTower.SEASON_START
DuoTower.SEASON_START = nil
check("preseason has no countdown", SeasonClock.text(1e9) == nil)
DuoTower.SEASON_START = 1000000
local length = DuoTower.SEASON_DAYS * 86400
check("before launch has no countdown", SeasonClock.text(999999) == nil)
check("first second of season 1", SeasonClock.text(1000000) == "Resets in " .. SeasonClock.format(length))
check("one day left", SeasonClock.text(1000000 + length - 86400) == "Resets in 1d 0h")
check("season 2 counts again", SeasonClock.text(1000000 + length + 3600) == "Resets in " .. SeasonClock.format(length - 3600))
check("fractional server time", SeasonClock.text(1000000.75) == SeasonClock.text(1000000))
DuoTower.SEASON_START = start

if fails > 0 then
	error(fails .. " season clock checks failed")
end
print("season clock: all checks passed")
