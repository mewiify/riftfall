-- Replays sample fights and compares every event with tests/replays.json, to prove that a change to the fight code
-- left every current passive as it was. Each hero fights plain and on both evolution paths, at 1 to 5 stars, in all
-- four kinds of fight, with enemies, floor rules and moves picked from a fixed seed. Part of `lune run tests/lune/rules`.
-- Meant to change how fights play? Record them again: lune run tests/lune/replays update
-- The file also remembers the numbers it was recorded with. After a balance change the fights are different on
-- purpose, so they are not compared until someone records them again; a rules change on the same numbers fails.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Game = require("./roblox")("tests/lune/Game.luau")
local BattleEngine, HeroData, EnemyData, Evolutions = Game.BattleEngine, Game.HeroData, Game.EnemyData, Game.Evolutions

local FILE = "tests/replays.json"
local RULES = {
	"RiftSurge", "HalfHealing", "ShortFuse", "Chilled", "Cooldowns", "Exposed", "Shielded", "GuardedBack", "Rallied",
	"Regrowth", "Swift", "Thorns", "Enrage", "LastStand", "Flipped", "BurnProof", "PoisonProof", "ChillProof",
}

local function sortedKeys(t)
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return keys
end

-- Any table as text, always in the same order. Player text, colours and functions do not change a fight.
local function text(value)
	if type(value) == "table" then
		local out = {}
		for _, k in sortedKeys(value) do
			local v = value[k]
			if k ~= "text" and type(v) ~= "function" and type(v) ~= "userdata" then
				table.insert(out, tostring(k) .. "=" .. text(v))
			end
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return if type(value) == "number" and value % 1 ~= 0 then string.format("%.6f", value) else tostring(value)
end

local function hash(s)
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + string.byte(s, i)) % 4294967296
	end
	return string.format("%08x", h)
end

local function fingerprint()
	local effects = {}
	for k, v in Game.Effects do
		effects[k] = if type(v) == "number" then v else nil
	end
	return hash(text({ HeroData, EnemyData, effects, Evolutions.Paths, Evolutions.Tuning, BattleEngine.Tuning, Game.SmartAuto.WEIGHTS }))
end

local HEROES, ENEMIES = sortedKeys(HeroData), sortedKeys(EnemyData)

-- `first` plus random others (2 front, 3 back), each with its own strength, stars and maybe an evolution.
local function heroTeam(rng, first, evo)
	local team, mult, stars, paths = { Front = {}, Back = {} }, {}, {}, {}
	local id = first
	while true do
		if not mult[id] then
			local row = if id == first or rng:NextInteger(1, 4) > 1 then HeroData[id].row else "Back"
			if #team[row] >= (if row == "Front" then 2 else 3) then
				row = if row == "Front" then "Back" else "Front"
			end
			table.insert(team[row], id)
			mult[id] = 2 + rng:NextNumber()
			paths[id] = if id == first then evo else ({ "A", "B" })[rng:NextInteger(1, 4)]
			stars[id] = if paths[id] then 5 else rng:NextInteger(1, 5)
		end
		if #team.Front + #team.Back == 5 then
			return team, mult, stars, paths
		end
		id = HEROES[rng:NextInteger(1, #HEROES)]
	end
end

local function enemyGroup(rng)
	local group = { Front = {}, Back = {} }
	for i = 1, 5 do
		table.insert(group[if i <= 2 then "Front" else "Back"], ENEMIES[rng:NextInteger(1, #ENEMIES)])
	end
	return group
end

local function build(rng, kind, hero, evo, tie)
	local team, mult, stars, paths = heroTeam(rng, hero, evo)
	local scale = rng:NextNumber(0.8, 2.2)
	local opts: any = { heroMult = mult, heroStars = stars, heroEvo = paths, tieFirst = tie, enemyScale = scale, enemyHpScale = scale * 1.2 }
	if kind == "pvp" then
		local other, otherMult, _, otherPaths = heroTeam(rng, HEROES[rng:NextInteger(1, #HEROES)], "A")
		opts.enemyMult, opts.enemyEvo = otherMult, otherPaths
		opts.pvp = { roundLimit = 30, suddenDeathRound = 8, suddenDeathStep = 0.25, limitRule = "health" }
		return BattleEngine.new(team, other, opts)
	elseif kind == "duo" then
		opts.partnerTeam, opts.partnerMult, opts.partnerStars, opts.partnerEvo = heroTeam(rng, HEROES[rng:NextInteger(1, #HEROES)], "B")
		local group: any = enemyGroup(rng)
		group.Mid = { HEROES[rng:NextInteger(1, #HEROES)], ENEMIES[rng:NextInteger(1, #ENEMIES)] }
		opts.enemyHeroMult = scale
		return BattleEngine.new(team, group, opts)
	elseif kind == "tower" then
		opts.rules = { RULES[rng:NextInteger(1, #RULES)], RULES[rng:NextInteger(1, #RULES)] }
	end
	return BattleEngine.new(team, enemyGroup(rng), opts)
end

-- The whole fight as one line: how it ended, and a hash of every event and the last state of every unit.
local function play(b, rng)
	local log = {}
	while true do
		local events, can = b:startTurn()
		table.insert(log, text(events))
		if can then
			-- Half on Auto, the rest by hand, with some moves only a hacked client could send.
			local choice = nil
			if b:needsChoice(false) and rng:NextInteger(1, 2) == 1 then
				choice = ({ 0, 1, 2, 3, 99, -1, 2.5 })[rng:NextInteger(1, 7)]
			end
			table.insert(log, text(b:resolveAction(choice)))
		end
		local result = b:endTurn()
		if result then
			table.insert(log, text(b:snapshot()))
			return string.format("%s in round %d, %s", result, b.round, hash(table.concat(log, "\n")))
		end
	end
end

local function replayAll()
	local fights, n = {}, 0
	for _, hero in HEROES do
		for _, evo in { "", "A", "B" } do
			for _, kind in { "campaign", "tower", "duo", "pvp" } do
				n += 1
				local rng = Game.Random.new(n * 7919)
				local b = build(rng, kind, hero, if evo == "" then nil else evo, if n % 2 == 0 then "P" else "E")
				fights[string.format("%s%s %s", hero, if evo == "" then "" else "." .. evo, kind)] = play(b, rng)
			end
		end
	end
	return fights, n
end

if process.args[1] == "update" then
	local fights, n = replayAll()
	fs.writeFile(FILE, serde.encode("json", { numbers = fingerprint(), fights = fights }, true) .. "\n")
	print(n .. " replays recorded in " .. FILE)
	return nil
end

local saved = serde.decode("json", fs.readFile(FILE))
if saved.numbers ~= fingerprint() then
	print("replays: NOT COMPARED, the hero or enemy numbers changed since they were recorded (lune run tests/lune/replays update)")
	return nil
end
local fights, n = replayAll()
local changed = {}
for name, result in fights do
	if saved.fights[name] ~= result then
		table.insert(changed, string.format("%s: %s -> %s", name, tostring(saved.fights[name]), result))
	end
end
table.sort(changed)
if #changed > 0 then
	error(string.format("%d of %d replayed fights changed. If that was the point: lune run tests/lune/replays update\n%s", #changed, n, table.concat(changed, "\n", 1, math.min(10, #changed))))
end
print(string.format("replays: all %d fights play exactly as recorded", n))
return nil
