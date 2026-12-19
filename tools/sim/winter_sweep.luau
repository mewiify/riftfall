-- Winter Tower sweep worker: args = seed, teams, FIRST_SCALE, GROWTH
local process = require("@lune/process")
local serde = require("@lune/serde")
-- Run from the repo root: lune run tools/sim/winter_sweep.luau <seed> <teams> [FIRST_SCALE] [GROWTH]
-- Prints JSON: best floor cleared per (level:stars) tier. Run 4 copies at once for 4 cores.
local load = require("../../tests/lune/roblox")
local seed, N = tonumber(process.args[1]), tonumber(process.args[2])
math.randomseed(seed)
local Game = load("tests/lune/Game.luau")
local BE, Rules, HeroData, Config, W = Game.BattleEngine, Game.Rules, Game.HeroData, Game.Config, Game.EventTower
local Winter = Game.Events.get("Winter")
if process.args[3] then Winter.tower.firstScale = tonumber(process.args[3]) end
if process.args[4] then Winter.tower.growth = tonumber(process.args[4]) end

local ids = {}
for id in HeroData do table.insert(ids, id) end
table.sort(ids)
local TIERS = { { 1, 1 }, { 10, 1 }, { 15, 2 }, { 20, 3 }, { 25, 3 }, { 25, 4 }, { 28, 4 }, { 28, 5 }, { 30, 4 }, { 30, 5 } }
local out = {}
local fights = 0
for i = 1, N do
	local t = TIERS[math.random(#TIERS)]
	local policy = if math.random() < 0.5 then "auto" else "random"
	local pick, owned, mult = {}, {}, {}
	while #pick < 5 do local id = ids[math.random(#ids)]; if not table.find(pick, id) then table.insert(pick, id) end end
	for _, id in pick do
		local l = math.clamp(t[1] + math.random(-2, 0), 1, 30)
		owned[id] = { level = l, stars = t[2], dupes = 0, goldSpent = 0, coresSpent = 0 }
		mult[id] = Config.statMultiplier(l, t[2])
	end
	local team = Rules.autoFill(owned, 5)
	local n = 1
	while n < 200 do
		local f = W.floor(Winter, n)
		local rules = {}
		for _, r in f.rules do table.insert(rules, r.id) end
		local b = BE.new(team, f.enemies, { heroMult = mult, enemyScale = f.scale, enemyHpScale = f.hpScale, rules = rules })
		local res
		fights += 1
		while true do
			local _, canAct = b:startTurn()
			if canAct then
				local choice = nil
				if policy == "random" and b:needsChoice(false) then
					local opts = { 0 }
					for _, a in b:readyAbilities(b.current) do table.insert(opts, a) end
					choice = opts[math.random(#opts)]
				end
				b:resolveAction(choice)
			end
			res = b:endTurn()
			if res then break end
		end
		if res ~= "win" then break end
		n += 1
	end
	local k = t[1] .. ":" .. t[2]
	out[k] = out[k] or {}
	table.insert(out[k], n - 1)
end
print(serde.encode("json", { best = out, fights = fights }))
