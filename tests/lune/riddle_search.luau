-- Finds Daily Riddle puzzles: a fixed team and enemies that Smart Auto loses, plus a list of choices that wins.
-- Run: lune run tests/lune/riddle_search [count] [seed]   (prints puzzles as Lua, ready to paste into Riddles.luau)
-- Uses the real battle engine with speed ties set to the player's side, so a found solution always wins.
local process = require("@lune/process")
local load = require("./roblox")
local K = load("tests/lune/RiddleKit.luau")
local BattleEngine, HeroData, SmartAuto, Riddles = K.BattleEngine, K.HeroData, K.SmartAuto, K.Riddles

local want = tonumber(process.args[1]) or 5
math.randomseed(tonumber(process.args[2]) or 1)

local fronts, backs = {}, {}
for id, def in HeroData do
	if not def.event then
		table.insert(if def.row == "Front" then fronts else backs, id)
	end
end
table.sort(fronts)
table.sort(backs)
local ENEMY_FRONT = { "Grunt", "Brute", "Lurker", "Shieldbearer" }
local ENEMY_BACK = { "Slinger", "Mender", "Spitter" }

local function pickSome(list, n, used)
	local out = {}
	while #out < n do
		local id = list[math.random(#list)]
		if not used[id] then
			used[id] = true
			table.insert(out, id)
		end
	end
	return out
end

-- Plays one fight. choose(battle, step) returns the choice at each decision (nil = Smart Auto).
-- Returns the result and the choices made at the decisions.
local function play(p, choose)
	local b = BattleEngine.new(p.team, p.enemies, Riddles.battleOptions(p))
	local made = {}
	while true do
		local _, can = b:startTurn()
		if can then
			local choice = nil
			if b:needsChoice(false) then
				choice = choose(b, #made + 1)
				if choice == nil then
					choice = SmartAuto.choose(b)
				end
				table.insert(made, choice)
			end
			b:resolveAction(choice)
		end
		local r = b:endTurn()
		if r then
			return r, made
		end
	end
end

-- Every list of the first `depth` choices (later choices go to Smart Auto), and whether it wins.
local function prefixes(p, depth)
	local out = {}
	local function walk(prefix)
		local options = nil
		local r, made = play(p, function(b, step)
			if step <= #prefix then
				return prefix[step]
			elseif step == #prefix + 1 and #prefix < depth then
				options = { 0 }
				for _, i in b:readyAbilities(b.current) do
					table.insert(options, i)
				end
				return nil
			end
			return nil
		end)
		if #prefix == depth or not options then
			table.insert(out, { prefix = prefix, win = r == "win", made = made })
			return
		end
		for _, c in options :: { number } do
			local nextPrefix = table.clone(prefix)
			table.insert(nextPrefix, c)
			walk(nextPrefix)
		end
	end
	walk({})
	return out
end

local function candidate()
	local used = {}
	local nf, nb = math.random(1, 2), math.random(1, 3)
	if nf + nb < 3 then
		nb += 1
	end
	return {
		team = { Front = pickSome(fronts, nf, used), Back = pickSome(backs, nb, used) },
		enemies = { Front = pickSome(ENEMY_FRONT, math.random(1, 2), {}), Back = pickSome(ENEMY_BACK, math.random(0, 2), {}) },
	}
end

local found = 0
local seen = {}
local t0 = os.clock()
while found < want do
	local p = candidate()
	-- Raise enemy strength until Smart Auto loses, then keep the strongest level where only a few
	-- openings (the first 1 to 3 choices, then Smart Auto) still win.
	local best = nil
	for step = 0, 40 do
		p.scale = 1.5 + step * 0.15
		local auto = play(p, function() return nil end)
		if auto == "win" then
			continue
		end
		local hit = nil
		for depth = 1, 3 do
			local all = prefixes(p, depth)
			local wins = {}
			for _, x in all do
				if x.win then
					table.insert(wins, x)
				end
			end
			if #wins > 0 then
				if #all >= 3 and #wins / #all <= 0.34 then
					hit = { depth = depth, wins = #wins, of = #all, solution = wins[1].made, prefix = wins[1].prefix }
				end
				break
			end
		end
		if not hit then
			break
		end
		best = hit
		best.scale = p.scale
	end
	local key = table.concat(p.team.Front, ",") .. "|" .. table.concat(p.team.Back, ",")
	if best and not seen[key] then
		seen[key] = true
		found += 1
		p.scale, p.solution = best.scale, best.solution
		-- The hint names the hero whose choice first differs from Smart Auto, and how far into the fight.
		local watch, hero = nil, nil
		play(p, function(b, step)
			if not watch and SmartAuto.choose(b) ~= p.solution[step] then
				watch, hero = step, HeroData[b.current.def.id].name
			end
			return p.solution[step]
		end)
		local nth = ({ "first", "second", "third", "fourth", "fifth", "sixth" })[watch :: number] or "next"
		local function list(t)
			return if #t > 0 then '"' .. table.concat(t, '", "') .. '"' else ""
		end
		print(string.format(
			'\t{ team = { Front = { %s }, Back = { %s } }, enemies = { Front = { %s }, Back = { %s } }, scale = %.2f,\n\t\thint = "Smart Auto loses this one. Think hard about your %s choice: %s\'s.",\n\t\tsolution = { %s } }, -- %d of %d openings win',
			list(p.team.Front), list(p.team.Back), list(p.enemies.Front), list(p.enemies.Back),
			p.scale, nth, hero, table.concat(p.solution, ", "), best.wins, best.of))
	end
end
print(string.format("-- %d puzzles in %.0f s", found, os.clock() - t0))
