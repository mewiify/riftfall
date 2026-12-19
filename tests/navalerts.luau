-- Checks for src/shared/Progression/NavAlerts.luau, the dots on the hub menu (Update 1). Run: lune run tests/lune/rules
local NavAlerts = require("../src/shared/Progression/NavAlerts")
local StageStars = require("../src/shared/Progression/StageStars")
local Config = require("../src/shared/Progression/Config")
local Rules = require("../src/shared/Progression/Rules")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Star-ups: copies alone for the first stars, gold too from there on. Costs come from Rules, so these
-- checks follow the star cost table (#176) as well as the older Config numbers.
local per = Rules.starCost({ stars = 1, dupes = 0 } :: any) :: number
check("no copies, no dot", NavAlerts.starUps({ { id = "Guard", stars = 1, dupes = 0 } }, 0) == 0)
check("copies give a star-up", NavAlerts.starUps({ { id = "Guard", stars = 1, dupes = per } }, 0) == 1)
check("map works too", NavAlerts.starUps({ Guard = { stars = 1, dupes = per } }, 0) == 1)
local goldStar = 1 -- the first star level whose next star costs gold
while (Rules.starGoldCost({ stars = goldStar, dupes = 0 } :: any) or 1) == 0 do
	goldStar += 1
end
check("no gold, no paid star-up", NavAlerts.starUps({ { id = "Guard", stars = goldStar, dupes = 99 } }, 0) == 0)
check("gold pays it", NavAlerts.starUps({ { id = "Guard", stars = goldStar, dupes = 99 } }, 10 ^ 9) >= 1)
check("max stars, no dot", NavAlerts.starUps({ { id = "Guard", stars = Config.MaxStars, dupes = 99 } }, 10 ^ 9) == 0)
local hero = { id = "Guard", stars = 1, dupes = per }
NavAlerts.starUps({ hero }, 0)
check("the state is not changed", hero.stars == 1 and hero.dupes == per)

-- Chests: earned and not opened
local stages = {}
for stage = 1, StageStars.PER_CHAPTER do
	stages[StageStars.key(stage)] = 1 -- 10 stars in chapter 1
end
local count = 2 * StageStars.PER_CHAPTER
check("first chest ready", NavAlerts.chestsReady({ stages = stages, chests = {} }, count) == 1)
check("opened chest, no dot", NavAlerts.chestsReady({ stages = stages, chests = { [StageStars.chestKey(1, 1)] = true } }, count) == 0)
check("nothing earned", NavAlerts.chestsReady({ stages = {}, chests = {} }, count) == 0)
check("no save yet", NavAlerts.chestsReady(nil, count) == 0)
for stage = 1, StageStars.PER_CHAPTER do
	stages[StageStars.key(stage)] = 3
end
check("full chapter, three chests", NavAlerts.chestsReady({ stages = stages, chests = {} }, count) == #StageStars.CHEST_STARS)

-- Expeditions: back once their time is up
local away = { { ends = 100 }, { ends = 200 } }
check("none back yet", NavAlerts.expeditionsBack(away, 50) == 0)
check("one back", NavAlerts.expeditionsBack(away, 100) == 1)
check("both back", NavAlerts.expeditionsBack(away, 500) == 2)
check("nobody away", NavAlerts.expeditionsBack(nil, 500) == 0)

-- The whole menu
local state = {
	gold = 0,
	heroes = { { id = "Guard", stars = 1, dupes = per } },
	stageStars = { stages = stages, chests = {} },
	stageCount = count,
	expeditionsOpen = true,
	expeditions = { away = away },
}
local dots = NavAlerts.compute(state, 500)
check("all three dots", dots.units == true and dots.campaign == true and dots.modes == true)
state.expeditionsOpen = false
check("closed expeditions, no dot", NavAlerts.compute(state, 500).modes == nil)
local quiet = NavAlerts.compute({ gold = 0, heroes = {}, stageStars = { stages = {}, chests = {} }, stageCount = count, expeditionsOpen = true, expeditions = { away = {} } }, 500)
check("nothing waiting", next(quiet) == nil)
check("empty state is safe", next(NavAlerts.compute({}, 0)) == nil)

if fails > 0 then
	error(fails .. " menu dot checks failed")
end
print("menu dots: all checks passed")
