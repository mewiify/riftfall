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

-- Hero and enemy data, rule numbers and opponents as plain text for the fast C simulator (tools/balance/fast.c).
function TeamPower.export()
	local EnemyData = require(Shared.Combat.EnemyData)
	local out = {}
	local function row(...)
		local t = { ... }
		for i, v in t do
			t[i] = if type(v) == "number" then string.format("%.17g", v) else tostring(v)
		end
		table.insert(out, table.concat(t, " "))
	end
	for kind, data in { H = HeroData :: any, E = EnemyData :: any } do
		local ids = {}
		for id in data do
			table.insert(ids, id)
		end
		table.sort(ids)
		for _, id in ids do
			local d = data[id]
			local front, back = d.rowBuff.Front, d.rowBuff.Back
			local p = d.passive
			row("unit", kind, id, string.gsub(d.rarity, " ", ""), d.class or "-", d.hp, d.atk, d.spd, front and front.hp or 0, back and back.atk or 0,
				p.id, p.value or 0, p.team or 0, p.turns or 0, p.ambush and p.ambush.kind or "-", p.ambush and p.ambush.value or 0, #d.abilities,
				p.triggers and p.triggers[1].value or 0, p.triggers and p.triggers[1].turns or 0)
			for _, a in d.abilities do
				row("ability", a.id, a.cooldown, a.value or 0)
			end
		end
	end
	for key, v in Effects do
		if type(v) == "number" then
			row("const", "Effects." .. key, v)
		end
	end
	for key, v in BattleEngine.Tuning do
		row("const", "Tuning." .. key, v)
	end
	for key, v in require(Shared.Combat.SmartAuto).WEIGHTS do
		row("const", "SmartAuto." .. key, v)
	end
	-- AutoUse: the bonus and the numbers in the hero ability conditions fast.c copies (tools/balance/fast.c, autoUse)
	local AutoUse = require(Shared.Combat.AutoUse)
	row("const", "AutoUse.BONUS", AutoUse.BONUS)
	row("const", "AutoUse.Taunt.below", AutoUse.Abilities.Taunt.below)
	row("const", "AutoUse.EnGarde.below", AutoUse.Abilities.EnGarde.below)
	row("const", "AutoUse.Keepsake.below", AutoUse.Abilities.Keepsake.below)
	row("const", "AutoUse.Snowglobe.atLeast", AutoUse.Abilities.Snowglobe.atLeast)
	for _, g in GROUPS do
		for _, foe in g[2] :: any do
			row("foe", g[1], g[3], g[4], #foe.Front, #foe.Back, table.concat(foe.Front, " "), table.concat(foe.Back, " "))
		end
	end
	return table.concat(out, "\n")
end

return TeamPower
