-- Checks auto-fill from tested teams (Rules.autoFill, TestedTeams.luau). An error means a rule broke.
-- Run without Studio: `lune run tests/lune/rules` in the repo folder.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Progression.Config)
local HeroData = require(Shared.Combat.HeroData)
local Rules = require(Shared.Progression.Rules)
local TestedTeams = require(Shared.Progression.TestedTeams)

local allIds = {}
for id in HeroData do
	table.insert(allIds, id)
end
table.sort(allIds)

local function inRow(id: string, row: string): boolean
	return HeroData[id].row == row or HeroData[id].rowBuff[row] ~= nil
end

local function same(a: any, b: any): boolean
	if #a.Front ~= #b.Front or #a.Back ~= #b.Back then
		return false
	end
	for _, name in { "Front", "Back" } do
		for i, id in a[name] do
			if b[name][i] ~= id then
				return false
			end
		end
	end
	return true
end

local function show(team: any): string
	return table.concat(team.Front, ",") .. "|" .. table.concat(team.Back, ",")
end

local function heroSet(team: any): string
	local ids = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

local function roster(ids: { string }, level: number?, stars: number?): { [string]: any }
	local owned = {}
	for _, id in ids do
		owned[id] = Rules.newHero()
		owned[id].level = level or 1
		owned[id].stars = stars or 1
	end
	return owned
end

local function size(owned: { [string]: any }): number
	local n = 0
	for _ in owned do
		n += 1
	end
	return n
end

-- The tested teams as rows.
local teams = {}
for _, entry in TestedTeams.teams do
	local team = { Front = string.split(entry[1], ","), Back = string.split(entry[2], ","), score = entry[3] }
	table.insert(teams, team)
end

-- Every tested team is a real, legal team in the order auto-fill expects
assert(#teams > 0, "TestedTeams has teams")
for i, team in teams do
	local name = "tested team " .. i .. " (" .. show(team) .. ")"
	assert(#team.Front == 2 and #team.Back == 3, name .. ": 2 in front and 3 in back")
	local seen = {}
	for _, rowName in { "Front", "Back" } do
		for _, id in team[rowName] do
			assert(HeroData[id] ~= nil, name .. ": " .. id .. " is in HeroData")
			assert(not seen[id], name .. ": " .. id .. " only once")
			assert(inRow(id, rowName), name .. ": " .. id .. " may stand in the " .. rowName .. " row")
			seen[id] = true
		end
	end
	assert(type(team.score) == "number", name .. ": has a score")
	assert(i == 1 or teams[i - 1].score >= team.score, name .. ": scores are sorted best first")
end

-- Whatever the roster: legal (no repeats, only owned heroes, row limits), every slot it can fill is filled
local function full(owned: { [string]: any }, name: string)
	for slots = 1, 5 do
		local team = Rules.autoFill(owned, slots)
		assert(Rules.validTeam(team, owned, slots), name .. ", " .. slots .. " slots: auto-fill is legal, got " .. show(team))
		assert(Rules.teamSize(team) == math.min(slots, size(owned)), name .. ", " .. slots .. " slots: auto-fill is full, got " .. show(team))
		assert(same(team, Rules.autoFill(owned, slots)), name .. ", " .. slots .. " slots: the same pick every time")
	end
end

local rng = Random.new(20261218)
for n = 1, 300 do
	local want = if n <= #allIds then n elseif n % 3 == 0 then rng:NextInteger(1, #allIds) else rng:NextInteger(1, 12)
	local pool, ids = table.clone(allIds), {}
	for _ = 1, want do
		table.insert(ids, table.remove(pool, rng:NextInteger(1, #pool)) :: string)
	end
	local owned = {}
	for _, id in ids do
		owned[id] = Rules.newHero()
		owned[id].level = rng:NextInteger(1, Config.MaxLevel)
		owned[id].stars = rng:NextInteger(1, Config.MaxStars)
	end
	full(owned, "random roster " .. n)
end
full(roster(allIds, Config.MaxLevel, Config.MaxStars), "every hero at max level and stars")

-- Heroes for one row only still fill the team
for _, rowName in { "Front", "Back" } do
	local ids = {}
	for _, id in allIds do
		if inRow(id, rowName) and not inRow(id, if rowName == "Front" then "Back" else "Front") then
			table.insert(ids, id)
		end
	end
	if #ids > 0 then
		full(roster(ids), rowName .. "-row heroes only")
	end
end

-- An owned tested team that scores best is picked, rows as tested
local everyone = roster(allIds)
for _, level in { 1, Config.MaxLevel } do
	local top = Rules.autoFill(roster(allIds, level), 5)
	assert(same(top, teams[1]), "every hero owned: the best tested team, got " .. show(top) .. ", wanted " .. show(teams[1]))
end
for _, i in { 1, 2, 10, 300, #teams // 2, #teams } do
	local ids = string.split(heroSet(teams[i]), ",")
	local picked = Rules.autoFill(roster(ids), 5)
	assert(same(picked, teams[i]), "only the heroes of tested team " .. i .. ": that team, got " .. show(picked) .. ", wanted " .. show(teams[i]))
end

-- Fast enough for a button press, with every hero owned
for slots = 1, 5 do
	local t0 = os.clock()
	Rules.autoFill(everyone, slots)
	local took = os.clock() - t0
	print(string.format("auto-fill, %d slots, every hero owned: %.0f ms", slots, took * 1000))
	assert(took < 0.5, slots .. " slots: auto-fill takes too long")
end

-- Levels matter: much higher-level heroes beat a slightly better-scored team of level 1 heroes
local strongTeam = nil
for i = 2, #teams do
	local apart = true
	for _, row in { teams[i].Front, teams[i].Back } do
		for _, id in row do
			apart = apart and not table.find(teams[1].Front, id) and not table.find(teams[1].Back, id)
		end
	end
	if apart then
		strongTeam = teams[i]
		break
	end
end
assert(strongTeam and teams[1].score - strongTeam.score < 0.2, "the tested teams have a close team with other heroes")
local mixed = roster({ teams[1].Front[1], teams[1].Front[2], teams[1].Back[1], teams[1].Back[2], teams[1].Back[3] })
for _, row in { strongTeam.Front, strongTeam.Back } do
	for _, id in row do
		mixed[id] = Rules.newHero()
		mixed[id].level = Config.MaxLevel
	end
end
local picked = Rules.autoFill(mixed, 5)
assert(heroSet(picked) == heroSet(strongTeam), "levels matter: the level " .. Config.MaxLevel .. " team " .. show(strongTeam) .. " beats " .. show(teams[1]) .. ", got " .. show(picked))
assert(same(picked, strongTeam), "levels matter: rows as tested")

-- One much stronger hero is taken, whatever the slots
for slots = 1, 5 do
	local owned = roster(allIds)
	owned.Skater.level = Config.MaxLevel
	owned.Skater.stars = Config.MaxStars
	assert(string.find(heroSet(Rules.autoFill(owned, slots)), "Skater"), slots .. " slots: the much stronger hero is in")
end

-- Every mode (Earl, 2026-12-23): the fill always fits the floor's team rules, and is a team the server takes
local Tower = require(Shared.Progression.Tower)
local WeeklyChallenge = require(Shared.Progression.WeeklyChallenge)
local everyone = roster(allIds)
local function fits(floor: any, name: string, owned: any, slots: number)
	local team = Tower.autoFill(floor, owned, slots)
	assert(Tower.teamProblem(floor, team) == nil, name .. ": auto-fill breaks the floor's rules: " .. show(team))
	assert(Rules.validTeam(team, owned, slots), name .. ": auto-fill made a team that doesn't fit: " .. show(team))
	return team
end
local seenRules = {}
for n = 1, 200 do
	local floor = Tower.floor(n)
	for _, rule in floor.rules do
		if (rule.id == "Humble" or rule.id == "Sealed") and not seenRules[rule.id] then
			seenRules[rule.id] = true
			local team = fits(floor, floor.name, everyone, 5)
			assert(#team.Front + #team.Back == (if rule.id == "Sealed" then Tower.SEALED_SLOTS else 5), rule.id .. ": auto-fill leaves a slot empty")
			fits(floor, floor.name .. " for a new player", roster({ "Guard", "Stoker", "Herbalist" }), 3)
		end
	end
end
assert(seenRules.Humble and seenRules.Sealed, "the first 200 floors have a Humble and a Sealed one")
assert(same(Tower.autoFill(Tower.floor(1), everyone, 5), Rules.autoFill(everyone, 5)), "a floor without team rules gets the campaign's team")
for week = 1, 200 do
	local fight = WeeklyChallenge.week(week)
	for _, rule in fight.rules do
		if rule.id == "Humble" then
			fits(fight, fight.name, everyone, 5)
			seenRules.week = true
			break
		end
	end
	if seenRules.week then
		break
	end
end
assert(seenRules.week, "a weekly fight with the Humble rule was checked")

-- Expeditions: as many asks as three free heroes can meet, never a hero who is away
local Expeditions = require(Shared.Progression.Expeditions)
local noTeam = { Front = {}, Back = {} }
for day = 1, 20 do
	for _, mission in Expeditions.board(day * 31, day, 20, everyone) do
		local heroes = Expeditions.autoFill(mission, everyone, {}, noTeam)
		local pay = Expeditions.pay(mission, heroes, noTeam)
		assert(pay.met == #mission.asks, mission.name .. ": auto-fill meets every ask when every hero is owned")
		assert(pay.bench, mission.name .. ": auto-fill earns the bench bonus")
		local next = Expeditions.autoFill(mission, everyone, { { heroes = heroes } :: any }, noTeam)
		for _, id in next do
			assert(not table.find(heroes, id), id .. " is away and was picked again")
		end
		local save = { day = day, sent = {}, away = {} }
		assert(Expeditions.sendProblem(save, { mission }, 1, heroes, everyone) == nil, mission.name .. ": the server takes the auto-fill")
	end
end
assert(#Expeditions.autoFill(Expeditions.board(1, 1, 20, everyone)[1], {}, {}, noTeam) == 0, "no heroes, nobody picked")

print("auto-fill checks passed")
