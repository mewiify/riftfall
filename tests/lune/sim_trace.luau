-- Proves the Rust battle simulator (tools/battle-sim) plays exactly like the game code.
--   lune run tests/lune/sim_trace gen COUNT SEED OUT.json              random fights of every kind
--   lune run tests/lune/sim_trace trace SPECS.json OUT.txt [SHARE SHARES]
-- `trace` plays each fight with the real BattleEngine (Smart Auto on, as in the game) and writes the full
-- state of every unit after every turn. `battle-sim trace` writes the same file from Rust; the two must be
-- identical, byte for byte (tools/battle-sim/check.py does both and compares).
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local load = require("./roblox")
local Game = load("tests/lune/Game.luau")
local BattleEngine, HeroData, EnemyData, SmartAuto, Random = Game.BattleEngine, Game.HeroData, Game.EnemyData, Game.SmartAuto, Game.Random

local args = process.args

local function sorted(t: any): { string }
	local out = {}
	for k in t do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

-- Random fights -----------------------------------------------------------------
local HEROES = sorted(HeroData)
local ENEMIES = sorted(EnemyData)
local RULES = {
	"Shielded", "Chilled", "HalfHealing", "Rallied", "Swift", "Thorns", "Enrage", "RiftSurge", "LastStand",
	"Regrowth", "GuardedBack", "Flipped", "Cooldowns", "Exposed", "ShortFuse", "BurnProof", "PoisonProof", "ChillProof",
}

local function gen(count: number, seed: number): { any }
	local rng = Random.new(seed)
	local function pick(list: { any }): any
		return list[rng:NextInteger(1, #list)]
	end
	local function chance(p: number): boolean
		return rng:NextNumber() < p
	end
	-- A hero team: unique heroes, sizes like the game (1-3 front, 1-4 back), each maybe evolved.
	local function heroTeam(used: { [string]: boolean }, front: number, back: number, mults: any, evo: any)
		local team = { Front = {}, Back = {} }
		for _, r in { { "Front", front }, { "Back", back } } do
			while #team[r[1]] < r[2] do
				local id = pick(HEROES)
				if not used[id] then
					used[id] = true
					table.insert(team[r[1]], id)
					mults[id] = math.floor(rng:NextNumber(0.6, 4.5) * 1000) / 1000
					if chance(0.6) then
						evo[id] = if chance(0.5) then "A" else "B"
					end
				end
			end
		end
		return team
	end
	local function creatures(rows: { string }, max: number, scaleBoss: boolean)
		local group = {}
		for _, row in rows do
			group[row] = {}
			for _ = 1, rng:NextInteger(if row == "Front" then 1 else 0, max) do
				local id = pick(ENEMIES)
				if (id == "ClockBoss" or id == "Boss") and not scaleBoss then
					id = "Grunt"
				end
				table.insert(group[row], id)
			end
		end
		return group
	end
	local out = {}
	for i = 1, count do
		local mode = pick({ "camp", "camp", "tower", "tower", "pvp", "pvp", "boss", "duo", "duo" })
		local opts: any = { tieFirst = if chance(0.5) then "P" else "E", heroMult = {}, heroEvo = {} }
		local used = {}
		local team = heroTeam(used, rng:NextInteger(1, 2), rng:NextInteger(1, 3), opts.heroMult, opts.heroEvo)
		local enemies
		if mode == "pvp" then
			opts.enemyMult, opts.enemyEvo = {}, {}
			enemies = heroTeam({}, rng:NextInteger(1, 2), rng:NextInteger(1, 3), opts.enemyMult, opts.enemyEvo)
			opts.pvp = if chance(0.8)
				then { roundLimit = 30, suddenDeathRound = 15, suddenDeathStep = 0.25, limitRule = if chance(0.2) then "draw" else "health" }
				else { roundLimit = rng:NextInteger(5, 40) }
		elseif mode == "boss" then
			enemies = if chance(0.5) then { Front = { "ClockBoss" } } else { Front = { "Boss", "Brute" }, Back = { "Spitter", "Slinger", "Slinger" } }
			opts.enemyScale = rng:NextNumber(0.1, 2)
		elseif mode == "duo" then
			opts.partnerMult, opts.partnerEvo = {}, {}
			opts.partnerTeam = heroTeam(used, rng:NextInteger(1, 2), rng:NextInteger(1, 3), opts.partnerMult, opts.partnerEvo)
			enemies = creatures({ "Front", "Mid", "Back" }, 3, true)
			if chance(0.6) then
				opts.enemyHeroMult, opts.enemyEvo = rng:NextNumber(0.5, 4), {}
				local extra = heroTeam({}, rng:NextInteger(0, 1), rng:NextInteger(0, 2), {}, opts.enemyEvo)
				for _, row in { "Front", "Back" } do
					for _, id in extra[row] do
						table.insert(enemies[row], id)
					end
				end
			end
			opts.enemyScale = rng:NextNumber(0.5, 6)
		else
			enemies = creatures({ "Front", "Back" }, 3, chance(0.2))
			opts.enemyScale = rng:NextNumber(0.3, 5)
			if chance(0.3) then
				opts.enemyHpScale = rng:NextNumber(0.3, 5)
			end
			if mode == "tower" then
				opts.rules = {}
				for _ = 1, rng:NextInteger(1, 3) do
					table.insert(opts.rules, pick(RULES))
				end
			end
		end
		if chance(0.1) then
			opts.smartAuto = false
		end
		-- Empty rows are left out: an empty Lua table has no JSON shape of its own.
		for _, layout in { team, enemies, opts.partnerTeam } do
			for _, row in { "Front", "Mid", "Back" } do
				if layout[row] and #layout[row] == 0 then
					layout[row] = nil
				end
			end
		end
		for _, key in { "heroEvo", "enemyEvo", "partnerEvo" } do
			if opts[key] and next(opts[key]) == nil then
				opts[key] = nil
			end
		end
		table.insert(out, { id = i, mode = mode, team = team, enemies = enemies, opts = opts })
	end
	return out
end

-- Traces -------------------------------------------------------------------------
-- Integers print as integers; anything else prints as the exact bits of the number.
local function num(v: number): string
	if v == math.floor(v) and math.abs(v) < 2 ^ 53 then
		return string.format("%d", v)
	end
	local s = string.pack(">d", v)
	return "x" .. string.format(string.rep("%02x", 8), string.byte(s, 1, 8))
end

local function total(list: { any }): number
	local t = 0
	for _, b in list do
		t += b.dmg * b.ticks
	end
	return t
end

local function state(u: any): string
	local cds = {}
	for i, c in u.cooldowns do
		cds[i] = num(c)
	end
	return table.concat({
		num(u.hp), num(u.shield), if u.alive then "1" else "0", num(u.atk), num(u.spd), num(u.chill),
		if u.frozen then "1" else "0", if u.skippedLast then "1" else "0", num(u.rally),
		if u.regen then num(u.regen.ticks) else "-", if u.marked then "1" else "0", num(u.trapped), num(u.taunt),
		table.concat(cds, "/"), #u.burns .. ":" .. num(total(u.burns)), #u.poisons .. ":" .. num(total(u.poisons)),
		num(u.haste), num(u.turnsTaken), if u.undoUsed then "1" else "0",
	}, ",")
end

-- Records Smart Auto's pick each turn ("-" = it was not asked or had nothing to choose).
local choose, lastChoice = SmartAuto.choose, "-"
SmartAuto.choose = function(...)
	local c = choose(...)
	lastChoice = if c then tostring(c) else "-"
	return c
end

local function trace(spec: any): string
	local opts = table.clone(spec.opts)
	local smart = opts.smartAuto
	opts.smartAuto = nil
	local b = BattleEngine.new(spec.team, spec.enemies, opts) :: any
	if smart == false then
		b.smartAuto = false
	end
	local lines = { "F " .. spec.id }
	for _ = 1, 100000 do
		lastChoice = "-"
		local _, can = b:startTurn()
		if can then
			b:resolveAction(nil)
		end
		local result = b:endTurn()
		local units = {}
		for i, u in b.units do
			units[i] = state(u)
		end
		table.insert(lines, string.format("T %d %d %s %s %s q%d | %s", b.turn, b.round, b.current.id, if can then "1" else "0", lastChoice, #b.queue, table.concat(units, " ")))
		if result then
			table.insert(lines, "R " .. result .. " " .. b.turn)
			break
		end
	end
	return table.concat(lines, "\n")
end

if args[1] == "gen" then
	local specs = gen(tonumber(args[2]) or 1000, tonumber(args[3]) or 1)
	fs.writeFile(args[4] or "tools/battle-sim/out/specs.json", serde.encode("json", specs))
	print("wrote " .. #specs .. " fights")
elseif args[1] == "trace" then
	local specs = serde.decode("json", fs.readFile(args[2]))
	local share, shares = tonumber(args[4]) or 0, tonumber(args[5]) or 1
	local out = {}
	for i, spec in specs do
		if (i - 1) % shares == share then
			table.insert(out, trace(spec))
		end
	end
	fs.writeFile(args[3], table.concat(out, "\n") .. "\n")
else
	print("use: gen COUNT SEED OUT.json | trace SPECS.json OUT.txt [SHARE SHARES]")
end
