-- Checks what Smart Auto (src/shared/Combat/SmartAuto.luau) changes, with simulated fights. No Studio needed.
-- In the repo folder:
--   lune run tests/lune/smart_auto_check pve [teams] [shard] [shards]
--       random 5-hero teams: the weakest uniform stat multiplier that wins each 3rd campaign stage and
--       Tower floors 5-95 (step 10), old Auto vs Smart Auto. Run several shards side by side to use more cores.
--   lune run tests/lune/smart_auto_check pvp [teams]
--       Echo Duels (both sides Smart Auto): mirror fights must flip with the round-1 tie, and the side split.
--       Add "old" (before "evo") to play both sides with the old Auto rule instead, for comparison.
-- Add "evo" as the last argument to give every hero a random evolution (if evolutions exist).
local process = require("@lune/process")
local game = require("./roblox")("tests/lune/Game.luau")
local BattleEngine, HeroData, EnemyData, Campaign, Tower =
	game.BattleEngine, game.HeroData, game.EnemyData, game.Campaign, game.Tower

local args = table.clone(process.args)
local useEvo = args[#args] == "evo"
if useEvo then
	table.remove(args)
end
local oldAuto = args[#args] == "old" -- pvp only: both sides use the old Auto rule (for comparison)
if oldAuto then
	table.remove(args)
end
local Evolutions = game.Evolutions
local MODE = args[1] or "pve"
local TEAMS = tonumber(args[2]) or 40

local ids = {}
for id, def in HeroData do
	if not (def :: any).event then
		table.insert(ids, id)
	end
end
table.sort(ids)

local function teams(seed: number, n: number)
	local rng = game.Random.new(seed)
	local list = {}
	for _ = 1, n do
		local pool = table.clone(ids)
		local t = { Front = {}, Back = {} }
		for k = 1, 5 do
			local j = rng:NextInteger(1, #pool)
			table.insert(if k <= 2 then t.Front else t.Back, pool[j])
			table.remove(pool, j)
		end
		local evo = {}
		for _, id in ids do
			local options = Evolutions.ByHero[id]
			evo[id] = options[rng:NextInteger(1, #options)].key
		end
		t.evo = evo
		table.insert(list, t)
	end
	return list
end

local function run(b): string
	for _ = 1, 5000 do
		local _, canAct = b:startTurn()
		if canAct then
			b:resolveAction(nil)
		end
		local r = b:endTurn()
		if r then
			return r
		end
	end
	return "lose"
end

local function opts(t, extra)
	local o = extra or {}
	if useEvo then
		o.heroEvo = t.evo
		o.enemyEvo = t.evo
	end
	return o
end

if MODE == "pve" then
	local shard, shards = tonumber(args[3]) or 1, tonumber(args[4]) or 1
	local content = {}
	for i, stage in Campaign do
		if i % 3 == 0 then
			table.insert(content, { kind = "campaign", c = stage })
		end
	end
	for n = 5, 95, 10 do
		table.insert(content, { kind = "tower", c = Tower.floor(n) })
	end
	local function wins(t, c, mult, smart): boolean
		local heroMult = {}
		for _, id in ids do
			heroMult[id] = mult
		end
		local ruleIds = {}
		for _, rule in c.rules or {} do
			table.insert(ruleIds, rule.id)
		end
		for _, tie in { "E", "P" } do
			local b = BattleEngine.new(
				{ Front = t.Front, Back = t.Back },
				c.enemies,
				opts(t, { heroMult = heroMult, enemyScale = c.scale, enemyHpScale = c.hpScale, rules = ruleIds, tieFirst = tie })
			)
			if not smart then
				(b :: any).smartAuto = false
			end
			if run(b) == "win" then
				return true
			end
		end
		return false
	end
	local function needed(t, c, smart): number
		local lo, hi = 0.25, 12
		if not wins(t, c, hi, smart) then
			return hi
		end
		for _ = 1, 9 do
			local mid = math.sqrt(lo * hi)
			if wins(t, c, mid, smart) then
				hi = mid
			else
				lo = mid
			end
		end
		return hi
	end
	local sums = { campaign = { 0, 0, 0, 0, 0 }, tower = { 0, 0, 0, 0, 0 } } -- logOld, logSmart, better, worse, n
	for i, t in teams(2718, TEAMS) do
		if i % shards == shard - 1 then
			for _, item in content do
				local old, smart = needed(t, item.c, false), needed(t, item.c, true)
				local s = sums[item.kind]
				s[1] += math.log(old)
				s[2] += math.log(smart)
				s[3] += if smart < old * 0.98 then 1 else 0
				s[4] += if smart > old * 1.02 then 1 else 0
				s[5] += 1
			end
		end
	end
	for kind, s in sums do
		print(string.format("%s %.6f %.6f %d %d %d", kind, s[1], s[2], s[3], s[4], s[5]))
	end
elseif MODE == "pvp" then
	for id, def in HeroData do -- heroes can stand on the enemy side
		if not EnemyData[id] then
			EnemyData[id] = def
		end
	end
	local pvp = { roundLimit = 30, limitRule = "health", suddenDeathRound = 15, suddenDeathStep = 0.25 }
	local flipped, pWins, decided, n = 0, 0, 0, 0
	for _, t in teams(31415, TEAMS) do
		local outcome = {}
		for _, tie in { "P", "E" } do
			local b = BattleEngine.new(t, t, opts(t, { tieFirst = tie, pvp = pvp }))
			if oldAuto then
				(b :: any).smartAuto = false
			end
			outcome[tie] = run(b)
			if outcome[tie] ~= "draw" then
				decided += 1
				pWins += if outcome[tie] == "win" then 1 else 0
			end
		end
		n += 1
		if outcome.P ~= outcome.E or outcome.P == "draw" then
			flipped += 1
		end
	end
	print(string.format("pvp mirrors %d, flipped with the tie %d (%.1f%%), side P share of decided %.1f%%", n, flipped, flipped / n * 100, pWins / math.max(decided, 1) * 100))
end
