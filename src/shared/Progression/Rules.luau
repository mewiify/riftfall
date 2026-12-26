--!strict
-- Pure core-loop rules shared by server and client (the server is the only one that changes data).

local Config = require(script.Parent.Config)
local HeroData = require(script.Parent.Parent.Combat.HeroData)
local Evolution = require(script.Parent.Evolution)
local Evolutions = require(script.Parent.Parent.Combat.Evolutions)
local StagePower = require(script.Parent.StagePower)
local TeamModel = require(script.Parent.TeamModel)
local TestedTeams = require(script.Parent.TestedTeams)

local Rules = {}

-- evo: chosen evolution option (Combat/Evolutions), nil until the hero evolves. Old saves can still hold "A" or "B".
export type HeroSave = { level: number, stars: number, dupes: number, goldSpent: number, coresSpent: number, evo: string? }
export type Layout = { Front: { string }, Back: { string } }

-- A hero as it is when the player first gets it.
function Rules.newHero(): HeroSave
	return { level = 1, stars = 1, dupes = 0, goldSpent = 0, coresSpent = 0 }
end

-- Gives one copy of a hero. Returns true if it is new, false if it became a duplicate.
-- Copies a hero keeps: all of them below max stars; at max stars, only what Evolution still needs.
function Rules.copiesKept(hero: HeroSave, id: string): number
	if hero.stars < Config.MaxStars then
		return math.huge
	end
	if Evolutions.ByHero[id] and not (hero :: any).evo then
		return (Evolution.cost(id))
	end
	return 0
end

-- Turns copies beyond what the hero keeps into Rift Cores. Returns the Rift Cores (0 if none).
function Rules.convertSpares(hero: HeroSave, id: string): number
	local def = HeroData[id]
	local rate = def and Config.CoreSpareCopy[def.rarity] or 0
	local spare = hero.dupes - Rules.copiesKept(hero, id)
	if spare <= 0 or rate <= 0 then
		return 0
	end
	hero.dupes -= spare
	return spare * rate
end

-- Gives one copy of a hero. Returns whether it was new, and the Rift Cores from spare copies
-- (added to wallet.cores when a wallet, the player data, is passed). Extras already in a save
-- convert the next time that hero gets a copy.
function Rules.grantHero(heroes: { [string]: HeroSave }, id: string, wallet: { cores: number }?): (boolean, number)
	local owned = heroes[id]
	if not owned then
		heroes[id] = Rules.newHero()
		return true, 0
	end
	owned.dupes += 1
	local cores = Rules.convertSpares(owned, id)
	if wallet then
		wallet.cores += cores
	end
	return false, cores
end

Rules.MAX_STARS_NOTE = "Max stars: spare copies turn into Rift Cores"
Rules.MAX_FRONT = 2
Rules.MAX_BACK = 3

-- XP to go from this player level to the next. Each level needs 1 more than the one before; past level 5
-- that increase itself grows by 1 each level: 100, 101, 102, 103, 104, then 106, 109, 113, 118... (Gabr, 2026-12-18)
function Rules.xpNeeded(level: number): number
	local past = math.max(0, level - 5)
	return Config.PlayerXpPerLevel + level - 1 + past * (past + 1) / 2
end

-- Total XP a player has when they reach this level.
function Rules.xpForLevel(level: number): number
	local total = 0
	for before = 1, level - 1 do
		total += Rules.xpNeeded(before)
	end
	return total
end

function Rules.playerLevel(xp: number): number
	local level = 1
	while xp >= Rules.xpNeeded(level) do
		xp -= Rules.xpNeeded(level)
		level += 1
	end
	return level
end

-- Cost to go from hero.level to hero.level + 1, or nil at max level.
function Rules.levelCost(hero: HeroSave): (number?, number)
	if hero.level >= Config.MaxLevel then
		return nil, 0
	end
	return Config.levelGoldCost(hero.level), Config.CoreLevels[hero.level] or 0
end

-- Duplicates needed for the next star, or nil at max stars.
function Rules.starCost(hero: HeroSave): number?
	if hero.stars >= Config.MaxStars then
		return nil
	end
	return Config.StarCosts[hero.stars].copies
end

-- Gold for the next star (paid with the copies): 0 if that star is free of gold, nil at max stars.
function Rules.starGoldCost(hero: HeroSave): number?
	if hero.stars >= Config.MaxStars then
		return nil
	end
	return Config.StarCosts[hero.stars].gold
end

-- Why this hero can't star up now, or nil if it can.
function Rules.starProblem(hero: HeroSave, gold: number): string?
	local copies = Rules.starCost(hero)
	if not copies then
		return "Already max stars"
	end
	if hero.dupes < copies then
		return string.format("Needs %d duplicate(s)", copies)
	end
	local price = Rules.starGoldCost(hero) :: number
	if gold < price then
		return string.format("Needs %d %s", price, Config.CurrencyNames.gold)
	end
	return nil
end

-- Every star-up the copies and gold allow, for the "Star up all" button. Changes `heroes` (pass copies to
-- preview). Star-ups that cost no gold go first; gold star-ups then go best rarity first
-- and stop when the gold runs out. Returns { { id, from, to } } in id order, copies used and gold spent.
function Rules.starUpAll(heroes: { [string]: any }, gold: number): ({ { id: string, from: number, to: number } }, number, number)
	local ids = {}
	for id in heroes do
		if HeroData[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local x, y = Config.RarityRank[HeroData[a].rarity] or 0, Config.RarityRank[HeroData[b].rarity] or 0
		if x ~= y then
			return x > y
		end
		return a < b
	end)
	local from, copies, spent = {}, 0, 0
	for _, paid in { false, true } do
		for _, id in ids do
			local hero = heroes[id]
			while true do
				local cost, price = Rules.starCost(hero), Rules.starGoldCost(hero)
				if not cost or not price or hero.dupes < cost or (price > 0) ~= paid or gold - spent < price then
					break
				end
				from[id] = from[id] or hero.stars
				hero.dupes -= cost
				hero.stars += 1
				copies += cost
				spent += price
			end
		end
	end
	local steps = {}
	for _, id in ids do
		if from[id] then
			table.insert(steps, { id = id, from = from[id], to = heroes[id].stars })
		end
	end
	return steps, copies, spent
end

-- Rift Cores for one copy of a hero, or nil and the reason it can't be bought.
function Rules.copyCost(id: string): (number?, string?)
	local def = HeroData[id]
	if not def then
		return nil, "Unknown hero"
	end
	if Config.ShardHeroes[id] then
		return nil, "Only from boss shards"
	end
	if def.event then
		return nil, "Event hero: only from its event"
	end
	local cost = Config.CoreCopyCost[def.rarity]
	if not cost then
		return nil, "Can't be bought"
	end
	return cost, nil
end

-- Why this copy can't be bought right now, or nil if it can.
function Rules.copyProblem(heroes: { [string]: HeroSave }, id: string, cores: number): string?
	if not heroes[id] then
		return "Not owned"
	end
	if heroes[id].dupes >= Rules.copiesKept(heroes[id], id) then
		return Rules.MAX_STARS_NOTE
	end
	local cost, why = Rules.copyCost(id)
	if not cost then
		return why
	end
	if cores < cost then
		return string.format("Needs %d %s", cost, Config.CurrencyNames.cores)
	end
	return nil
end

function Rules.refund(hero: HeroSave): (number, number)
	return math.floor(hero.goldSpent * Config.LevelRefundRatio), math.floor(hero.coresSpent * Config.LevelRefundRatio)
end

function Rules.multiplier(hero: HeroSave): number
	return Config.statMultiplier(hero.level, hero.stars)
end

-- How strong each level 1 hero is in practice, measured by the balance test (6,000 random teams on
-- the late campaign stages); 1 is average. Health and attack alone ranked plain Commons above
-- heroes with strong kits. Re-measure after big changes to the heroes.
local STRENGTH: { [string]: number } = {
	Timekeeper = 1.25,
	Riftwalker = 1.22,
	SnowglobeKeeper = 1.2,
	Alchemist = 1.04,
	Beekeeper = 1.03,
	Pyre = 1.02,
	FrostKnight = 1.0,
	Skater = 0.99,
	Tracker = 0.99,
	Warden = 0.98,
	Guard = 0.98,
	Conductor = 0.98,
	Acrobat = 0.98,
	Falconer = 0.97,
	Sniper = 0.97,
	Mason = 0.97,
	StormCaller = 0.97,
	Brawler = 0.97,
	IceFisher = 0.96,
	Puppeteer = 0.96,
	Lancer = 0.95,
	Duelist = 0.95,
	Brewer = 0.95,
	Bellringer = 0.94,
	Herbalist = 0.94,
	Drummer = 0.94,
	Stoker = 0.93,
	Lamplighter = 0.92,
	Baker = 0.91,
}

-- A rough single number for sorting heroes and auto-fill.
function Rules.power(heroId: string, hero: HeroSave): number
	return math.floor(500 * (STRENGTH[heroId] or 1) * Rules.multiplier(hero))
end

function Rules.teamSize(team: Layout): number
	return #team.Front + #team.Back
end

-- Team power: the power of every hero in the team added up (the number on each hero card).
function Rules.teamPower(team: Layout, owned: { [string]: HeroSave }): number
	local total = 0
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			if owned[id] then
				total += Rules.power(id, owned[id])
			end
		end
	end
	return total
end

-- The team hero with the lowest power (the first one on a tie), or nil for an empty team.
function Rules.weakestHero(team: Layout, owned: { [string]: HeroSave }): string?
	local weakest, low = nil, math.huge
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			if owned[id] and Rules.power(id, owned[id]) < low then
				weakest, low = id, Rules.power(id, owned[id])
			end
		end
	end
	return weakest
end

-- Recommended team power for campaign stage `stage` with `slots` team slots, or nil for no such stage.
-- From the balance test (StagePower): the weakest stat multiplier that wins, for every slot, at the power
-- of an average hero (to the nearest 100). Where there is a 3-starter number (chapters 1-2) it is used for
-- every slot count when it is higher: "all" is what the best possible team needs, so most real teams lost
-- above it and the defeat screen showed them green (feedback board, 2026-12-21: 1-6 lost at 2,150 / 2,000).
function Rules.recommendedPower(stage: number, slots: number): number?
	local need = StagePower[stage]
	if not need then
		return nil
	end
	local mult = math.max(need.all, need.starters or need.all)
	return math.floor(5 * mult * math.max(1, slots) + 0.5) * 100
end

-- True for a plain list: keys 1 to #row and nothing else. `#row` skips text keys and can miscount
-- gaps, so without this a hacked client could send more heroes than the row limits allow.
local function isList(row: { [any]: any }): boolean
	local count = 0
	for _ in row do
		count += 1
	end
	if count ~= #row then
		return false
	end
	for i = 1, count do
		if row[i] == nil then
			return false
		end
	end
	return true
end

-- A team is valid if every hero is owned, used once, rows are within limits, and it fits the unlocked slots.
-- An empty team may be saved (allowEmpty) but never fights.
function Rules.validTeam(team: any, owned: { [string]: HeroSave }, slots: number, allowEmpty: boolean?): boolean
	if typeof(team) ~= "table" or typeof(team.Front) ~= "table" or typeof(team.Back) ~= "table" then
		return false
	end
	if not isList(team.Front) or not isList(team.Back) then
		return false
	end
	if #team.Front > Rules.MAX_FRONT or #team.Back > Rules.MAX_BACK then
		return false
	end
	local count = #team.Front + #team.Back
	if count > slots or (count < 1 and not allowEmpty) then
		return false
	end
	local seen = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			if typeof(id) ~= "string" or not owned[id] or seen[id] then
				return false
			end
			seen[id] = true
		end
	end
	return true
end

-- Auto-fill (D-064/D-065; every mode since Earl, 2026-12-23. Tower.autoFill adds a floor's team rules) --------
-- Builds 2 DPS, 2 tanks and a support from the strongest heroes that also work well together.

-- The order in which team slots are filled, for players who have fewer than 5.
local ROLE_ORDER = { "DPS", "Tank", "Support", "DPS", "Tank" }

-- What a hero puts on the battlefield, and what makes that hero stronger ("Debuff" = any bad effect).
local GIVES: { [string]: { string } } = {
	Stoker = { "Burn" },
	Pyre = { "Burn" },
	Tracker = { "Poison", "Mark" },
	Beekeeper = { "Poison" },
	Alchemist = { "Poison" },
	Skater = { "Chill" },
	IceFisher = { "Chill", "Mark" },
	FrostKnight = { "Chill" },
	Timekeeper = { "Chill", "Shield" },
	SnowglobeKeeper = { "Chill", "Shield" },
	Riftwalker = { "Burn", "Poison", "Chill" },
	Falconer = { "Mark" },
	Sniper = { "Mark" },
	StormCaller = { "Mark" },
	Brewer = { "Rally" },
	Drummer = { "Rally" },
	Conductor = { "Rally" },
	Baker = { "Rally" },
	Bellringer = { "Rally" },
	Guard = { "Shield" },
	Mason = { "Shield" },
	Warden = { "Shield" },
	Lamplighter = { "Shield" },
}
local WANTS: { [string]: string } = {
	Stoker = "Burn",
	Pyre = "Burn",
	Beekeeper = "Poison",
	Alchemist = "Poison",
	Herbalist = "Poison",
	IceFisher = "Chill",
	FrostKnight = "Chill",
	SnowglobeKeeper = "Chill",
	Falconer = "Mark",
	Sniper = "Mark",
	Mason = "Shield",
	StormCaller = "Debuff",
	Puppeteer = "Debuff",
	Riftwalker = "Debuff",
	Lancer = "Debuff",
}
local DEBUFFS = { Burn = true, Poison = true, Chill = true, Mark = true }
-- Placeholder weights, as a share of the helped hero's power.
local WANT_BONUS = 0.12 -- a teammate gives what this hero wants
local AMP_BONUS = 0.06 -- a teammate raises the damage of this DPS (Mark, Rally)
local WRONG_ROW = 0.9 -- a hero outside the suggested row misses the row bonus

local function inRow(id: string, row: string): boolean
	return HeroData[id].row == row or HeroData[id].rowBuff[row] ~= nil
end

-- Tanks stand in front, everyone else in the suggested row when there is room.
local function arrange(ids: { string }): Layout
	local team: Layout = { Front = {}, Back = {} }
	for _, tanks in { true, false } do
		for _, id in ids do
			if (HeroData[id].class == "Tank") == tanks then
				local front = tanks or HeroData[id].row == "Front"
				if front and #team.Front < Rules.MAX_FRONT or #team.Back >= Rules.MAX_BACK then
					table.insert(team.Front, id)
				else
					table.insert(team.Back, id)
				end
			end
		end
	end
	-- Someone has to stand in front: whoever has the most health.
	if #team.Front == 0 and #team.Back > 0 then
		local best = 1
		for i, id in team.Back do
			if HeroData[id].hp > HeroData[team.Back[best]].hp then
				best = i
			end
		end
		table.insert(team.Front, table.remove(team.Back, best) :: string)
	end
	return team
end
Rules.arrange = arrange -- the Daily Challenge pick screen starts from this layout

local function teamScore(ids: { string }, power: { [string]: number }): number
	local team = arrange(ids)
	local total = 0
	for _, id in ids do
		local share = if inRow(id, if table.find(team.Front, id) then "Front" else "Back") then 1 else WRONG_ROW
		-- Each bonus counts once, however many teammates give it, so power stays the main thing.
		local wanted, amp = false, false
		for _, other in ids do
			if other ~= id then
				for _, effect in GIVES[other] or {} do
					wanted = wanted or WANTS[id] == effect or (WANTS[id] == "Debuff" and DEBUFFS[effect] == true)
					amp = amp or effect == "Mark" or effect == "Rally"
				end
			end
		end
		share += (if wanted then WANT_BONUS else 0) + (if amp and HeroData[id].class == "DPS" then AMP_BONUS else 0)
		total += power[id] * share
	end
	return total
end

-- The old auto fill, by power and a few synergies. The challenge tools still compare against it.
function Rules.powerFill(owned: { [string]: HeroSave }, slots: number): Layout
	local list, power = {}, {}
	for id, hero in owned do
		table.insert(list, id)
		power[id] = Rules.power(id, hero)
	end
	table.sort(list, function(a, b)
		if power[a] ~= power[b] then
			return power[a] > power[b]
		end
		return a < b
	end)

	local need = { DPS = 0, Tank = 0, Support = 0 }
	for i = 1, math.min(slots, #ROLE_ORDER) do
		need[ROLE_ORDER[i]] += 1
	end
	local pools: { [string]: { string } } = { DPS = {}, Tank = {}, Support = {}, Healer = {} }
	for _, id in list do
		table.insert(pools[HeroData[id].class or "DPS"], id)
	end
	if #pools.Support == 0 then
		pools.Support = pools.Healer -- a healer is the next best thing
	end

	local best: { string }, bestScore = {}, -1
	local picked: { string } = {}
	-- Tries every way to fill the roles. Even with all heroes that is a few thousand teams.
	local function try(roles: { string }, r: number, from: number, left: number)
		local role = roles[r]
		if not role then
			local score = teamScore(picked, power)
			if score > bestScore then
				best, bestScore = table.clone(picked), score
			end
			return
		end
		if left == 0 then
			local nextRole = roles[r + 1]
			try(roles, r + 1, 1, if nextRole then math.min(need[nextRole], #pools[nextRole]) else 0)
			return
		end
		for i = from, #pools[role] - left + 1 do
			table.insert(picked, pools[role][i])
			try(roles, r, i + 1, left - 1)
			table.remove(picked)
		end
	end
	try({ "DPS", "Tank", "Support" }, 1, 1, math.min(need.DPS, #pools.DPS))

	-- Roles the player has no hero for go to whoever helps the team most.
	while #best < math.min(slots, #list) do
		local add, addScore = nil, -1
		for _, id in list do
			if not table.find(best, id) then
				local with = table.clone(best)
				table.insert(with, id)
				local score = teamScore(with, power)
				if score > addScore then
					add, addScore = id, score
				end
			end
		end
		table.insert(best, add :: string)
	end
	return arrange(best)
end

-- Auto-fill from tested teams ----------------------------------------------------------
-- TestedTeams lists the teams the balance test rated best, every hero at the same level. A team whose
-- heroes are all k times stronger beats enemies k times stronger, so each hero adds the log of its
-- level and stars multiplier, and a team gets the mean of those on top of its tested score.

type TestedTeam = { Front: { string }, Back: { string }, score: number }
local testedTeams: { TestedTeam }? = nil
local testedSets: { [string]: boolean } = {}

local function setKey(ids: { string }): string
	local sorted = table.clone(ids)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

-- The team list as rows of hero ids, made the first time auto-fill needs it. Teams that name a hero
-- HeroData no longer has are left out.
local function getTestedTeams(): { TestedTeam }
	if testedTeams then
		return testedTeams
	end
	local list: { TestedTeam } = {}
	for _, entry in TestedTeams.teams do
		local front, back, score = entry[1] :: string, entry[2] :: string, entry[3] :: number
		local team: TestedTeam = { Front = string.split(front, ","), Back = string.split(back, ","), score = score }
		local known = true
		for _, row in { team.Front, team.Back } do
			for _, id in row do
				known = known and HeroData[id] ~= nil
			end
		end
		if known then
			table.insert(list, team)
			testedSets[setKey(string.split(front .. "," .. back, ","))] = true
		end
	end
	testedTeams = list
	return list
end

local OFF_ROW = 0.1 -- taken off a hero's value in a row no tested team puts them in
local OVER_CAP = 0.001 -- how much of a guess above the cap still counts, to order teams that reach it

-- The team with the best predicted score (TeamModel) from the owned heroes, trying every team. Skips
-- 5-hero sets the tested list has, since their real score is known. Returns nil if none beats `beat`.
local function searchTeam(ids: { string }, bonus: { [string]: number }, size: number, beat: number, cap: number): Layout?
	local model = (TeamModel.sizes :: any)[size]
	local heroes, pairsOf, mean = model.heroes, model.pairs, model.mean
	-- Heroes for a row: the ones the model knows there, or everyone when that is too few to choose from.
	local function pool(row: string): { string }
		local out = {}
		for _, id in ids do
			if heroes[id] and heroes[id][row] then
				table.insert(out, id)
			end
		end
		return if #out >= Rules.MAX_BACK + Rules.MAX_FRONT then out else ids
	end
	-- Every hero-in-row choice, front ones first; value[i] is its own worth and pair[i][j] what j adds next to i.
	local names, rows, value = {}, {}, {}
	for _, row in { "F", "B" } do
		for _, id in pool(row) do
			local known = heroes[id] or {}
			table.insert(names, id)
			table.insert(rows, row)
			table.insert(value, bonus[id] / size + (known[row] or (known[if row == "F" then "B" else "F"] or 0) - OFF_ROW))
		end
	end
	local count, fronts = #names, #pool("F")
	local pair: { { number } } = {}
	for i = 1, count do
		pair[i] = table.create(count, 0)
		for j = i + 1, count do
			local a, b = i, j
			if names[a] > names[b] then
				a, b = b, a
			end
			local known = pairsOf[names[a] .. "," .. names[b]]
			pair[i][j] = if names[a] == names[b] then -math.huge else (known and known[rows[a] .. rows[b]]) or 0
		end
	end

	local best: Layout? = nil
	local picked = {}
	for front = math.max(1, size - Rules.MAX_BACK), Rules.MAX_FRONT do
		-- `gain[i]`: what choice i adds to the ones picked so far
		local function try(n: number, from: number, score: number, gain: { number })
			local first, last = from, fronts
			if n > front then
				first, last = math.max(from, fronts + 1), count
			end
			for i = first, last do
				local total = score + gain[i]
				if n < size then
					local with, nextGain = pair[i], table.create(count, 0)
					for j = i + 1, count do
						nextGain[j] = gain[j] + with[j]
					end
					picked[n] = i
					try(n + 1, i + 1, total, nextGain)
				elseif total > beat then
					picked[n] = i
					local team, level = {}, 0
					for _, k in picked do
						table.insert(team, names[k])
						level += bonus[names[k]] / size
					end
					if size == 5 then
						total = math.min(total, cap + (total - level - cap) * OVER_CAP + level)
					end
					if total > beat and not (size == 5 and testedSets[setKey(team)]) then
						beat = total
						best = {
							Front = table.move(team, 1, front, 1, {}),
							Back = table.move(team, front + 1, size, 1, {}),
						}
					end
				end
			end
		end
		try(1, 1, mean, value)
	end
	return best
end

-- The strongest team from the heroes a player owns, by predicted score plus a level and stars bonus. A tested
-- team they own all of counts with its real score and keeps its tested rows.
function Rules.autoFill(owned: { [string]: HeroSave }, slots: number): Layout
	local ids, bonus = {}, {}
	for id, hero in owned do
		if HeroData[id] then
			table.insert(ids, id)
			bonus[id] = math.log(Rules.multiplier(hero))
		end
	end
	table.sort(ids)
	local size = math.min(slots, #ids, Rules.MAX_FRONT + Rules.MAX_BACK)
	if size < 3 then -- players start with 3 heroes and 3 slots, so the model has no smaller teams
		return Rules.powerFill(owned, slots)
	end

	local tested = getTestedTeams()
	local best: Layout?, bestScore = nil, -math.huge
	if size == 5 then
		for _, team in tested do
			local total, fits = 0, true
			for _, row in { team.Front, team.Back } do
				for _, id in row do
					if bonus[id] then
						total += bonus[id]
					else
						fits = false
					end
				end
			end
			local score = team.score + total / 5
			if fits and score > bestScore then
				best, bestScore = { Front = table.clone(team.Front), Back = table.clone(team.Back) }, score
			end
		end
	end
	-- A team the list left out is below its 300th best, so a higher guess is the model's error.
	local cap = if tested[300] then tested[300].score else math.huge
	return searchTeam(ids, bonus, size, bestScore, cap) or best :: Layout
end

-- Puts heroes the player just got into the team's empty slots, strongest first. Nobody is moved or
-- replaced. Returns the ids that joined.
function Rules.joinTeam(team: Layout, owned: { [string]: HeroSave }, ids: { string }, slots: number): { string }
	local list = table.clone(ids)
	table.sort(list, function(a, b)
		local pa, pb = Rules.power(a, owned[a]), Rules.power(b, owned[b])
		if pa ~= pb then
			return pa > pb
		end
		return a < b
	end)
	local joined = {}
	for _, id in list do
		if Rules.teamSize(team) >= slots then
			break
		end
		if not table.find(team.Front, id) and not table.find(team.Back, id) then
			-- The suggested row while it has room, otherwise the other one. An empty front row comes first.
			local front = HeroData[id].class == "Tank" or HeroData[id].row == "Front" or #team.Front == 0
			if (front and #team.Front < Rules.MAX_FRONT) or #team.Back >= Rules.MAX_BACK then
				table.insert(team.Front, id)
			else
				table.insert(team.Back, id)
			end
			table.insert(joined, id)
		end
	end
	return joined
end

-- Gives player XP. When that opens a team slot, the strongest hero who isn't in the campaign party
-- steps into it (Earl, 2026-12-17). A slot the player left empty earlier stays empty.
-- Returns the ids of the heroes who joined, or nil. Use this for every XP reward.
function Rules.addXp(data: { xp: number, team: Layout, heroes: { [string]: HeroSave } }, amount: number): { string }?
	local before = Config.teamSlots(Rules.playerLevel(data.xp))
	data.xp += amount
	local slots = Config.teamSlots(Rules.playerLevel(data.xp))
	if slots <= before then
		return nil
	end
	local ids = {}
	for id in data.heroes do
		table.insert(ids, id)
	end
	local joined = Rules.joinTeam(data.team, data.heroes, ids, math.min(slots, Rules.teamSize(data.team) + slots - before))
	return if #joined > 0 then joined else nil
end

-- "Warden joined your party!", or "" when nobody did.
function Rules.joinedText(joined: { string }?): string
	local names = {}
	for _, id in joined or {} do
		table.insert(names, HeroData[id].name)
	end
	return if #names > 0 then table.concat(names, " and ") .. " joined your party!" else ""
end

return Rules
