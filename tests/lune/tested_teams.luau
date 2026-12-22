-- Turns a balancer team dump into src/shared/Progression/TestedTeams.luau, the list auto fill picks from.
--   lune run tests/lune/tested_teams DUMP [camp=0.7 boss=0.3 pvp=0]
-- DUMP is the exact dump of every team (every.txt, see tools/balance/README.md), not of random teams: one "F1,F2|B1,B2,B3 camp pvp boss" per line.
-- Score = weighted sum of the three strengths (log units). The module ships to the client, so we keep a
-- few thousand teams: the best ones overall, per rarity, per hero, and the best few that random rosters
-- (any heroes, and heroes summoned at the real odds) could field. Auto fill only uses a team whose 5 heroes
-- the player owns, so the more rosters a team serves, the more it matters.
local fs = require("@lune/fs")
local process = require("@lune/process")
local DateTime = require("@lune/datetime")
local Game = require("./roblox")("tests/lune/Game.luau")
local HeroData, Config, Random = Game.HeroData, Game.Config, Game.Random

local OUT = "src/shared/Progression/TestedTeams.luau"
local RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
local BEST, PER_RARITY, PER_HERO = 300, 150, 30
local ROSTERS, SUMMONED, PER_ROSTER = 3000, 6000, 3

local dump = process.args[1]
if not dump then
	print("usage: lune run tests/lune/tested_teams DUMP [camp=0.7 boss=0.3 pvp=0]")
	process.exit(1)
end
local weights = { camp = 0.7, boss = 0.3, pvp = 0 }
for i = 2, #process.args do
	local key, value = string.match(process.args[i], "^(%a+)=([%d%.%-]+)$")
	assert(key and weights[key] and tonumber(value), "expected camp=, boss= or pvp= with a number, got " .. process.args[i])
	weights[key] = tonumber(value)
end

-- Each hero gets a bit, so "does this roster own every hero in the team" is one bit test.
local ids = {}
for id in HeroData do
	table.insert(ids, id)
end
table.sort(ids)
local bit, rank = {}, {}
for i, id in ids do
	bit[id] = bit32.lshift(1, i - 1)
	rank[id] = table.find(RARITIES, HeroData[id].rarity)
end

-- Read the dump. One entry per hero set: the row arrangement with the best score.
local read, warned, bySet = 0, {}, {}
for line in string.gmatch(fs.readFile(dump), "[^\r\n]+") do
	local front, back, camp, pvp, boss = string.match(line, "^([^|%s]+)|(%S+)%s+(%S+)%s+(%S+)%s+(%S+)")
	if not front then
		continue
	end
	local heroes = string.split(front .. "," .. back, ",")
	if #heroes ~= 5 then
		continue -- smaller teams are for team_model
	end
	read += 1
	local ok = #heroes == 5 and #string.split(front, ",") == 2
	for _, id in heroes do
		if not bit[id] then
			if not warned[id] then
				warned[id] = true
				print("warning: unknown hero " .. id .. ", skipping its teams")
			end
			ok = false
		end
	end
	if not ok then
		continue
	end
	local score = weights.camp * tonumber(camp) + weights.pvp * tonumber(pvp) + weights.boss * tonumber(boss)
	score = math.floor(score * 10000 + 0.5) / 10000 -- what gets written, so sorting matches the file
	local team = { front = front, back = back, text = front .. "|" .. back, score = score, heroes = heroes, mask = 0, top = 0 }
	for _, id in heroes do
		team.mask = bit32.bor(team.mask, bit[id])
		team.top = math.max(team.top, rank[id])
	end
	table.sort(heroes)
	local key = table.concat(heroes, ",")
	local old = bySet[key]
	if not old or score > old.score or (score == old.score and team.text < old.text) then
		bySet[key] = team
	end
end

-- Best first; ties by text so the output never changes between runs.
local teams = {}
for _, team in bySet do
	table.insert(teams, team)
end
table.sort(teams, function(a, b)
	if a.score ~= b.score then
		return a.score > b.score
	end
	return a.text < b.text
end)

-- Walks the sorted list and keeps the first `count` teams that pass `fits`.
local kept = {}
local function keep(count: number, fits: (any) -> boolean)
	local n = 0
	for _, team in teams do
		if n >= count then
			break
		end
		if fits(team) then
			kept[team] = true
			n += 1
		end
	end
end

keep(BEST, function()
	return true
end)
for ceiling = 1, #RARITIES do
	keep(PER_RARITY, function(team)
		return team.top <= ceiling
	end)
end
for _, id in ids do
	keep(PER_HERO, function(team)
		return bit32.btest(team.mask, bit[id])
	end)
end

-- Random rosters: the 3 starters plus k other heroes (k from 2 to 26), keep the best teams each could field.
local others = {}
for _, id in ids do
	if not table.find(Config.StarterHeroes, id) then
		table.insert(others, id)
	end
end
local rng = Random.new(7)
for _ = 1, ROSTERS do
	local mask = 0
	for _, id in Config.StarterHeroes do
		mask = bit32.bor(mask, bit[id])
	end
	local pool = table.clone(others)
	for i = 1, math.min(rng:NextInteger(2, 26), #pool) do
		local j = rng:NextInteger(i, #pool)
		pool[i], pool[j] = pool[j], pool[i]
		mask = bit32.bor(mask, bit[pool[i]])
	end
	keep(PER_ROSTER, function(team)
		return bit32.band(team.mask, mask) == team.mask
	end)
end

-- Rosters as players build them: the 3 starters plus 5 to 150 summons, each a rarity by Config.RarityOdds,
-- then a random hero of that rarity. Most players own mostly Commons and Rares, so these matter most.
local byRarity: { [string]: { string } } = {}
for _, id in ids do
	byRarity[HeroData[id].rarity] = byRarity[HeroData[id].rarity] or {}
	table.insert(byRarity[HeroData[id].rarity], id)
end
local totalOdds = 0
for _, odds in Config.RarityOdds do
	totalOdds += odds.chance
end
for _ = 1, SUMMONED do
	local mask = 0
	for _, id in Config.StarterHeroes do
		mask = bit32.bor(mask, bit[id])
	end
	for _ = 1, rng:NextInteger(5, 150) do
		local roll, rarity = rng:NextNumber() * totalOdds, RARITIES[1]
		for _, odds in Config.RarityOdds do
			roll -= odds.chance
			if roll <= 0 then
				rarity = odds.rarity
				break
			end
		end
		local pool = byRarity[rarity]
		if pool then
			mask = bit32.bor(mask, bit[pool[rng:NextInteger(1, #pool)]])
		end
	end
	keep(PER_ROSTER, function(team)
		return bit32.band(team.mask, mask) == team.mask
	end)
end

-- Write the module.
local made = DateTime.now():formatLocalTime("%Y-%m-%d")
local name = string.match(dump, "[^/\\]+$")
local count = 0
local rows = {}
for _, team in teams do
	if kept[team] then
		count += 1
		table.insert(rows, string.format('\t\t{ "%s", "%s", %.4f },', team.front, team.back, team.score))
	end
end
local source = `{name}: {read} teams read, {#teams} unique hero sets, {count} kept`
local lines = {
	"--!strict",
	"-- GENERATED by tests/lune/tested_teams.luau. Do not edit by hand: regenerate it instead.",
	"-- Teams the balancer has tested, best score first. Rules.autoFill reads it to pick a proven team",
	"-- from the heroes a player owns. Each entry: front row, back row, score (weighted strength, log units).",
	"-- To regenerate, in the repo folder:",
	"--   lune run tests/lune/export",
	"--   $env:EXACT = '1' (every team in exact mode: random teams or quick mode gave a list that failed the nightly)",
	'--   "dump tools/balance/out.txt" | tools/balance/fast.exe tools/balance/data.txt tools/balance/every.txt 8',
	"--   lune run tests/lune/tested_teams tools/balance/out.txt",
	"--   lune run tests/lune/team_model tools/balance/out.txt",
	"return {",
	`\tmade = "{made}",`,
	`\tsource = "{source}",`,
	string.format("\tweights = { camp = %s, boss = %s, pvp = %s },", tostring(weights.camp), tostring(weights.boss), tostring(weights.pvp)),
	"\tteams = {",
	table.concat(rows, "\n"),
	"\t},",
	"}",
}
fs.writeFile(OUT, table.concat(lines, "\n") .. "\n")
print(`wrote {OUT}: {source}`)
