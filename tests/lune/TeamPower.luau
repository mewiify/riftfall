-- Measures how strong teams of 5 are with the real combat code: every hero at the same level, always on Auto.
-- A team's strength is how far the other side can be scaled up before the team stops winning (a log, so
-- +0.10 is about 10% stronger). camp = campaign groups, pvp = other hero teams, boss = the two bosses.
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local Effects = require(Shared.Combat.Effects)
local HeroData = require(Shared.Combat.HeroData)

local TeamPower = {}
local LEVEL = 3 -- every hero's stat multiplier, about mid game
local STEPS = 7

local CAMP = {
	{ Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger", "Slinger" } },
	{ Front = { "Shieldbearer", "Brute" }, Back = { "Spitter", "Spitter", "Mender" } },
	{ Front = { "Lurker", "Lurker" }, Back = { "Spitter", "Slinger", "Mender" } },
	{ Front = { "Grunt", "Grunt" }, Back = { "Spitter", "Spitter", "Slinger" } },
	{ Front = { "Shieldbearer", "Shieldbearer" }, Back = { "Slinger", "Slinger", "Slinger" } },
	{ Front = { "Lurker", "Brute" }, Back = { "Slinger", "Slinger", "Mender" } },
}
local BOSS = { { Front = { "Boss", "Brute" }, Back = { "Spitter", "Slinger", "Slinger" } }, { Front = { "ClockBoss" }, Back = {} } }

-- Where a hero can stand. The flex heroes are measured in both rows (Pyre's kit only suits the back).
local rows = { Front = {}, Back = {} }
for id, def in HeroData do
	if def.rowBuff.Front and id ~= "Pyre" then
		table.insert(rows.Front, id)
	end
	if def.rowBuff.Back then
		table.insert(rows.Back, id)
	end
end
table.sort(rows.Front)
table.sort(rows.Back)

local function randomTeam(rng)
	local used, team = {}, { Front = {}, Back = {} }
	for _, row in { { "Front", 2 }, { "Back", 3 } } do
		while #team[row[1]] < row[2] do
			local pool = rows[row[1]]
			local id = pool[rng:NextInteger(1, #pool)]
			if not used[id] then
				used[id] = true
				table.insert(team[row[1]], id)
			end
		end
		table.sort(team[row[1]])
	end
	return team
end
function TeamPower.random(n, seed)
	local rng, list = Random.new(seed), {}
	for _ = 1, n do
		table.insert(list, randomTeam(rng))
	end
	return list
end
local PANEL = TeamPower.random(8, 77)

local all = {}
for id in HeroData do
	all[id] = LEVEL
end
local function wins(team, foe, kind, scale, tie)
	local opts = { heroMult = all, tieFirst = tie } :: any
	if kind == "pvp" then
		local mult = {}
		for id in HeroData do
			mult[id] = LEVEL * scale
		end
		opts.enemyMult, opts.pvp = mult, { roundLimit = 30, suddenDeathRound = 15, suddenDeathStep = 0.25 }
	else
		opts.enemyScale = scale
	end
	local b = BattleEngine.new(team, foe, opts)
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

local GROUPS = { { "camp", CAMP, 1, 20 }, { "pvp", PANEL, 0.25, 4 }, { "boss", BOSS, 0.1, 8 } }
function TeamPower.strength(team)
	local out = {}
	for _, g in GROUPS do
		local sum = 0
		for i, foe in g[2] :: any do
			local low, high = math.log(g[3]), math.log(g[4])
			for _ = 1, STEPS do
				local mid = (low + high) / 2
				if wins(team, foe, g[1], math.exp(mid), if i % 2 == 0 then "P" else "E") then
					low = mid
				else
					high = mid
				end
			end
			sum += (low + high) / 2
		end
		out[g[1]] = sum / #(g[2] :: any)
	end
	return out
end

-- { ["HeroData.Stoker.atk"] = 110, ["Effects.BURN_RATIO"] = 0.4 } tries numbers without editing the game.
function TeamPower.set(changes)
	local roots = { HeroData = HeroData, Effects = Effects, Tuning = BattleEngine.Tuning } :: any
	for path, value in changes do
		local keys = string.split(path, ".")
		local at = roots
		for i = 1, #keys - 1 do
			at = at[tonumber(keys[i]) or keys[i]]
		end
		local last = tonumber(keys[#keys]) or keys[#keys]
		assert(at[last] ~= nil, path .. " does not exist")
		at[last] = value
	end
end

return TeamPower
