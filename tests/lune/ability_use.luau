-- Smart Auto usage: how often each ability of the named heroes is picked on turns when it is ready.
-- Random 5-hero teams with the hero in them, against random hero teams, all at the same level.
--   lune run tests/lune/ability_use HERO[,HERO...] [fights per hero] [seed]
-- An ability picked on under about 5% of its ready turns needs a scoring or AutoUse fix (or a reason).
local process = require("@lune/process")
local G = require("./roblox")("tests/lune/Game.luau")
local TeamPower = require("./roblox")("tests/lune/TeamPower.luau")

local heroes = string.split(process.args[1] or "", ",")
local fights = tonumber(process.args[2]) or 300
local rng = G.Random.new(tonumber(process.args[3]) or 1)
local watch, ready, picked = {}, {}, {}
for _, id in heroes do
	assert(G.HeroData[id], "unknown hero " .. id)
	watch[id] = true
end

local choose = G.SmartAuto.choose
G.SmartAuto.choose = function(b: any, ...: any): number?
	local u = b.current
	local pick = choose(b, ...)
	if u and watch[u.def.id] then
		for _, i in b:readyAbilities(u) do
			local id = u.def.abilities[i].id
			ready[id] = (ready[id] or 0) + 1
		end
		if pick and pick > 0 then
			local id = u.def.abilities[pick].id
			picked[id] = (picked[id] or 0) + 1
		end
	end
	return pick
end

local level = {}
for id in G.HeroData do
	level[id] = 3
end
for _, id in heroes do
	local played = 0
	while played < fights do
		local team = TeamPower.random(1, rng:NextInteger(1, 1e9))[1]
		if table.find(team.Front, id) or table.find(team.Back, id) then
			played += 1
			local foe = TeamPower.random(1, rng:NextInteger(1, 1e9))[1]
			local b = G.BattleEngine.new(team, foe, {
				heroMult = level,
				enemyMult = level,
				pvp = { roundLimit = 30, suddenDeathRound = 15, suddenDeathStep = 0.25 },
				tieFirst = if played % 2 == 0 then "E" else "P",
			})
			repeat
				local _, can = b:startTurn()
				if can then
					b:resolveAction(nil)
				end
			until b:endTurn()
		end
	end
	for _, a in G.HeroData[id].abilities do
		local r, p = ready[a.id] or 0, picked[a.id] or 0
		print(string.format("%-16s %-12s ready %5d  picked %5d  %5.1f%%", id, a.id, r, p, if r > 0 then 100 * p / r else 0))
	end
end
