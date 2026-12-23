-- Finds Daily Challenges: a pool of 10 heroes and an enemy team with a weakness, where the team that uses the
-- day's niche synergy wins on auto and the obvious strong teams lose.
-- Run: lune run tests/lune/challenge_search <kind> [count] [seed] [core|-] [fast|slow|verify|diag] [maxTries]
-- (prints entries, one per line; core: comma-separated hero ids to try another core, - keeps the kind's own)
-- Kinds are the keys of KINDS below. tests/lune/challenge_build.luau joins the output with the day names.
--
-- For each try: build the pool (the synergy's core heroes, helpers that fit, and strong decoys that don't),
-- then find, with the real battle engine on auto, the strongest enemy level each 5-hero team can beat.
-- A try is kept when the best team with the core beats a level that no team without the core can, by a clear gap,
-- and the teams Auto Fill and Power Fill would pick from the pool lose. Every number is an example number.
local process = require("@lune/process")
local stdio = require("@lune/stdio")
local load = require("./roblox")
local K = load("tests/lune/ChallengeKit.luau")
local BattleEngine, HeroData, Rules = K.BattleEngine, K.HeroData, K.Rules

local POWER = 3 -- must match DailyChallenge.POWER
local GAP = 1.08 -- the core team must beat an enemy level at least 8% higher than any team without the core
local LEVEL = 1.04 -- the enemy level is set 4% above the best team without the core
local MAX_WINNERS = 40 -- at most this many of the 252 teams (default rows) may win
local MARGIN = 0.03 -- the answer still wins 3% above the chosen level, and every losing team still loses 3% below it
-- Heroes that won almost every challenge they were in (the balance review): never decoys, and helpers only where named.
local NOT_DECOYS = { Puppeteer = true, Conductor = true, Riftwalker = true }

local kindName = process.args[1] or "thaw"
local want = tonumber(process.args[2]) or 1
local seed = tonumber(process.args[3]) or 1

-- A small seeded random number generator, so a run can be repeated exactly.
local state = seed * 7919 + 17
local function rand(n: number): number
	state = (state * 1103515245 + 12345) % 2147483648
	return (state // 65536) % n + 1
end
local function pickFrom(list: { string }, n: number, used: { [string]: boolean }): { string }?
	local free = {}
	for _, id in list do
		if not used[id] then
			table.insert(free, id)
		end
	end
	if #free < n then
		return nil
	end
	local out = {}
	for _ = 1, n do
		local id = table.remove(free, rand(#free)) :: string
		used[id] = true
		table.insert(out, id)
	end
	return out
end
local function some(list: { string }, lo: number, hi: number): { string }
	local out = {}
	for _ = 1, lo + rand(hi - lo + 1) - 1 do
		table.insert(out, list[rand(#list)])
	end
	return out
end

local FRONT = { "Grunt", "Brute", "Lurker", "Shieldbearer" }
local BACK = { "Slinger", "Mender", "Spitter" }

type Kind = {
	trait: string?,
	core: { string },
	helpers: { string },
	enemies: () -> { Front: { string }, Back: { string } },
}

local KINDS: { [string]: Kind } = {
	-- Skater chills its target every hit, and Frostbitten enemies take 30% more while Chilled. Frost Knight is a
	-- helper: tested as the core (alone or with Skater) it added about what a Guard adds, so the gap never opened.
	thaw = { trait = "Frostbitten", core = { "Skater" },
		helpers = { "FrostKnight", "Guard", "Warden", "Drummer", "Baker", "Brewer", "Lamplighter", "Herbalist" },
		enemies = function() return { Front = some(FRONT, 1, 2), Back = some(BACK, 1, 3) } end },
	kindling = { trait = "DryBark", core = { "Pyre", "Stoker" },
		helpers = { "Riftwalker", "Guard", "Warden", "Mason", "Baker", "Drummer", "Herbalist" },
		enemies = function() return { Front = some(FRONT, 1, 2), Back = some(BACK, 1, 3) } end },
	-- Falconer Marks and hits Marked enemies harder; Exposed doubles the Marked bonus. Few, sturdy enemies with a
	-- Mender keep the fight long enough for the Marks to pay off.
	hunt = { trait = "Exposed", core = { "Falconer" },
		helpers = { "StormCaller", "Guard", "Warden", "Brewer", "Herbalist", "Lancer" },
		enemies = function() return { Front = some({ "Brute", "Grunt" }, 1, 2), Back = some({ "Slinger", "Mender" }, 1, 2) } end },
	ironwall = { trait = "Ironhide", core = { "Alchemist", "Beekeeper" },
		helpers = { "Tracker", "Pyre", "Stoker", "Guard", "Warden", "Baker", "Herbalist", "Mason" },
		enemies = function() return { Front = some(FRONT, 1, 2), Back = some(BACK, 1, 3) } end },
	storm = { trait = "Cursed", core = { "StormCaller", "Riftwalker" },
		helpers = { "Falconer", "Sniper", "Guard", "Warden", "Drummer", "Brewer", "Baker" },
		enemies = function() return { Front = some(FRONT, 2, 2), Back = some(BACK, 3, 3) } end },
	shadow = { trait = nil, core = { "Puppeteer" },
		helpers = { "Guard", "Warden", "StormCaller", "Baker", "Lamplighter", "Duelist", "Mason", "Herbalist" },
		enemies = function() return { Front = { "Brute" }, Back = some(BACK, 1, 3) } end },
	-- Acrobat's attacks skip the front row. A sturdy wall (Shieldbearer plus one more) guards a single Slinger, so the
	-- team that goes around the wall wins. Lancer and Sniper (who also reach the back) are helpers. Tested with
	-- Menders in the back row too: they made the gap close, so the back door is now a Slinger.
	backdoor = { trait = nil, core = { "Acrobat" },
		helpers = { "Lancer", "Sniper", "Guard", "Warden", "Drummer", "Brewer", "Falconer", "Baker", "Mason" },
		enemies = function()
			return { Front = { "Shieldbearer", ({ "Brute", "Shieldbearer", "Grunt" })[rand(3)] }, Back = { "Slinger" } }
		end },
	hour = { trait = nil, core = { "Timekeeper" },
		helpers = { "Guard", "Skater", "Brewer", "Drummer", "Baker", "Herbalist", "Stoker", "Falconer", "Mason", "Brawler", -- Common
			"Acrobat", "Lancer", "IceFisher", "Tracker", "Beekeeper", "Bellringer", -- Rare
			"Warden", "Duelist", "Sniper", "StormCaller", "Lamplighter", -- Epic
			"Pyre", "Alchemist", "FrostKnight" }, -- Legendary
		enemies = function() return { Front = some(FRONT, 1, 2), Back = some(BACK, 1, 3) } end },
	papercuts = { trait = nil, core = { "Duelist", "Brawler" },
		helpers = { "Guard", "Warden", "Baker", "Lamplighter", "Herbalist", "Drummer", "Brewer" },
		enemies = function() return { Front = some({ "Grunt", "Lurker" }, 2, 2), Back = some({ "Slinger" }, 3, 3) } end },
	-- Lamplighter heals through the Spitters' Poison while two Lurkers jump the front row and hit the back row; her
	-- overheal turns into Shields (Mason, a helper, hits harder with one). Tested with Lamplighter and Mason as the
	-- core: teams with Lamplighter but no Mason were as strong, so the gap never opened. No other healers in the pool.
	shine = { trait = nil, core = { "Lamplighter" },
		helpers = { "Mason", "Guard", "Warden", "Bellringer", "Drummer", "Brewer" },
		enemies = function() return { Front = { "Lurker", "Lurker" }, Back = some({ "Spitter" }, 1, 2) } end },
}

local kind = KINDS[kindName]
assert(kind, "unknown kind " .. kindName)
if process.args[4] and process.args[4] ~= "" and process.args[4] ~= "-" then -- try another core: comma-separated hero ids
	kind.core = string.split(process.args[4], ",")
end

-- For trying out a kind without editing it: CS_HELPERS="A,B,C" replaces the helpers, and CS_ENEMIES replaces
-- the enemy generator with a Luau expression that can use some, rand, FRONT and BACK, e.g.
-- CS_ENEMIES='{ Front = some({ "Brute" }, 1, 2), Back = some(BACK, 2, 3) }'
if process.env.CS_TRAIT then -- CS_TRAIT="Cursed" gives the kind a trait ("-" for none)
	kind.trait = if process.env.CS_TRAIT == "-" then nil else process.env.CS_TRAIT
end
if process.env.CS_HELPERS then
	kind.helpers = string.split(process.env.CS_HELPERS, ",")
end
if process.env.CS_ENEMIES then
	local luau = require("@lune/luau")
	local make = luau.load("return function() return " .. process.env.CS_ENEMIES .. " end",
		{ environment = { some = some, rand = rand, FRONT = FRONT, BACK = BACK, table = table } })
	kind.enemies = make()
end

-- Every non-event hero, strongest first by Rules' power, for the decoys.
local all = {}
for id, def in HeroData do
	if not def.event then
		table.insert(all, id)
	end
end
local power = {}
for _, id in all do
	power[id] = Rules.power(id, Rules.newHero())
end
table.sort(all, function(a, b)
	if power[a] ~= power[b] then
		return power[a] > power[b]
	end
	return a < b
end)

local RARITIES = { "Common", "Rare", "Epic", "Legendary" }

-- Each row sorted by id, as DailyChallenge.normalize does on the server: the order inside a row is not the player's
-- choice, so the fight checked here is the one the server will run.
local function normalize(team)
	local front, back = table.clone(team.Front), table.clone(team.Back)
	table.sort(front)
	table.sort(back)
	return { Front = front, Back = back }
end

local function wins(team, enemies, scale: number): boolean
	team = normalize(team)
	local mult = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			mult[id] = POWER
		end
	end
	local b = BattleEngine.new(team, enemies, { heroMult = mult, enemyScale = scale, tieFirst = "P", trait = kind.trait })
	while true do
		local _, can = b:startTurn()
		if can then
			b:resolveAction(nil)
		end
		local r = b:endTurn()
		if r then
			return r == "win"
		end
	end
end

-- The highest enemy level (to 0.02) that the team beats, searching up from `from`, which it is known to beat.
local function maxWin(team, enemies, from: number): number
	local lo, step = from, 0.5
	while lo < 40 and wins(team, enemies, lo + step) do
		lo += step
		step *= 2
	end
	local hi = lo + step
	while hi - lo > 0.02 do
		local mid = (lo + hi) / 2
		if wins(team, enemies, mid) then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

local function hasCore(ids: { string }): boolean
	for _, c in kind.core do
		if not table.find(ids, c) then
			return false
		end
	end
	return true
end

local function subsets(pool: { string }): { { string } }
	local out = {}
	local pick = {}
	local function walk(from: number)
		if #pick == 5 then
			table.insert(out, table.clone(pick))
			return
		end
		for i = from, #pool do
			table.insert(pick, pool[i])
			walk(i + 1)
			table.remove(pick)
		end
	end
	walk(1)
	return out
end

local function makePool(): ({ string }?, any)
	local used: { [string]: boolean } = {}
	for _, c in kind.core do
		used[c] = true
	end
	local helpers: { string }?
	if kindName == "hour" then
		-- One helper of each rarity below Mythic, so the team with Timekeeper has every rarity.
		helpers = {}
		for _, rarity in RARITIES do
			local list = {}
			for _, id in kind.helpers do
				if HeroData[id].rarity == rarity then
					table.insert(list, id)
				end
			end
			local one = pickFrom(list, 1, used)
			if not one then
				return nil
			end
			table.insert(helpers :: { string }, one[1])
		end
	else
		helpers = pickFrom(kind.helpers, 5 - #kind.core, used)
	end
	if not helpers then
		return nil
	end
	-- Decoys: strong heroes that are not part of the synergy, mostly from the top of the power list.
	local avoid = table.clone(used)
	if kindName ~= "hour" then
		for _, id in kind.helpers do
			avoid[id] = true
		end
	end
	local top = {}
	for _, id in all do
		if not avoid[id] and not NOT_DECOYS[id] and id ~= "Timekeeper" and #top < 12 then
			table.insert(top, id)
		end
	end
	local decoys = pickFrom(top, 5, avoid)
	if not decoys then
		return nil
	end
	local pool = table.clone(kind.core)
	for _, id in helpers do
		table.insert(pool, id)
	end
	for _, id in decoys do
		table.insert(pool, id)
	end
	local enemies = kind.enemies()
	return pool, enemies
end

-- Sum of Rules' power over a team, to guess which teams are strongest.
local function teamPower(ids: { string }): number
	local total = 0
	for _, id in ids do
		total += power[id] or 0
	end
	return total
end

-- Decides whether a pool and enemy team make a challenge. With `fast`, cheap early checks come first.
-- They reject only tries the full check would reject too, assuming that a team that beats an enemy level
-- also beats every lower one (args[5] = "verify" runs both ways on every try and reports any difference):
--  * The core teams are scanned first, in the same order (their best level, mCore, does not depend on the
--    other teams, so it comes out the same).
--  * The fill teams are tested at mCore * LEVEL / GAP. If the gap check passes, the chosen level is at most
--    that, so a fill team that wins there would also win at the chosen level and fail the fill check.
--  * Every team without the core (strongest summed power first) is tested at mCore / GAP + 0.021. A win
--    there means the full scan's mOther ends above mCore / GAP (maxWin lands within 0.02 of the top level
--    a team beats), so the gap check fails.
--  * The teams without the core are then scanned in the same order as before for the exact mOther, and the
--    scan stops as soon as the gap check can no longer pass (mOther only grows; no assumption needed).
local function evaluate(pool: { string }, enemies, fast: boolean)
	local teams = subsets(pool)
	local mOther, mCore, answer = 0.3, 0.3, nil
	-- The teams without the core, strongest guess first: the early checks try them in this order.
	local others = {}
	for _, ids in teams do
		if not hasCore(ids) then
			table.insert(others, ids)
		end
	end
	table.sort(others, function(a, b)
		local pa, pb = teamPower(a), teamPower(b)
		if pa ~= pb then
			return pa > pb
		end
		return table.concat(a, ",") < table.concat(b, ",")
	end)
	if fast then
		for _, ids in teams do
			if hasCore(ids) then
				local team = Rules.arrange(ids)
				if wins(team, enemies, mCore + 0.02) then
					mCore = maxWin(team, enemies, mCore + 0.02)
					answer = team
				end
			end
		end
		if not answer then
			return nil, string.format("gap %.2f vs ?", mCore)
		end
		local early = mCore * LEVEL / GAP
		local owned = {}
		for _, id in pool do
			owned[id] = Rules.newHero()
		end
		if wins(Rules.powerFill(owned, 5), enemies, early) or wins(Rules.autoFill(owned, 5), enemies, early) then
			return nil, "fill wins early"
		end
		local gapLevel = mCore / GAP + 0.021
		for _, ids in others do
			if wins(Rules.arrange(ids), enemies, gapLevel) then
				return nil, "gap early"
			end
		end
		for _, ids in teams do
			local team = if hasCore(ids) then nil else Rules.arrange(ids)
			if team and wins(team, enemies, mOther + 0.02) then
				mOther = maxWin(team, enemies, mOther + 0.02)
				if mCore < mOther * GAP then
					return nil, string.format("gap %.2f vs %.2f+", mCore, mOther)
				end
			end
		end
	else
		for _, ids in teams do
			local team = Rules.arrange(ids)
			if hasCore(ids) then
				if wins(team, enemies, mCore + 0.02) then
					mCore = maxWin(team, enemies, mCore + 0.02)
					answer = team
				end
			elseif wins(team, enemies, mOther + 0.02) then
				mOther = maxWin(team, enemies, mOther + 0.02)
			end
		end
	end
	if not answer or mCore < mOther * GAP then
		return nil, string.format("gap %.2f vs %.2f", mCore, mOther)
	end
	-- Just above what the best team without the core can beat, so most teams built around the core win too.
	local scale = math.floor(math.min(mOther * LEVEL, (mCore + mOther) / 2) * 100) / 100
	if not wins(answer, enemies, scale) or not wins(answer, enemies, scale * (1 + MARGIN)) then
		return nil, "answer lost at or above the level" -- both, since a win at one level doesn't always mean a win just below it
	end
	local below = scale * (1 - MARGIN)
	-- Checks at the chosen level: nothing without the core wins, few teams win, and the fill buttons lose.
	-- A team without the core must lose in every row layout (2 front, 3 back), not just the default one.
	local winners = 0
	for _, ids in teams do
		if hasCore(ids) then
			if wins(Rules.arrange(ids), enemies, scale) then
				winners += 1
			end
		else
			for a = 1, 4 do
				for b = a + 1, 5 do
					local team = { Front = { ids[a], ids[b] }, Back = {} }
					for i, id in ids do
						if i ~= a and i ~= b then
							table.insert(team.Back, id)
						end
					end
					if wins(team, enemies, below) then
						return nil, "nocore wins"
					end
				end
			end
		end
	end
	if winners > MAX_WINNERS then
		return nil, "too many winners " .. winners
	end
	local owned = {}
	for _, id in pool do
		owned[id] = Rules.newHero()
	end
	if wins(Rules.powerFill(owned, 5), enemies, below) or wins(Rules.autoFill(owned, 5), enemies, below) then
		return nil, "a fill team wins"
	end
	pool = table.clone(pool)
	table.sort(pool)
	return {
		enemies = enemies,
		scale = scale,
		pool = pool,
		answer = answer,
		winners = winners,
		gap = mCore / mOther,
	}
end

-- args[5]: "slow" turns the early check off; "verify" runs both on every try and reports any difference.
local mode = process.args[5] or "fast"

local function tryOne()
	local pool, enemies = makePool()
	if not pool then
		return nil
	end
	if mode == "diag" then
		-- What decides the try: the best core team and the best team without it (default rows), and the fills.
		local teams = subsets(pool :: { string })
		local mOther, mCore, bestCore, bestOther = 0.3, 0.3, nil, nil
		for _, ids in teams do
			local team = Rules.arrange(ids)
			if hasCore(ids) then
				if wins(team, enemies, mCore + 0.02) then
					mCore, bestCore = maxWin(team, enemies, mCore + 0.02), team
				end
			elseif wins(team, enemies, mOther + 0.02) then
				mOther, bestOther = maxWin(team, enemies, mOther + 0.02), team
			end
		end
		local owned = {}
		for _, id in pool :: { string } do
			owned[id] = Rules.newHero()
		end
		local function show(t): string
			return if t then table.concat(t.Front, ",") .. " / " .. table.concat(t.Back, ",") else "-"
		end
		local pf, af = Rules.powerFill(owned, 5), Rules.autoFill(owned, 5)
		stdio.ewrite(string.format("-- diag %s | %s\n   core %.2f %s\n   other %.2f %s  (ratio %.2f)\n   power fill %.2f %s, auto fill %.2f %s\n",
			table.concat(enemies.Front, ","), table.concat(enemies.Back, ","), mCore, show(bestCore), mOther, show(bestOther),
			mCore / mOther, maxWin(pf, enemies, 0.3), show(pf), maxWin(af, enemies, 0.3), show(af)))
		return nil, "diag"
	end
	if mode == "verify" then
		local a, whyA = evaluate(pool :: { string }, enemies, false)
		local b, whyB = evaluate(pool :: { string }, enemies, true)
		local same = (a == nil) == (b == nil)
		if a and b then
			same = a.scale == b.scale and a.gap == b.gap and a.winners == b.winners
				and table.concat(a.answer.Front, ",") == table.concat(b.answer.Front, ",")
				and table.concat(a.answer.Back, ",") == table.concat(b.answer.Back, ",")
		end
		stdio.ewrite(string.format("-- verify: slow %s / fast %s%s\n", if a then "ACCEPT" else tostring(whyA),
			if b then "ACCEPT" else tostring(whyB), if same then "" else "  <<< DIFFERENT"))
		return a, whyA
	end
	return evaluate(pool :: { string }, enemies, mode ~= "slow")
end

local function list(t: { string }): string
	return if #t > 0 then '"' .. table.concat(t, '", "') .. '"' else ""
end

local found, tries, seen = 0, 0, {}
local reasons = {}
local t0 = os.clock()
local maxTries = tonumber(process.args[6]) or want * 40 -- args[6]: stop after this many tries
while found < want and tries < maxTries do
	tries += 1
	local c, why = tryOne()
	if c then
		local key = table.concat(c.pool, ",") .. "|" .. table.concat(c.enemies.Front, ",") .. "|" .. table.concat(c.enemies.Back, ",")
		if not seen[key] then
			seen[key] = true
			found += 1
			print(string.format(
				'{ kind = "%s", enemies = { Front = { %s }, Back = { %s } }, scale = %.2f, pool = { %s }, answer = { Front = { %s }, Back = { %s } } }, -- %d winners, gap %.2f',
				kindName, list(c.enemies.Front), list(c.enemies.Back), c.scale, list(c.pool), list(c.answer.Front), list(c.answer.Back), c.winners, c.gap))
		end
	else
		local r = (why or "nopool"):match("^%a+") or "?"
		reasons[r] = (reasons[r] or 0) + 1
	end
end
local parts = {}
for r, n in reasons do
	table.insert(parts, r .. "=" .. n)
end
stdio.ewrite(string.format("-- %s: %d found in %d tries, %.0f s (%s)\n", kindName, found, tries, os.clock() - t0, table.concat(parts, ", ")))
