-- Does the new auto fill (Rules.autoFill, tested teams) pick teams that win more than the old one (Rules.powerFill)?
-- Plays both picks with the real fight code on random rosters, the way players collect heroes. No Studio needed.
--   lune run tests/lune/autofill_check [ROSTERS] [SEED]        (defaults 200 and 1; WORKERS=4 cores by default)
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local load = require("./roblox")
-- Sim and BestTeam load the game modules the way the game does; after that the same files come from the cache.
local Sim = load("tests/lune/Sim.luau")
load("tests/lune/BestTeam.luau")
local BattleEngine = load("src/shared/Combat/BattleEngine.luau")
local Campaign = load("src/shared/Progression/Campaign.luau")
local Config = load("src/shared/Progression/Config.luau")
local Rules = load("src/shared/Progression/Rules.luau")

local WORKERS = tonumber(process.env.WORKERS) or 4
local STAGES = { 10, 20, 30, 40, 50 } -- the five boss stages
local SEEDS = 5 -- fights per team on each of those stages
local REACH_SEEDS = 2 -- for "how far": a stage counts as beaten if the team wins at least one of these
local oldFill = Rules.powerFill
local args = process.args

-- One random roster: the 3 starters plus `n` summons, with levels and stars that grow with n.
local function roster(n: number)
	local owned = {}
	for _, id in Config.StarterHeroes do
		owned[id] = Rules.newHero()
	end
	local wallet = { cores = 0 }
	for _ = 1, n do
		local roll, rarity = math.random() * 100, "Common"
		for _, e in Config.RarityOdds do
			if roll < e.chance then
				rarity = e.rarity
				break
			end
			roll -= e.chance
		end
		local pool = Sim.pools[rarity]
		Rules.grantHero(owned, pool[math.random(1, #pool)], wallet)
	end
	-- How far along the player is, 0 (just started) to 1 (late game).
	local progress = math.min(1, n / 120)
	local target = 1 + (Config.MaxLevel - 1) * progress ^ 0.7
	for _, h in owned do
		-- Most heroes sit near the player's usual level; some were never used and stayed low.
		local level = if math.random() < 0.35 then target * (0.1 + 0.3 * math.random()) else target * (0.65 + 0.5 * math.random())
		h.level = math.clamp(math.floor(level + 0.5), 1, Config.MaxLevel)
		-- Free stars are always taken; stars that cost gold get likelier later in the game.
		local cost = Rules.starCost(h)
		while cost and h.dupes >= cost do
			if (Rules.starGoldCost(h) :: number) > 0 and math.random() > progress then
				break
			end
			h.dupes -= cost
			h.stars += 1
			cost = Rules.starCost(h)
		end
	end
	return owned
end

-- One fight on Auto; every hero has its own level and star multiplier. Returns true on a win.
local function fight(team, owned, where: number, seed: number): boolean
	local stage = Campaign[where]
	local mult = {}
	for id, h in owned do
		mult[id] = Rules.multiplier(h)
	end
	math.randomseed(seed)
	local b = BattleEngine.new(team, stage.enemies, {
		heroMult = mult,
		enemyScale = stage.scale,
		enemyHpScale = stage.hpScale,
		tieFirst = if seed % 2 == 0 then "P" else "E",
	})
	while true do
		local _, can = b:startTurn()
		if can then
			b:resolveAction(nil)
		end
		local result = b:endTurn()
		if result then
			return result == "win"
		end
	end
end

-- The last stage beaten when playing the campaign in order, stopping at the first stage the team can't beat.
local function reach(team, owned): number
	for where = 1, #Campaign do
		local won = false
		for s = 1, REACH_SEEDS do
			won = won or fight(team, owned, where, where * 100 + s)
		end
		if not won then
			return where - 1
		end
	end
	return #Campaign
end

local function key(team): string
	local f, b = table.clone(team.Front), table.clone(team.Back)
	table.sort(f)
	table.sort(b)
	return table.concat(f, ",") .. "|" .. table.concat(b, ",")
end
local function show(team, owned): string
	local function row(ids)
		local out = {}
		for _, id in ids do
			table.insert(out, string.format("%s L%d*%d", id, owned[id].level, owned[id].stars))
		end
		return table.concat(out, ", ")
	end
	return row(team.Front) .. " | " .. row(team.Back)
end

-- Plays roster number i. The roster depends only on i and the seed, so any worker makes the same one.
local function check(i: number, seed: number)
	math.randomseed(seed * 100003 + i)
	local n = 5 + (i - 1) % 116 -- 5..120 summons, spread evenly
	local owned = roster(n)
	local a, b = oldFill(owned, 5), Rules.autoFill(owned, 5)
	local out = { i = i, n = n, same = key(a) == key(b), winsA = {}, winsB = {} }
	if out.same then
		return out
	end
	for _, where in STAGES do
		local wa, wb = 0, 0
		for s = 1, SEEDS do
			wa += if fight(a, owned, where, s) then 1 else 0
			wb += if fight(b, owned, where, s) then 1 else 0
		end
		out.winsA[tostring(where)], out.winsB[tostring(where)] = wa, wb
	end
	out.reachA, out.reachB = reach(a, owned), reach(b, owned)
	out.teamA, out.teamB = show(a, owned), show(b, owned)
	return out
end

if args[1] == "worker" then -- one core's share: rosters w, w + W, w + 2W, ...
	local total, seed, w, count = tonumber(args[2]) :: number, tonumber(args[3]) :: number, tonumber(args[4]) :: number, tonumber(args[5]) :: number
	local results = {}
	for i = w, total, count do
		table.insert(results, check(i, seed))
	end
	print(serde.encode("json", results))
	return
end

local total, seed = tonumber(args[1]) or 200, tonumber(args[2]) or 1
local all, left = {}, WORKERS
for w = 1, WORKERS do
	task.spawn(function()
		local res = process.exec("lune", { "run", "tests/lune/autofill_check", "worker", tostring(total), tostring(seed), tostring(w), tostring(WORKERS) })
		if not res.ok then
			error(res.stderr)
		end
		for _, r in serde.decode("json", res.stdout) do
			table.insert(all, r)
		end
		left -= 1
	end)
end
local t0 = os.time()
while left > 0 do
	task.wait(0.1)
end
table.sort(all, function(x, y)
	return x.i < y.i
end)

-- Summary
local differ, sumA, sumB, worse, better, shorter, longer, lostB = 0, 0, 0, 0, 0, 0, 0, {}
local winsA, winsB = {}, {}
for _, r in all do
	if not r.same then
		differ += 1
		sumA += r.reachA
		sumB += r.reachB
		shorter += if r.reachB < r.reachA then 1 else 0
		longer += if r.reachB > r.reachA then 1 else 0
		local wa, wb = 0, 0
		for _, where in STAGES do
			local k = tostring(where)
			winsA[k] = (winsA[k] or 0) + r.winsA[k]
			winsB[k] = (winsB[k] or 0) + r.winsB[k]
			wa += r.winsA[k]
			wb += r.winsB[k]
		end
		-- B is worse when it reaches less far, or reaches as far but wins fewer boss fights.
		if r.reachB < r.reachA or (r.reachB == r.reachA and wb < wa) then
			worse += 1
		elseif r.reachB > r.reachA or wb > wa then
			better += 1
		end
		if wb < wa and #lostB < 3 then
			for _, where in STAGES do
				local k = tostring(where)
				if r.winsB[k] < r.winsA[k] and r.winsB[k] == 0 then
					table.insert(lostB, string.format("  roster %d (%d summons), stage %s: old %d/%d, new %d/%d; reach old %d, new %d\n    old: %s\n    new: %s",
						r.i, r.n, Campaign[where].name, r.winsA[k], SEEDS, r.winsB[k], SEEDS, r.reachA, r.reachB, r.teamA, r.teamB))
					break
				end
			end
		end
	end
end
print(string.format("Rosters: %d (5..120 summons), seed %d, %s", #all, seed, "old = Rules.powerFill"))
print(string.format("Teams differ: %d (%.0f%%); same team (tie): %d", differ, 100 * differ / math.max(1, #all), #all - differ))
if differ > 0 then
	print(string.format("Boss stage wins on rosters where teams differ (out of %d each, old vs new):", differ * SEEDS))
	for _, where in STAGES do
		local k = tostring(where)
		print(string.format("  %-15s old %4d  new %4d", Campaign[where].name, winsA[k], winsB[k]))
	end
	print(string.format("Average highest stage beaten (in order, %d tries): old %.2f  new %.2f", REACH_SEEDS, sumA / differ, sumB / differ))
	print(string.format("New pick reaches less far: %d, further: %d, the same: %d", shorter, longer, differ - shorter - longer))
	print(string.format("New pick worse: %d (%.0f%% of differing), better: %d, even: %d", worse, 100 * worse / differ, better, differ - worse - better))
	print("Examples where the new pick lost a boss stage the old pick won:")
	print(if #lostB > 0 then table.concat(lostB, "\n") else "  none")
end
print(string.format("Runtime: %d s, %d workers", os.time() - t0, WORKERS))
