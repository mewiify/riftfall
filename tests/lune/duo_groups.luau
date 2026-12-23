-- Measures how tough each Duo floor is: the factor on its enemy numbers at which random pairs of the
-- given strength win half their fights (higher = easier). Use it to retune LATE_ADJ / MIXED_ADJ / LINEUP_ADJ.
-- In the repo folder:  lune run tests/lune/duo_groups <pair strength> "<floor list, e.g. 21,22,23>"
local process = require("@lune/process")
local Sim = require("./roblox")("tests/lune/DuoSim.luau")
local BattleEngine, DuoTower = Sim.BattleEngine, Sim.DuoTower
local P = tonumber(process.args[1]) or 3
local which = process.args[2] -- floor numbers to measure, comma list
local rng = Sim.Random.new(11)
local teams = {}
for i = 1, 40 do teams[i] = { Sim.layout(Sim.randomTeam(rng, 5), 2), Sim.layout(Sim.randomTeam(rng, 5), 2), rng:NextInteger(1, 2^30) } end
local function mults(t)
	local m = {}
	for _, l in { t[1], t[2] } do for _, r in { l.Front, l.Back } do for _, id in r do m[id] = P end end end
	return m
end
local function rate(layout, scale, hero, stars)
	local w = 0
	for _, t in teams do
		math.randomseed(t[3])
		local m = mults(t)
		local b = BattleEngine.new(t[1], layout, { heroMult = m, partnerTeam = t[2], partnerMult = m, enemyScale = scale, enemyHpScale = scale, enemyHeroMult = hero, enemyHeroStars = stars })
		while true do
			local _, c = b:startTurn()
			if c then b:resolveAction(nil) end
			local r = b:endTurn()
			if r then if r == "win" then w += 1 end break end
		end
	end
	return w / #teams
end
-- factor f (times the floor's own numbers) at which the pairs win half the time
for n in string.gmatch(which, "%d+") do
	n = tonumber(n)
	local f = DuoTower.floor(n)
	local lo, hi = 0.2, 5
	for _ = 1, 12 do
		local mid = math.sqrt(lo * hi)
		if rate(f.enemies, f.scale * mid, f.heroMult * mid, f.heroStars) > 0.5 then lo = mid else hi = mid end
	end
	print(string.format("%d %.3f", n, math.sqrt(lo * hi)))
end
