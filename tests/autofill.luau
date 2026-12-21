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

-- What auto-fill should pick from the tested teams, worked out the slow way: the best team whose 5 heroes
-- are all owned, with the level and stars bonus. Nil when none fits.
local function expected(owned: { [string]: any }): any
	local best, bestScore = nil, -math.huge
	for _, team in teams do
		local have, total = 0, 0
		for _, row in { team.Front, team.Back } do
			for _, id in row do
				if owned[id] then
					have += 1
					total += math.log(Rules.multiplier(owned[id]))
				end
			end
		end
		if have == 5 and team.score + total / 5 > bestScore then
			best, bestScore = { Front = team.Front, Back = team.Back }, team.score + total / 5
		end
	end
	return best
end

-- With every hero at level 1 the best tested team wins, rows and order as tested
local everyone = roster(allIds)
local top = Rules.autoFill(everyone, 5)
assert(same(top, teams[1]), "every hero owned: the best tested team, got " .. show(top) .. ", wanted " .. show(teams[1]))

-- Always legal and full, for any heroes and any slots (and the same pick as the slow way with 5 slots)
local rng = Random.new(20261218)
for n = 1, 300 do
	local ids = {}
	local want = if n % 3 == 0 then rng:NextInteger(1, #allIds) else rng:NextInteger(5, 12)
	local pool = table.clone(allIds)
	for _ = 1, want do
		table.insert(ids, table.remove(pool, rng:NextInteger(1, #pool)) :: string)
	end
	local owned = {}
	for _, id in ids do
		owned[id] = Rules.newHero()
		owned[id].level = rng:NextInteger(1, Config.MaxLevel)
		owned[id].stars = rng:NextInteger(1, Config.MaxStars)
	end
	for slots = 1, 5 do
		local team = Rules.autoFill(owned, slots)
		assert(Rules.validTeam(team, owned, slots), "random roster " .. n .. ", " .. slots .. " slots: auto-fill is legal")
		assert(Rules.teamSize(team) == math.min(slots, #ids), "random roster " .. n .. ", " .. slots .. " slots: auto-fill is full")
	end
	if #ids >= 5 then
		local want5 = expected(owned) or Rules.powerFill(owned, 5)
		assert(same(Rules.autoFill(owned, 5), want5), "random roster " .. n .. ": auto-fill picks the best tested team it owns")
	end
end

-- No stand-ins: owning 4 of the best team's heroes is not enough when no tested team fits exactly
local found = false
for _, missing in { teams[1].Front[1], teams[1].Front[2], teams[1].Back[1], teams[1].Back[2], teams[1].Back[3] } do
	for _, other in allIds do
		if not table.find(teams[1].Front, other) and not table.find(teams[1].Back, other) then
			local ids = { other }
			for _, id in { teams[1].Front[1], teams[1].Front[2], teams[1].Back[1], teams[1].Back[2], teams[1].Back[3] } do
				if id ~= missing then
					table.insert(ids, id)
				end
			end
			local owned = roster(ids)
			if expected(owned) == nil then
				assert(same(Rules.autoFill(owned, 5), Rules.powerFill(owned, 5)), "4 of the best team's heroes and no exact fit: the fallback")
				found = true
				break
			end
		end
	end
	if found then
		break
	end
end
assert(found, "a roster with 4 of the best team's heroes and no exact fit exists")

-- The fallback (Rules.powerFill) for fewer than 5 slots, fewer than 5 heroes, or no tested team that fits
for slots = 1, 4 do
	assert(same(Rules.autoFill(everyone, slots), Rules.powerFill(everyone, slots)), slots .. " slots: the fallback")
end
local four = roster({ teams[1].Front[1], teams[1].Front[2], teams[1].Back[1], teams[1].Back[2] })
assert(same(Rules.autoFill(four, 5), Rules.powerFill(four, 5)), "4 heroes owned: the fallback")
local nothing = nil
for _ = 1, 2000 do
	local pool, ids = table.clone(allIds), {}
	for _ = 1, 5 do
		table.insert(ids, table.remove(pool, rng:NextInteger(1, #pool)) :: string)
	end
	if expected(roster(ids)) == nil then
		nothing = roster(ids)
		break
	end
end
if nothing then -- every 5-hero roster may fit some team once the list is long
	assert(same(Rules.autoFill(nothing, 5), Rules.powerFill(nothing, 5)), "no tested team fits: the fallback")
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

print("auto-fill checks passed")
