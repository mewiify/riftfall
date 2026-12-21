-- Content checks: every campaign stage, Tower floor, Duo floor, weekly challenge, the Clock Boss and the tutorial
-- can be beaten, and how strong a team has to be for each one (the difficulty curve). Fights use the Auto rule,
-- like a player who never taps, and the enemy wins speed ties in round 1 (the harder case) unless noted.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Rules = require(Shared.Progression.Rules)
local Tower = require(Shared.Progression.Tower)
local DuoTower = require(Shared.Progression.DuoTower)
local EventTower = require(Shared.Progression.EventTower)
local Events = require(Shared.Events)
local WeeklyChallenge = require(Shared.Progression.WeeklyChallenge)
local BossChallenge = require(Shared.Progression.BossChallenge)
local Tutorial = require(Shared.Progression.Tutorial)

-- Every hero a player can normally get (no event heroes), at one level and star count.
local function roster(level, stars, filter)
	local owned = {}
	for id, def in HeroData do
		if not def.event and (not filter or filter(id)) then
			owned[id] = Rules.newHero()
			owned[id].level = level
			owned[id].stars = stars
		end
	end
	return owned
end
local function mults(owned)
	local m = {}
	for id, h in owned do
		m[id] = Rules.multiplier(h)
	end
	return m
end

-- A fight's enemies and options for a stage or floor, with the floor's rules and team limits.
local function teamFor(owned, slots, content)
	local humble, sealed = false, false
	for _, rule in content.rules or {} do
		humble = humble or rule.id == "Humble"
		sealed = sealed or rule.id == "Sealed"
	end
	local pool = owned
	if humble then
		pool = {}
		for id, h in owned do
			if Tower.HUMBLE_RARITIES[HeroData[id].rarity] then
				pool[id] = h
			end
		end
	end
	return Rules.autoFill(pool, if sealed then math.min(slots, Tower.SEALED_SLOTS) else slots)
end

local function fight(owned, slots, content, tie, partner)
	local team = teamFor(owned, slots, content)
	local ruleIds = {}
	for _, rule in content.rules or {} do
		table.insert(ruleIds, rule.id)
	end
	local opts = {
		heroMult = mults(owned), enemyScale = content.scale, enemyHpScale = content.hpScale, rules = ruleIds, tieFirst = tie or "E",
	}
	if partner then
		opts.partnerTeam = teamFor(partner, slots, content)
		opts.partnerMult = mults(partner)
		opts.enemyHeroMult = content.heroMult
	end
	local b = BattleEngine.new(team, content.enemies, opts)
	while true do
		local _, can = b:startTurn()
		if can then
			b:resolveAction(nil)
		end
		local result = b:endTurn()
		if result then
			return result == "win", b.round
		end
	end
end

local function winsEitherTie(owned, slots, content, partner)
	return fight(owned, slots, content, "E", partner) or fight(owned, slots, content, "P", partner)
end

-- Lowest level (1-30, stars fixed) at which `pick(level)` wins `content`; 31 = not even at level 30.
local function minLevel(make, slots, content)
	if not fight(make(Config.MaxLevel), slots, content) then
		return Config.MaxLevel + 1
	end
	local lo, hi = 1, Config.MaxLevel
	while lo < hi do
		local mid = (lo + hi) // 2
		if fight(make(mid), slots, content) then
			hi = mid
		else
			lo = mid + 1
		end
	end
	return lo
end

-- First floor (from 1) a team can't beat with either tie, up to `max`; max + 1 = beat them all.
local function firstLoss(owned, slots, floorOf, max, partner)
	for n = 1, max do
		if not winsEitherTie(owned, slots, floorOf(n), partner) then
			return n
		end
	end
	return max + 1
end

return {
	run = function(t)
		local maxed = roster(Config.MaxLevel, Config.MaxStars)
		local mid = roster(15, 3)

		-- Campaign: a maxed team must beat every stage; then the difficulty curve.
		for i, stage in Campaign do
			t.check(winsEitherTie(maxed, 5, stage), "a maxed team beats every campaign stage", "stage " .. stage.name .. " is lost even by level 30, 5-star heroes")
		end
		-- Strength ladder: every (level, stars) pair from weakest to strongest stat multiplier.
		local ladder = {}
		for stars = 1, Config.MaxStars do
			for level = 1, Config.MaxLevel do
				table.insert(ladder, { level = level, stars = stars, mult = Config.statMultiplier(level, stars) })
			end
		end
		table.sort(ladder, function(a, b)
			return a.mult < b.mult
		end)
		-- Weakest rung of the ladder that wins; nil when even the top rung loses.
		local function weakestWin(filter, slots, content)
			local function wins(rung)
				return fight(roster(rung.level, rung.stars, filter), slots, content)
			end
			if not wins(ladder[#ladder]) then
				return nil
			end
			local lo, hi = 1, #ladder
			while lo < hi do
				local m = (lo + hi) // 2
				if wins(ladder[m]) then
					hi = m
				else
					lo = m + 1
				end
			end
			return ladder[lo]
		end
		local function show(rung)
			return if rung then string.format("level %d, %d star%s (x%.2f)", rung.level, rung.stars, if rung.stars == 1 then "" else "s", rung.mult) else "no"
		end
		local curve = { "| Stage | All heroes | 3 starters only (3 slots) |", "|---|---|---|" }
		local starters = {}
		for _, id in Config.StarterHeroes do
			starters[id] = true
		end
		local function isStarter(id)
			return starters[id] == true
		end
		local last, spikes = nil, {}
		for i, stage in Campaign do
			local all = weakestWin(nil, 5, stage)
			local starter = if i <= 20 then weakestWin(isStarter, 3, stage) else nil
			local allMult = if all then math.floor(all.mult * 100 + 0.5) / 100 else 99
			t.metric("campaign.power." .. stage.name, allMult, math.max(0.15, allMult * 0.1), "Stage " .. stage.name .. ": weakest stat multiplier that wins (all heroes)")
			if i <= 20 then
				local starterMult = if starter then math.floor(starter.mult * 100 + 0.5) / 100 else 99
				t.metric("campaign.starterPower." .. stage.name, starterMult, math.max(0.15, starterMult * 0.1), "Stage " .. stage.name .. ": weakest stat multiplier that wins (3 starters)")
			end
			if last and allMult >= last * 1.5 and allMult - last >= 0.5 then
				table.insert(spikes, string.format("%s needs x%.2f, the stage before x%.2f", stage.name, allMult, last))
			end
			last = allMult
			table.insert(curve, string.format("| %s | %s | %s |", stage.name, show(all), if i <= 20 then show(starter) else ""))
		end
		t.note("Campaign difficulty curve: the weakest uniform hero strength that wins each stage on Auto (enemy wins round-1 ties). "
			.. "x = stat multiplier from levels and stars; a maxed hero is x" .. string.format("%.2f", ladder[#ladder].mult) .. ".\n\n" .. table.concat(curve, "\n"))
		if #spikes > 0 then
			t.note("Difficulty spikes (50%+ stronger than the stage before): " .. table.concat(spikes, "; ") .. ".")
		end

		-- Tower and its cousins: how far a maxed and a middling (level 15, 3 stars) team get.
		local towerMax = t.n(150, 300)
		local maxedTower = firstLoss(maxed, 5, Tower.floor, towerMax)
		t.check(maxedTower > 20, "a maxed team beats Tower floors 1-20", "lost on floor " .. maxedTower)
		t.metric("tower.maxedFirstLoss", maxedTower, 5, "Tower: first floor a maxed team loses")
		t.metric("tower.midFirstLoss", firstLoss(mid, 5, Tower.floor, towerMax), 3, "Tower: first floor a level 15, 3-star team loses")
		local maxedDuo = firstLoss(maxed, 5, DuoTower.floor, t.n(80, 150), maxed)
		t.check(maxedDuo > 10, "two maxed players beat Duo floors 1-10", "lost on floor " .. maxedDuo)
		t.metric("duo.maxedFirstLoss", maxedDuo, 5, "Duo Tower: first floor two maxed players lose")
		t.metric("duo.midFirstLoss", firstLoss(mid, 5, DuoTower.floor, t.n(80, 150), mid), 3, "Duo Tower: first floor two level 15, 3-star players lose")
		local winter = Events.get("Winter")
		local function winterFloor(n)
			return EventTower.floor(winter, n)
		end
		t.metric("winter.maxedFirstLoss", firstLoss(maxed, 5, winterFloor, t.n(100, 200)), 3, "Winter Tower: first floor a maxed team loses")
		t.metric("winter.midFirstLoss", firstLoss(mid, 5, winterFloor, t.n(100, 200)), 3, "Winter Tower: first floor a level 15, 3-star team loses")

		-- Weekly challenge: always winnable for a maxed team; how often a middling team wins.
		local weeks, midWins = t.n(8, 52), 0
		for week = 0, weeks - 1 do
			local w = WeeklyChallenge.week(week)
			t.check(winsEitherTie(maxed, 5, w), "a maxed team beats every weekly challenge", "week " .. week)
			midWins += if winsEitherTie(mid, 5, w) then 1 else 0
		end
		t.metric("weekly.midWinShare", math.floor(midWins / weeks * 100 + 0.5) / 100, 0.15, "Weekly challenge: share of weeks a level 15, 3-star team wins")

		-- Daily Challenge: at least 2 different 5-hero picks from the pool win (in any 2 front, 3 back layout).
		if t.full then
			local DC = require(game:GetService("ServerScriptService").Server.DailyChallenge)
			local function dcWins(entry, team)
				team = DC.normalize(team)
				local b = BattleEngine.new(team, entry.enemies, DC.battleOptions(entry, team))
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
			for _, entry in DC.LIST do
				local p, found = entry.pool, 0
				local sets = {}
				for a = 1, 6 do for b = a + 1, 7 do for c = b + 1, 8 do for d = c + 1, 9 do for e = d + 1, 10 do
					table.insert(sets, { p[a], p[b], p[c], p[d], p[e] })
				end end end end end
				for pass = 1, 2 do -- the pick screen's default layout first, then every other layout
					for i = #sets, 1, -1 do
						local ids = sets[i]
						local won = pass == 1 and dcWins(entry, Rules.arrange(ids))
						if pass == 2 then
							for x = 1, 4 do
								for y = x + 1, 5 do
									local back = {}
									for z = 1, 5 do
										if z ~= x and z ~= y then
											table.insert(back, ids[z])
										end
									end
									won = won or dcWins(entry, { Front = { ids[x], ids[y] }, Back = back })
								end
							end
						end
						if won then
							found += 1
							table.remove(sets, i)
						end
						if found >= 2 then
							break
						end
					end
					if found >= 2 then
						break
					end
				end
				t.check(found >= 2, "every Daily Challenge has at least 2 winning teams", entry.name)
			end
		end

		-- Clock Boss
		local boss = { enemies = BossChallenge.ENEMIES, scale = 1 }
		local won, rounds = fight(maxed, 5, boss, "E")
		t.check(won or fight(maxed, 5, boss, "P"), "a maxed team beats the Clock Boss", "")
		t.metric("boss.maxedRounds", rounds, 3, "Clock Boss: rounds for a maxed team")
		t.metric("boss.minLevel3Star", minLevel(function(level)
			return roster(level, 3)
		end, 5, boss), 2, "Clock Boss: lowest level that wins (3 stars)")

		-- Tutorial: the guided moves, with Pyre joining after round 1, must always win.
		for _, tie in { "P", "E" } do
			local b = BattleEngine.new(Tutorial.TEAM, Tutorial.ENEMIES, { enemyScale = Tutorial.ENEMY_SCALE, enemyHpScale = Tutorial.ENEMY_HP_SCALE, tieFirst = tie })
			local step, result, finisher = 1, nil, nil
			Tutorial.setScene(b)
			while not result do
				if b.round == 1 and #b.queue == 0 and not b.byId.P4 then
					b:addHero(Tutorial.GUEST.hero, Tutorial.GUEST.row)
				end
				local _, can = b:startTurn()
				if can then
					local move, choice = Tutorial.MOVES[step], nil
					if move and b.current.def.id == move.hero then
						choice = move.ability
						step += 1
					end
					local who = b.current.def.id
					b:resolveAction(choice)
					local foesLeft = false
					for _, u in b.units do
						foesLeft = foesLeft or (u.side == "E" and u.hp > 0)
					end
					if not foesLeft and not finisher then
						finisher = who .. ":" .. tostring(choice)
					end
				end
				result = b:endTurn()
			end
			t.check(result == "win", "the tutorial battle is always won", "lost when side " .. tie .. " wins round-1 ties")
			t.check(finisher == Tutorial.GUEST.hero .. ":2", "the tutorial ends on Pyre's Detonate", "last hit: " .. tostring(finisher) .. " (side " .. tie .. " first)")
			t.check(step > #Tutorial.MOVES, "every guided tutorial move gets its turn", string.format("only %d of %d moves happened (side %s first)", step - 1, #Tutorial.MOVES, tie))
		end
	end,
}
