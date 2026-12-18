--!strict
-- Stage stars and chapter chests (Earl approved, 2026-12-18: round limits from the simulator, chest option A).
-- Each campaign stage gives up to 3 stars, one for each goal met in a single win:
--   1. win the stage
--   2. win with no hero lost
--   3. win within the stage's round limit (Campaign.luau, roundLimit)
-- The best result per stage is saved. Each chapter has chests at 10, 20 and 30 stars, each claimed once.
-- Chest gold and Rift Cores are placeholders; the gems are option A (150, 300 and 500).

local StageStars = {}

StageStars.PER_CHAPTER = 10 -- stages in a chapter
StageStars.CHEST_STARS = { 10, 20, 30 } -- stars needed for chest 1, 2 and 3 of a chapter
-- Heroes a win may lose and still earn the second star. 0 = "no hero lost" (as built); 1 = "at most one hero lost".
-- Waiting on Earl (2026-12-18): keep it strict, allow one, or open the last chest at 25 stars (CHEST_STARS above).
StageStars.MAX_LOST = 0

export type Chest = { gems: number, gold: number, cores: number }

-- CHESTS[chapter][chest]. Gold and cores grow with the chapter, like stage rewards do.
StageStars.CHESTS = {} :: { { Chest } }
for chapter = 1, 5 do
	StageStars.CHESTS[chapter] = {
		{ gems = 150, gold = 500 * chapter, cores = chapter },
		{ gems = 300, gold = 1000 * chapter, cores = 2 * chapter },
		{ gems = 500, gold = 2000 * chapter, cores = 3 * chapter },
	}
end

function StageStars.chapterOf(stage: number): number
	return (stage - 1) // StageStars.PER_CHAPTER + 1
end

-- Stars for one win. lost = heroes down at the end, rounds = rounds the fight took.
function StageStars.earned(lost: number, rounds: number, roundLimit: number?): number
	return 1 + (if lost <= StageStars.MAX_LOST then 1 else 0) + (if roundLimit and rounds <= roundLimit then 1 else 0)
end

-- Which goals one win met, for the results screen: { win, noLoss, inTime }.
function StageStars.goals(lost: number, rounds: number, roundLimit: number?): { boolean }
	return { true, lost <= StageStars.MAX_LOST, roundLimit ~= nil and rounds <= roundLimit }
end

-- The three goals as players read them, for the stage card.
function StageStars.goalText(roundLimit: number?): string
	local keep = if StageStars.MAX_LOST == 0 then "No hero lost" else "At most " .. StageStars.MAX_LOST .. " hero" .. (if StageStars.MAX_LOST == 1 then "" else "es") .. " lost"
	return "Win   •   " .. keep .. "   •   Win in " .. (if roundLimit then tostring(roundLimit) else "?") .. " rounds"
end

-- Saved stars use string keys ("12"), because a data store cannot save a list with gaps.
function StageStars.key(stage: number): string
	return tostring(stage)
end

function StageStars.chestKey(chapter: number, chest: number): string
	return chapter .. "-" .. chest
end

-- Total stars in a chapter. best = the saved { [stage key] = stars }.
function StageStars.inChapter(best: { [string]: number }, chapter: number, stageCount: number): number
	local total = 0
	local first = (chapter - 1) * StageStars.PER_CHAPTER + 1
	for stage = first, math.min(first + StageStars.PER_CHAPTER - 1, stageCount) do
		total += best[StageStars.key(stage)] or 0
	end
	return total
end

return StageStars
