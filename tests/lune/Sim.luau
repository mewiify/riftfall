-- Plays whole new-player careers (summon, level, fight, replay) with the game's real combat code.
-- Run it with `lune run tests/lune/balance` (see that file).
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Rules = require(Shared.Progression.Rules)

local Sim = {}
local RANK = Config.RarityRank

-- Same pool rule as HubService: no shard heroes and no event heroes.
local pools = {}
for id, def in HeroData do
	if not Config.ShardHeroes[id] and not (def :: any).event then
		pools[def.rarity] = pools[def.rarity] or {}
		table.insert(pools[def.rarity], id)
	end
end
for _, list in pools do
	table.sort(list)
end
Sim.pools = pools

local function atLeast(r, min)
	return if RANK[r] >= RANK[min] then r else min
end
local function summonOne(p, force)
	local roll, rarity = p.rng:NextNumber(0, 100), "Common"
	for _, e in Config.RarityOdds do
		if roll < e.chance then
			rarity = e.rarity
			break
		end
		roll -= e.chance
	end
	if force then
		rarity = atLeast(rarity, force)
	end
	if p.pity.Mythic + 1 >= Config.Pity.Mythic then
		rarity = atLeast(rarity, "Mythic")
	elseif p.pity.Legendary + 1 >= Config.Pity.Legendary then
		rarity = atLeast(rarity, "Legendary")
	elseif p.pity.Epic + 1 >= Config.Pity.Epic then
		rarity = atLeast(rarity, "Epic")
	end
	for _, r in { "Epic", "Legendary", "Mythic" } do
		p.pity[r] = if RANK[rarity] >= RANK[r] then 0 else p.pity[r] + 1
	end
	local pool = pools[rarity]
	Rules.grantHero(p.heroes, pool[p.rng:NextInteger(1, #pool)], p)
	return RANK[rarity]
end
local function tenPull(p, guarantee)
	local best = 0
	for i = 1, 10 do
		local force = if i == 10 and guarantee and best < RANK[guarantee] then guarantee else nil
		best = math.max(best, summonOne(p, force))
	end
	p.pulls += 10
end

-- Spends everything a player would: ten-pulls, stars, then gold on the team's lowest levels.
local function upgrade(p)
	while p.gems >= Config.SummonTenCost and p.pulls < (p.maxTen or math.huge) * 10 do
		p.gems -= Config.SummonTenCost
		tenPull(p, if p.firstTen then nil else Config.FirstTenGuarantee)
		p.firstTen = true
	end
	-- Star-ups that cost gold are bought the way a sensible player would: only for team heroes, and only
	-- when the stat gain per gold beats the best level-up the team can buy right now (levels are far
	-- cheaper per stat, so gold stars mostly wait until levels run out or are blocked by Rift Cores).
	local inTeam, levelValue = {}, 0
	for _, row in if p.team then { p.team.Front, p.team.Back } else {} do
		for _, id in row do
			local h = p.heroes[id]
			inTeam[h] = true
			local gold, cores = Rules.levelCost(h)
			if gold and p.cores >= cores then
				local gain = Config.statMultiplier(h.level + 1, h.stars) / Config.statMultiplier(h.level, h.stars) - 1
				levelValue = math.max(levelValue, gain / gold)
			end
		end
	end
	for _, h in if p.noStars then {} else p.heroes do
		local cost = Rules.starCost(h)
		while cost and h.dupes >= cost do
			local price = Rules.starGoldCost(h) :: number
			if price > 0 then
				local gain = Config.statMultiplier(h.level, h.stars + 1) / Config.statMultiplier(h.level, h.stars) - 1
				if p.gold < price or not inTeam[h] or gain / price < levelValue then
					break
				end
			end
			p.gold -= price
			h.dupes -= cost
			h.stars += 1
			cost = Rules.starCost(h)
		end
	end
	local slots = Config.teamSlots(Rules.playerLevel(p.xp))
	if not p.casual then
		p.team = Rules.autoFill(p.heroes, slots)
	else
		local ids = {}
		for id in p.heroes do
			table.insert(ids, id)
		end
		if #ids * 10 + slots ~= p.picked then -- picks again only with new heroes or a new slot
			p.picked = #ids * 10 + slots
			table.sort(ids)
			p.team = { Front = {}, Back = {} }
			while slots > 0 and #ids > 0 do
				local id = table.remove(ids, p.casual:NextInteger(1, #ids))
				local row = HeroData[id].row
				if #p.team[row] < (if row == "Front" then Rules.MAX_FRONT else Rules.MAX_BACK) then
					table.insert(p.team[row], id)
					slots -= 1
				end
			end
		end
	end
	while not p.noLevels do
		local low
		local list = {}
		for _, row in { p.team.Front, p.team.Back } do
			for _, id in row do
				table.insert(list, id)
			end
		end
		if p.focus then -- puts all gold into its N strongest attackers
			table.sort(list, function(a, b)
				return HeroData[a].atk > HeroData[b].atk
			end)
		end
		for n, id in list do
			if n > (p.focus or 5) then
				break
			end
			if not low or p.heroes[id].level < p.heroes[low].level then
				low = id
			end
		end
		if p.casual then
			low = list[p.casual:NextInteger(1, #list)]
		end
		local gold, cores = Rules.levelCost(p.heroes[low])
		if not gold or p.gold < gold or p.cores < cores then
			break
		end
		p.gold -= gold
		p.cores -= cores
		p.heroes[low].level += 1
	end
end
-- The day-by-day economy test (tests/nightly/suites/days.luau) spends with the same rules.
Sim.upgrade = upgrade

-- A deep copy of a running fight. Hero and enemy definitions are shared, not copied.
local function cloneFight(battle)
	local seen = {}
	local function copy(v)
		if type(v) ~= "table" then
			return v
		end
		if seen[v] then
			return seen[v]
		end
		local out = {}
		seen[v] = out
		for k, x in v do
			out[copy(k)] = if k == "def" then x else copy(x)
		end
		return out
	end
	return setmetatable(copy(battle), BattleEngine)
end
local function finish(b)
	local result = b:endTurn()
	while not result do
		local _, can = b:startTurn()
		if can then
			b:resolveAction(nil)
		end
		result = b:endTurn()
	end
	return (if result == "win" then 10 else 0) + b:healthShare("P") - b:healthShare("E")
end

-- skill "auto" = the Auto button. "good" = tries every move in its head before picking one.
function Sim.fight(p, stage, skill)
	local mult = {}
	for id, h in p.heroes do
		mult[id] = Rules.multiplier(h)
	end
	local b = BattleEngine.new(p.team, stage.enemies, { heroMult = mult, enemyScale = stage.scale, enemyHpScale = stage.hpScale, tieFirst = if p.ties:NextInteger(1, 2) == 1 then "P" else "E" })
	while true do
		local _, can = b:startTurn()
		if can then
			local choice = nil
			if skill == "good" and b:needsChoice(false) then
				local best = -math.huge
				local options = table.clone(b:readyAbilities(b.current))
				table.insert(options, 0)
				for _, option in options do
					local try = cloneFight(b)
					try:resolveAction(option)
					local score = finish(try)
					if score > best then
						best, choice = score, option
					end
				end
			end
			b:resolveAction(choice)
		end
		local result = b:endTurn()
		if result then
			local lost = 0 -- heroes down at the end (stage stars: 2 stars need none)
			for _, u in b.units do
				lost += if u.side == "P" and not u.alive then 1 else 0
			end
			return result == "win", b.round, lost
		end
	end
end

local function stageOf(opts, i)
	local s = table.clone(Campaign[i])
	for k, v in (opts.stages or {})[i] or (opts.stages or {})[tostring(i)] or {} do
		s[k] = v
	end
	return s
end

--[[ One new player from the first summon to opts.last (default 10 = the 1-10 mini-boss).
opts:
  replayGems    gems for winning an already cleared stage (default: the game's own)
  firstGold     gold paid once on the first clear of a stage, e.g. { ["10"] = 2000 }
  focus         gold only into the N strongest attackers (default: whole team); noLevels = never levels up
  casual        true = a random team of owned heroes in their own rows, gold on random team heroes
  freeTenAfter  a free ten-pull after first clearing this stage number, e.g. 5
  freeTenRarity guarantee on that free pull, e.g. "Epic" (optional)
  stages        overrides per stage number, e.g. { ["9"] = { scale = 1.9 } }; fields scale, hpScale, enemies, rewards
  skill         "auto" (default) or "good"
  maxTenPulls   stop summoning after this many ten-pulls; noStars = never adds duplicates for stars
  patience      replays a player will do for one stage before quitting (default 30)
After each loss the player replays the highest stage they can beat once, upgrades, and tries again.]]
function Sim.career(opts, seed)
	local p = {
		rng = Random.new(seed), ties = Random.new(seed + 1e6), heroes = {}, gems = Config.StartingGems, gold = Config.StartingGold, xp = 0, cores = 0,
		pity = { Epic = 0, Legendary = 0, Mythic = 0 }, pulls = 0, firstTen = false,
		noLevels = opts.noLevels, noStars = opts.noStars, maxTen = opts.maxTenPulls, focus = opts.focus, casual = opts.casual and Random.new(seed + 2e6),
	} :: any
	for _, id in Config.StarterHeroes do
		p.heroes[id] = Rules.newHero()
	end
	local out = { losses = {}, replays = {}, levels = {}, pulls = {}, rounds = {}, lost = {}, quit = nil }
	local function pay(r, gems)
		p.gold += r.gold
		p.xp += r.xp
		p.cores += r.cores
		p.gems += gems
	end
	for i = 1, opts.last or 10 do
		out.losses[i], out.replays[i] = 0, 0
		while true do
			upgrade(p)
			local won, rounds, lost = Sim.fight(p, stageOf(opts, i), opts.skill)
			if won then
				out.lost[i] = lost
				out.rounds[i] = rounds -- rounds the winning fight took (stage stars use this)
				break
			end
			out.losses[i] += 1
			if out.replays[i] >= (opts.patience or 30) then
				out.quit = i
				return out
			end
			local farm = i - 1
			while farm >= 1 and not Sim.fight(p, stageOf(opts, farm), opts.skill) do
				farm -= 1
			end
			out.replays[i] += 1
			if farm >= 1 then
				pay(stageOf(opts, farm).rewards, opts.replayGems or Config.ReplayGems)
			end
		end
		local s = stageOf(opts, i)
		pay(s.rewards, s.rewards.gems)
		p.gold += (opts.firstGold or {})[tostring(i)] or s.rewards.firstGold or 0
		local total, n = 0, 0
		for _, row in { p.team.Front, p.team.Back } do
			for _, id in row do
				total += p.heroes[id].level
				n += 1
			end
		end
		out.levels[i], out.pulls[i] = total / n, p.pulls
		if opts.freeTenAfter == i then
			tenPull(p, opts.freeTenRarity)
		end
	end
	return out
end

-- Runs n careers with the same seeds every time (so options are compared on the same luck) and
-- returns a table as text. Columns: firstTry = % who win the stage on the first try; replays = average
-- farming fights needed; p90 = replays of the unluckiest tenth; >5 = % needing more than 5 replays;
-- quit = % who gave up there.
function Sim.run(opts, n, seed0)
	return Sim.report(opts, Sim.careers(opts, n, seed0))
end
function Sim.careers(opts, n, seed0)
	local all = {}
	local clock = os.clock()
	for s = 1, n do
		table.insert(all, Sim.career(opts, (seed0 or 0) + s))
		if os.clock() - clock > 0.2 then
			task.wait()
			clock = os.clock()
		end
	end
	return all
end
function Sim.report(opts, all)
	local lines = { "stage  firstTry  replays  p90  >5   quit  avgLevel  pulls" }
	for i = 1, opts.last or 10 do
		local reached, first, quit, over, sum, lv, pu, won, list = 0, 0, 0, 0, 0, 0, 0, 0, {}
		for _, c in all do
			if c.losses[i] then
				reached += 1
				first += if c.losses[i] == 0 then 1 else 0
				quit += if c.quit == i then 1 else 0
				over += if c.replays[i] > 5 then 1 else 0
				sum += c.replays[i]
				table.insert(list, c.replays[i])
				if c.levels[i] then
					won += 1
					lv += c.levels[i]
					pu += c.pulls[i]
				end
			end
		end
		table.sort(list)
		if reached > 0 then
			table.insert(lines, string.format("%-6s %5.1f%%  %6.2f  %4d  %4.1f%% %5.1f%%  %5.1f  %6.1f", string.match(Campaign[i].name, "^%S+") :: string,
				first / reached * 100, sum / reached, list[math.ceil(#list * 0.9)], over / reached * 100, quit / reached * 100, lv / math.max(1, won), pu / math.max(1, won)))
		end
	end
	return table.concat(lines, "\n")
end

return Sim
