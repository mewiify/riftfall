-- Checks the practice fight rules on the Units page (src/shared/Progression/Practice.luau): restart,
-- swap team and change enemy, with no rewards. An error means a rule broke.
-- Run without Studio: `lune run tests/lune/rules` in the repo folder.
-- The numbers here are examples. The real stage and hero values come from the game data.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Progression.Config)
local Campaign = require(Shared.Progression.Campaign)
local Rules = require(Shared.Progression.Rules)
local HeroData = require(Shared.Combat.HeroData)
local BattleEngine = require(Shared.Combat.BattleEngine) :: any
local Practice = require(Shared.Progression.Practice)

local function check(ok: any, message: string)
	if not ok then
		error("practice: " .. message, 2)
	end
end

local function hero(id: string, level: number, stars: number): any
	local h = { id = id, level = level, stars = stars }
	h.mult = Rules.multiplier(h)
	return h
end

-- Example heroes: the three starters and two more, so a full team of 5 fits (2 front, 3 back).
local FRONT = { "Guard", "Warden" }
local BACK = { "Herbalist", "Stoker", "Tracker" }
for _, id in { FRONT[1], FRONT[2], BACK[1], BACK[2], BACK[3] } do
	check(HeroData[id], "example hero " .. id .. " is missing")
end
local function owned(level: number, stars: number): any
	local out = {}
	for _, id in { FRONT[1], FRONT[2], BACK[1], BACK[2], BACK[3] } do
		out[id] = hero(id, level, stars)
	end
	return out
end
local FULL = { Front = { FRONT[1], FRONT[2] }, Back = { BACK[1], BACK[2], BACK[3] } }
local count = #Campaign

-- Enemy choices: the dummies and every stage already cleared, and nothing else --------------

local list = Practice.choices(1, false)
check(#list == 1 and list[1].id == Practice.DUMMIES, "a new player can only pick the dummies")
list = Practice.choices(4, false) -- stages 1-3 cleared, 1-4 is next
check(#list == 4, "three cleared stages plus the dummies, got " .. #list)
check(list[1].id == Practice.DUMMIES and list[2].id == 1 and list[4].id == 3, "dummies first, then stages in order")
check(list[2].name == "Stage " .. Campaign[1].name, "stage choices are named after the stage")
list = Practice.choices(count, true)
check(#list == count + 1, "after the campaign every stage can be practiced")
list = Practice.choices(count + 40, false) -- a broken save cannot open stages that don't exist
check(#list == count + 1, "never more stages than the campaign has")

-- Bad picks fall back to the dummies (the picker could send anything) ------------------------
check(Practice.enemy(nil, 5, false) == Practice.DUMMIES, "no pick: dummies")
check(Practice.enemy("3", 5, false) == Practice.DUMMIES, "a string: dummies")
check(Practice.enemy({}, 5, false) == Practice.DUMMIES, "a table: dummies")
check(Practice.enemy(0 / 0, 5, false) == Practice.DUMMIES, "NaN: dummies")
check(Practice.enemy(math.huge, 5, false) == Practice.DUMMIES, "infinity: dummies")
check(Practice.enemy(2.5, 5, false) == Practice.DUMMIES, "a fraction: dummies")
check(Practice.enemy(-1, 5, false) == Practice.DUMMIES, "below 1: dummies")
check(Practice.enemy(5, 5, false) == Practice.DUMMIES, "the next stage is not cleared yet: dummies")
check(Practice.enemy(count + 1, count, true) == Practice.DUMMIES, "past the last stage: dummies")
check(Practice.enemy(4, 5, false) == 4, "a cleared stage is kept")
check(Practice.enemy(count, count, true) == count, "the last stage once the campaign is done")
check(Practice.enemy(Practice.DUMMIES, 5, false) == Practice.DUMMIES, "dummies stay dummies")

-- Teams: cleaned, never trusted ------------------------------------------------------------
local mine = owned(1, 1)
local t = Practice.team({ Front = {}, Back = {} }, mine, 5)
check(#t.Front + #t.Back == 0, "an empty team stays empty")
check(Practice.start(t, mine, 5, Practice.DUMMIES, 1, false) == nil, "an empty team does not start a fight")
check(Practice.start(nil, mine, 5, Practice.DUMMIES, 1, false) == nil, "no team does not start a fight")
check(Practice.start("team", mine, 5, Practice.DUMMIES, 1, false) == nil, "a string team does not start a fight")
t = Practice.team({ Front = { FRONT[1], "NotAHero", 7 }, Back = { BACK[1], BACK[1], "Pyre" } }, mine, 5)
check(#t.Front == 1 and t.Front[1] == FRONT[1], "unknown, unowned and non-text heroes are dropped from the front")
check(#t.Back == 1 and t.Back[1] == BACK[1], "a hero twice and an unowned hero are dropped from the back")
t = Practice.team({ Front = { FRONT[1] }, Back = { FRONT[1] } }, mine, 5)
check(#t.Front + #t.Back == 1, "one hero cannot stand in both rows")
t = Practice.team({ Front = { FRONT[1], FRONT[2], BACK[1] }, Back = {} }, mine, 5)
check(#t.Front == Rules.MAX_FRONT, "no more than " .. Rules.MAX_FRONT .. " in the front row")
t = Practice.team(FULL, mine, 3)
check(#t.Front + #t.Back == 3, "no more heroes than the player's team slots")
check(Rules.validTeam(t, mine, 3), "a cleaned team is always a team the game accepts")
t = Practice.team(FULL, mine, 5)
check(#t.Front == 2 and #t.Back == 3, "a full valid team is kept as it is")
check(t ~= FULL and t.Front ~= FULL.Front, "the cleaned team is a copy, so the page's draft is never changed")

-- A full team of max level, max star heroes fights every enemy choice to a finish -------------
local maxed = owned(Config.MaxLevel, Config.MaxStars)
for _, choice in Practice.choices(count, true) do
	local battle = Practice.start(FULL, maxed, 5, choice.id, count, true)
	check(battle, "a fight starts against " .. choice.name)
	check(battle.round == 0 and battle.result == nil, "a new fight starts at round 0 with no result")
	local turns = 0
	while true do
		local _, canAct = battle:startTurn()
		if canAct then
			battle:resolveAction(nil)
		end
		turns += 1
		if battle:endTurn() or turns > 2000 then
			break
		end
		if choice.id == Practice.DUMMIES and #battle:aliveOn("E") == 0 then
			break
		end
		if choice.id == Practice.DUMMIES then
			Practice.keepStanding(battle) -- nobody falls against the dummies
		end
	end
	check(turns <= 2000, choice.name .. " never ended")
	if choice.id ~= Practice.DUMMIES then
		check(battle.result == "win" or battle.result == "lose", choice.name .. " ends in a win or a loss")
	end
end

-- Max level and stars show in the fight the same way the server sets them up ------------------
do
	local battle = Practice.start(FULL, maxed, 5, 1, 2, false)
	local plain = BattleEngine.new(FULL, Campaign[1].enemies, {
		heroMult = (function()
			local m = {}
			for id, h in maxed do
				m[id] = Rules.multiplier(h)
			end
			return m
		end)(),
		heroStars = { [FRONT[1]] = Config.MaxStars, [FRONT[2]] = Config.MaxStars, [BACK[1]] = Config.MaxStars, [BACK[2]] = Config.MaxStars, [BACK[3]] = Config.MaxStars },
		enemyScale = Campaign[1].scale,
		enemyHpScale = Campaign[1].hpScale,
	})
	for i, u in battle.units do
		local v = plain.units[i]
		check(u.def.id == v.def.id and u.maxHp == v.maxHp and u.atk == v.atk and u.spd == v.spd,
			"stage 1 practice matches the real stage 1 fight for " .. u.def.id)
	end
	-- The client's hero list carries mult; a save-shaped hero without it gets the same numbers.
	local bare = {}
	for id, h in maxed do
		bare[id] = { id = id, level = h.level, stars = h.stars }
	end
	local again = Practice.start(FULL, bare, 5, 1, 2, false)
	for i, u in again.units do
		check(u.maxHp == battle.units[i].maxHp and u.atk == battle.units[i].atk, "mult is worked out when missing")
	end
end

-- Restart: a brand new fight, everyone at full health, the old one left alone -----------------
do
	local first = Practice.start(FULL, mine, 5, 2, 3, false)
	for _ = 1, 30 do
		local _, canAct = first:startTurn()
		if canAct then
			first:resolveAction(nil)
		end
		if first:endTurn() then
			break
		end
	end
	check(first.round > 0, "the first fight moved on")
	local round = first.round
	local again = Practice.start(FULL, mine, 5, 2, 3, false)
	check(again ~= first, "restart makes a new fight")
	check(again.round == 0 and again.result == nil, "restart begins at round 0")
	for _, u in again.units do
		check(u.alive and u.hp == u.maxHp, "restart puts " .. u.def.id .. " back at full health")
	end
	check(first.round == round, "restarting does not touch the old fight")
end

-- Swap team: the same enemy choice works with any saved team -------------------------------
do
	local towerTeam = { Front = { FRONT[2] }, Back = { BACK[3] } }
	local a = Practice.start(FULL, mine, 5, 3, 4, false)
	local b = Practice.start(towerTeam, mine, 5, 3, 4, false)
	local heroes = 0
	for _, u in b.units do
		if u.side == "P" then
			heroes += 1
		end
	end
	check(heroes == 2, "the swapped team fights, not the old one")
	local enemiesA, enemiesB = 0, 0
	for _, u in a.units do
		if u.side == "E" then enemiesA += 1 end
	end
	for _, u in b.units do
		if u.side == "E" then enemiesB += 1 end
	end
	check(enemiesA == enemiesB and enemiesA == #Campaign[3].enemies.Front + #Campaign[3].enemies.Back, "the enemy choice stays when the team changes")
end

-- The dummies are exactly what they were before this change ---------------------------------
do
	local team = { Front = { FRONT[1] }, Back = { BACK[1], BACK[2] } }
	local mult = {}
	for id, h in mine do
		mult[id] = h.mult
	end
	local raw = BattleEngine.new(team, { Front = { "Grunt" }, Back = { "Grunt" } }, { heroMult = mult })
	local attack, health, pace, heroes = 0, 0, 0, 0
	for _, u in raw.units do
		if u.side == "P" then
			attack += u.atk
			health += u.maxHp
			pace += u.spd
			heroes += 1
		end
	end
	local battle = Practice.start(team, mine, 5, Practice.DUMMIES, 1, false)
	local seen = {}
	for _, u in battle.units do
		if u.side == "E" then
			seen[u.row] = true
			check(u.def.id == "TrainingDummy", "dummies are training dummies")
			check(u.maxHp == math.floor(attack * (if u.row == "Front" then 10 else 8)) and u.hp == u.maxHp, u.row .. " dummy health unchanged")
			check(u.atk == math.max(1, math.floor(health / heroes * 0.025)), u.row .. " dummy attack unchanged")
			check(u.spd == pace / heroes, u.row .. " dummy speed unchanged")
		end
	end
	check(seen.Front and seen.Back, "one front and one back dummy")
	check(Practice.standsAgainst(Practice.DUMMIES) and not Practice.standsAgainst(1), "only the dummies keep heroes standing")
end

-- No rewards: the result says how it went and nothing more ----------------------------------
do
	local battle = Practice.start(FULL, maxed, 5, 1, 2, false)
	while not battle:endTurn() do
		local _, canAct = battle:startTurn()
		if canAct then
			battle:resolveAction(nil)
		end
	end
	local outcome = Practice.outcome(battle, 1)
	check(outcome.result == battle.result, "the outcome reports the fight's result")
	check(typeof(outcome.text) == "string" and string.find(outcome.text, "No rewards", 1, true), "the outcome says there are no rewards")
	for k in outcome do
		check(k == "result" or k == "text", "practice outcome has no reward field: " .. tostring(k))
	end
	local unfinished = Practice.start(FULL, maxed, 5, 1, 2, false)
	check(Practice.outcome(unfinished, 1) == nil, "no outcome before the fight ends")
end

print("Practice checks passed")
