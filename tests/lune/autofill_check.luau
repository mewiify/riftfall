-- Does auto fill (Rules.autoFill) pick teams that win more than the two older fills: by power (Rules.powerFill), and
-- the best fully owned tested team or else by power (autoFill until 2026-12-21)? Plays every campaign stage with the
-- real fight code on random rosters, the way players collect heroes. No Studio needed.
--   lune run tests/lune/autofill_check [ROSTERS] [SEED] [SLOTS]
-- Defaults 200, 1 and 5. Settings: WORKERS=4 cores, SUMMONS=120 (25 = small rosters only), SHOW=1 lists the worst picks.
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
local TestedTeams = load("src/shared/Progression/TestedTeams.luau")
local SUMMONS = tonumber(process.env.SUMMONS) or 120 -- 25 gives small rosters only
local SEEDS = 2 -- fights per team on each campaign stage
local GROUPS = { { name = "up to 10 heroes", most = 10 }, { name = "11 to 16 heroes", most = 16 }, { name = "17 or more", most = math.huge } }
local args = process.args

local function listFill(owned, slots: number)
	local best, bestScore = nil, -math.huge
	if slots == 5 then
		for _, entry in TestedTeams.teams do
			local team = { Front = string.split(entry[1], ","), Back = string.split(entry[2], ",") }
			local total, fits = 0, true
			for _, row in { team.Front, team.Back } do
				for _, id in row do
					fits = fits and owned[id] ~= nil
					total += if owned[id] then math.log(Rules.multiplier(owned[id])) else 0
				end
			end
			if fits and entry[3] + total / 5 > bestScore then
				best, bestScore = team, entry[3] + total / 5
			end
		end
	end
	return best or Rules.powerFill(owned, slots)
end
local FILLS = { { name = "power", pick = Rules.powerFill }, { name = "list", pick = listFill }, { name = "new", pick = Rules.autoFill } }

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

local function key(team): string
	local f, b = table.clone(team.Front), table.clone(team.Back)
	table.sort(f)
	table.sort(b)
	return table.concat(f, ",") .. "|" .. table.concat(b, ",")
end

-- Plays roster number i. The roster depends only on i and the seed, so any worker makes the same one.
local function check(i: number, seed: number, slots: number)
	math.randomseed(seed * 100003 + i)
	local owned = roster(5 + (i - 1) % (SUMMONS - 4)) -- 5 to SUMMONS summons, spread evenly
	local heroes = 0
	for _ in owned do
		heroes += 1
	end
	local out, played = { i = i, heroes = heroes, wins = {}, teams = {} }, {}
	for _, fill in FILLS do
		local team = fill.pick(owned, slots)
		local id = key(team)
		if not played[id] then
			local wins = 0
			for where = 1, #Campaign do
				for s = 1, SEEDS do
					wins += if fight(team, owned, where, where * 100 + s) then 1 else 0
				end
			end
			played[id] = wins
		end
		out.wins[fill.name], out.teams[fill.name] = played[id], id
	end
	return out
end

if args[1] == "worker" then -- one core's share: rosters w, w + W, w + 2W, ...
	local total, seed, slots = tonumber(args[2]) :: number, tonumber(args[3]) :: number, tonumber(args[4]) :: number
	local results = {}
	for i = tonumber(args[5]) :: number, total, tonumber(args[6]) :: number do
		table.insert(results, check(i, seed, slots))
	end
	print(serde.encode("json", results))
	return
end

local total, seed, slots = tonumber(args[1]) or 200, tonumber(args[2]) or 1, tonumber(args[3]) or 5
local all, left = {}, WORKERS
for w = 1, WORKERS do
	task.spawn(function()
		local res = process.exec("lune", { "run", "tests/lune/autofill_check", "worker", tostring(total), tostring(seed), tostring(slots), tostring(w), tostring(WORKERS) })
		if not res.ok then
			print(res.stderr)
			process.exit(1)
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

print(string.format("%d rosters, %d slots, seed %d: fights won, and rosters where the new pick wins more / fewer than each old one", #all, slots, seed))
local function line(name: string, fits: (any) -> boolean)
	local count, wins, versus = 0, {}, {}
	for _, r in all do
		if fits(r) then
			count += 1
			for _, fill in FILLS do
				wins[fill.name] = (wins[fill.name] or 0) + r.wins[fill.name]
				local v = versus[fill.name] or { 0, 0 }
				v[1] += if r.wins.new > r.wins[fill.name] then 1 else 0
				v[2] += if r.wins.new < r.wins[fill.name] then 1 else 0
				versus[fill.name] = v
			end
		end
	end
	if count == 0 then
		return
	end
	local fights, parts = count * #Campaign * SEEDS, {}
	for _, fill in FILLS do
		local text = string.format("%s %.1f%%", fill.name, 100 * wins[fill.name] / fights)
		table.insert(parts, if fill.name == "new" then text else string.format("%s (%d / %d)", text, versus[fill.name][1], versus[fill.name][2]))
	end
	print(string.format("  %-16s %4d rosters  %s", name, count, table.concat(parts, "   ")))
end
local least = 0
for _, group in GROUPS do
	local low = least
	line(group.name, function(r)
		return r.heroes > low and r.heroes <= group.most
	end)
	least = group.most
end
line("all", function()
	return true
end)
if process.env.SHOW then -- rosters where the new pick loses most
	table.sort(all, function(x, y)
		return x.wins.new - math.max(x.wins.power, x.wins.list) < y.wins.new - math.max(y.wins.power, y.wins.list)
	end)
	for n = 1, math.min(8, #all) do
		local r = all[n]
		print(string.format("  roster %d: power %d %s, list %d %s, new %d %s", r.i, r.wins.power, r.teams.power, r.wins.list, r.teams.list, r.wins.new, r.teams.new))
	end
end
print(string.format("Runtime: %d s, %d workers", os.time() - t0, WORKERS))
