-- Checks for src/shared/Progression/StageStars.luau and the campaign round limits. Run: lune run tests/lune/rules
local StageStars = require("../src/shared/Progression/StageStars")
local Campaign = require("../src/shared/Progression/Campaign")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Stars for one win
check("win only", StageStars.earned(2, 30, 10) == 1)
check("no loss", StageStars.earned(0, 30, 10) == 2)
check("in time", StageStars.earned(2, 10, 10) == 2)
check("all three", StageStars.earned(0, 9, 10) == 3)
check("no limit means no time star", StageStars.earned(0, 1, nil) == 2)
local goals = StageStars.goals(0, 11, 10)
check("goals", goals[1] and goals[2] and not goals[3])
check("one loss allowed", StageStars.earned(1, 30, 10) == 2 and StageStars.earned(2, 30, 10) == 1)
check("goal text follows the rule", StageStars.goalText(12):find("At most 1 hero lost") ~= nil)
StageStars.MAX_LOST = 0
check("strict rule", StageStars.earned(1, 30, 10) == 1)
check("strict goal text", StageStars.goalText(12) == "Win   •   No hero lost   •   Win within 12 rounds")
StageStars.MAX_LOST = 1

-- Every stage has a round limit, and chapters follow the stage names
for i, stage in Campaign do
	check("round limit " .. stage.name, type(stage.roundLimit) == "number" and stage.roundLimit >= 1)
	check("chapter " .. stage.name, StageStars.chapterOf(i) == tonumber(stage.name:match("^(%d+)%-")))
end

-- Chests: one per goal, every chapter has three, and 30 stars fills a chapter
check("chests reachable", StageStars.CHEST_STARS[3] <= 3 * StageStars.PER_CHAPTER)
for chapter = 1, StageStars.chapterOf(#Campaign) do
	local chests = StageStars.CHESTS[chapter]
	check("chests " .. chapter, chests ~= nil and #chests == #StageStars.CHEST_STARS)
	check("option A gems " .. chapter, chests[1].gems == 150 and chests[2].gems == 300 and chests[3].gems == 500)
end
local best = {}
for i = 11, 20 do
	best[StageStars.key(i)] = 3
end
best[StageStars.key(5)] = 2
check("chapter 2 total", StageStars.inChapter(best, 2, #Campaign) == 30)
check("chapter 1 total", StageStars.inChapter(best, 1, #Campaign) == 2)
check("chest key", StageStars.chestKey(2, 3) == "2-3")

if fails > 0 then
	error(fails .. " star checks failed")
end
print("stars: all checks passed")
