-- Regression: a fixed set of "golden" fights and a hero strength table. Nothing here is right or wrong; the
-- point is to notice when a change moves fights or heroes that it was not meant to touch.
-- After an approved balance change, check the warnings, then run with --update-baseline.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Tower = require(Shared.Progression.Tower)
local DuoTower = require(Shared.Progression.DuoTower)
local EchoDuels = require(Shared.Progression.EchoDuels)

local HERO_IDS = {}
for id, def in HeroData do
	if not def.event then
		table.insert(HERO_IDS, id)
	end
end
table.sort(HERO_IDS)

-- A random team in each hero's own suggested row.
local function randomTeam(rng, size, exclude)
	local pool = {}
	for _, id in HERO_IDS do
		if not (exclude and exclude[id]) then
			table.insert(pool, id)
		end
	end
	local team = { Front = {}, Back = {} }
	while #team.Front + #team.Back < size and #pool > 0 do
		local id = table.remove(pool, rng:NextInteger(1, #pool))
		local row = HeroData[id].row
		if #team[row] >= (if row == "Front" then 2 else 3) then
			row = if row == "Front" then "Back" else "Front"
		end
		if #team[row] < (if row == "Front" then 2 else 3) then
			table.insert(team[row], id)
		end
	end
	return team
end

local function mults(team, mult)
	local m = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			m[id] = mult
		end
	end
	return m
end

local function auto(b)
	while true do
		local _, can = b:startTurn()
		if can then
			b:resolveAction(nil)
		end
		local result = b:endTurn()
		if result then
			return result
		end
	end
end

local function teamText(team)
	return table.concat(team.Front, ",") .. " / " .. table.concat(team.Back, ",")
end

return {
	run = function(t)
		-- Golden fights: always the same teams, levels and enemies.
		local rng = Random.new(20261217)
		local golden = 0
		for i = 1, t.n(80, 240) do
			local kind = ({ "campaign", "tower", "duo", "pvp" })[(i - 1) % 4 + 1]
			local team = randomTeam(rng, rng:NextInteger(3, 5))
			local level, stars = rng:NextInteger(1, Config.MaxLevel), rng:NextInteger(1, Config.MaxStars)
			local mult = Config.statMultiplier(level, stars)
			local tie = if i % 2 == 0 then "P" else "E"
			local b, label
			if kind == "campaign" then
				local s = rng:NextInteger(1, #Campaign)
				local stage = Campaign[s]
				b = BattleEngine.new(team, stage.enemies, { heroMult = mults(team, mult), enemyScale = stage.scale, enemyHpScale = stage.hpScale, tieFirst = tie })
				label = "stage " .. stage.name
			elseif kind == "tower" then
				local n = rng:NextInteger(1, 120)
				local floor = Tower.floor(n)
				local ids = {}
				for _, rule in floor.rules do
					if rule.id ~= "Humble" and rule.id ~= "Sealed" then
						table.insert(ids, rule.id)
					end
				end
				b = BattleEngine.new(team, floor.enemies, { heroMult = mults(team, mult), enemyScale = floor.scale, enemyHpScale = floor.hpScale, rules = ids, tieFirst = tie })
				label = "Tower floor " .. n
			elseif kind == "duo" then
				local n = rng:NextInteger(1, 50)
				local floor = DuoTower.floor(n)
				local partner = randomTeam(rng, rng:NextInteger(3, 5))
				b = BattleEngine.new(team, floor.enemies, {
					heroMult = mults(team, mult), partnerTeam = partner, partnerMult = mults(partner, mult),
					enemyScale = floor.scale, enemyHpScale = floor.hpScale, enemyHeroMult = floor.heroMult, enemyHeroStars = floor.heroStars, tieFirst = tie,
				})
				label = "Duo floor " .. n
			else
				local other = randomTeam(rng, rng:NextInteger(3, 5))
				b = BattleEngine.new(team, other, {
					pvp = { roundLimit = EchoDuels.ROUND_LIMIT, limitRule = EchoDuels.LIMIT_RULE, suddenDeathRound = EchoDuels.SUDDEN_DEATH_ROUND, suddenDeathStep = EchoDuels.SUDDEN_DEATH_STEP },
					heroMult = EchoDuels.mults(team), enemyMult = EchoDuels.mults(other), tieFirst = tie,
				})
				label = "Echo Duel vs " .. teamText(other)
			end
			local ok, result = pcall(auto, b)
			if t.check(ok, "golden fights run", label .. ": " .. tostring(result)) then
				golden += 1
				local fp = string.format("%s in round %d, health left %d%% vs %d%%", result, b.round, math.floor(b:healthShare("P") * 100 + 0.5), math.floor(b:healthShare("E") * 100 + 0.5))
				t.metric(string.format("golden.%03d", i), fp, 0, string.format("Golden fight %d (%s, %s, level %d %d-star, %s)", i, teamText(team), label, level, stars, kind), true)
			end
		end
		t.note(string.format("%d golden fights replayed; any that changed are listed under Warnings.", golden))

		-- Hero strength: win rate of random teams that include each hero, on the late campaign at equal strength.
		local trng = Random.new(4242)
		local stats = {}
		for _, id in HERO_IDS do
			stats[id] = { fights = 0, wins = 0 }
		end
		local fights, wins = t.n(1500, 12000), 0
		for _ = 1, fights do
			local team = randomTeam(trng, 5)
			local stage = Campaign[trng:NextInteger(21, #Campaign)]
			-- Strong enough to win about half the time on this stage's scale.
			local mult = 0.7 * stage.scale * trng:NextNumber(0.9, 1.1)
			local b = BattleEngine.new(team, stage.enemies, { heroMult = mults(team, mult), enemyScale = stage.scale, enemyHpScale = stage.hpScale, tieFirst = if trng:NextInteger(1, 2) == 1 then "P" else "E" })
			local won = auto(b) == "win"
			wins += if won then 1 else 0
			for _, row in { team.Front, team.Back } do
				for _, id in row do
					stats[id].fights += 1
					stats[id].wins += if won then 1 else 0
				end
			end
		end
		local base = wins / fights
		local order = table.clone(HERO_IDS)
		table.sort(order, function(a, b)
			return stats[a].wins / math.max(1, stats[a].fights) > stats[b].wins / math.max(1, stats[b].fights)
		end)
		local rows = { "| Hero | Rarity | Fights | Win rate | vs average |", "|---|---|---|---|---|" }
		for _, id in order do
			local s = stats[id]
			local rate = s.wins / math.max(1, s.fights)
			table.insert(rows, string.format("| %s | %s | %d | %.0f%% | %+.0f |", id, HeroData[id].rarity, s.fights, rate * 100, (rate - base) * 100))
			t.metric("heroWinRate." .. id, math.floor(rate * 100 + 0.5) / 100, t.n(0.08, 0.04), "Win rate of random teams with " .. id, true)
		end
		t.metric("heroWinRate.average", math.floor(base * 100 + 0.5) / 100, 0.05, "Hero table: average win rate of the random teams")
		t.note(string.format("Hero strength table: %d random 5-hero teams on stages 3-1 to 5-10, all heroes at the same strength. "
			.. "Not a verdict on balance, just a way to see a hero move after a change.\n\n%s", fights, table.concat(rows, "\n")))
	end,
}
