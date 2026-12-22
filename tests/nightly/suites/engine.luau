-- Fight engine fuzzing: thousands of random fights in every mode (campaign, Tower rules, Duo, Echo Duels, tutorial),
-- with random and even nonsense player choices. After every turn the state must still make sense, every fight
-- must end inside its round limit, the same inputs must give the same fight, and Echo Duels must be fair.
local serde -- Lune's serde, from the runner

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local HeroData = require(Shared.Combat.HeroData)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Rules = require(Shared.Progression.Rules)
local Tower = require(Shared.Progression.Tower)
local DuoTower = require(Shared.Progression.DuoTower)
local EchoDuels = require(Shared.Progression.EchoDuels)
local Tutorial = require(Shared.Progression.Tutorial)

local HERO_IDS = {}
for id in HeroData do
	table.insert(HERO_IDS, id)
end
table.sort(HERO_IDS)

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

-- A random legal team: up to 2 front and 3 back, no hero twice, `allowed` filters ids.
local function randomTeam(rng, size, allowed, exclude)
	local pool = {}
	for _, id in HERO_IDS do
		if (not allowed or allowed(id)) and not (exclude and exclude[id]) then
			table.insert(pool, id)
		end
	end
	local team = { Front = {}, Back = {} }
	while #team.Front + #team.Back < size and #pool > 0 do
		local id = table.remove(pool, rng:NextInteger(1, #pool))
		local row = if rng:NextNumber() < 0.75 then HeroData[id].row elseif HeroData[id].row == "Front" then "Back" else "Front"
		if #team[row] >= (if row == "Front" then 2 else 3) then
			row = if row == "Front" then "Back" else "Front"
		end
		if #team[row] < (if row == "Front" then 2 else 3) then
			table.insert(team[row], id)
		end
	end
	return team
end

local function randomMults(rng, team)
	local mult = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			mult[id] = Config.statMultiplier(rng:NextInteger(1, Config.MaxLevel), rng:NextInteger(1, Config.MaxStars))
		end
	end
	return mult
end

-- Checks the state after a step. Returns false (and reports) on the first broken rule.
local function sane(t, b, label)
	for _, u in b.units do
		local where = string.format("%s, round %d, %s (%s)", label, b.round, u.id, u.def.id)
		if not t.check(finite(u.hp) and finite(u.maxHp) and finite(u.atk) and finite(u.spd) and finite(u.shield), "unit numbers stay finite (no NaN or infinity)", where) then
			return false
		end
		if not t.check(u.hp <= u.maxHp + 1e-6, "health never goes above max health", where .. string.format(" hp %.1f / %.1f", u.hp, u.maxHp)) then
			return false
		end
		if not t.check(u.maxHp > 0 and u.atk >= 0 and u.spd > 0, "max health, attack and speed stay positive", where) then
			return false
		end
		if not t.check(u.shield >= 0, "shields never go negative", where .. " shield " .. u.shield) then
			return false
		end
		if not t.check((u.alive and u.hp > 0) or (not u.alive and u.hp <= 0), "alive exactly when health is above 0", where .. string.format(" alive=%s hp=%.1f", tostring(u.alive), u.hp)) then
			return false
		end
		for i, cd in u.cooldowns do
			if not t.check(cd >= 0 and cd == math.floor(cd), "cooldowns are whole and never negative", where .. " ability " .. i .. " cd " .. cd) then
				return false
			end
		end
		if not t.check(u.chill >= 0 and u.rally >= 0 and u.trapped >= 0 and u.taunt >= 0, "effect timers never go negative", where) then
			return false
		end
		for _, list in { u.burns, u.poisons } do
			for _, dot in list do
				if not t.check(finite(dot.dmg) and dot.dmg >= 0 and dot.ticks > 0 and b.byId[dot.source] ~= nil, "Burn and Poison entries are valid", where) then
					return false
				end
			end
		end
	end
	return true
end

local function eventsOk(t, b, events, label)
	for _, e in events do
		if not t.check(type(e) == "table" and type(e.type) == "string", "every event has a type", label) then
			return false
		end
		for _, field in { "source", "target", "unit" } do
			local v = e[field]
			if type(v) == "string" and not t.check(b.byId[v] ~= nil, "events only name units in the fight", label .. " event " .. e.type .. "." .. field .. "=" .. v) then
				return false
			end
		end
		for k, v in e do
			if type(v) == "number" and not t.check(finite(v), "event numbers are finite", label .. " event " .. e.type .. "." .. tostring(k)) then
				return false
			end
		end
	end
	return true
end

-- Plays one fight to the end. `pick(b, rng)` gives the player's choice (nil = auto).
-- Returns result, a text log for determinism checks, and whether everything stayed sane.
local function play(t, b, rng, label, opts)
	local log = {}
	local steps, limit = 0, (b.roundLimit + 3) * #b.units * 3 + 50
	local addAt = opts and opts.addHeroAfterRound
	while true do
		if addAt and b.round == addAt and #b.queue == 0 then
			b:addHero(opts.addHero, opts.addRow)
			addAt = nil
		end
		local events, canAct = b:startTurn()
		if not eventsOk(t, b, events, label) then
			return nil, log, false
		end
		if canAct then
			local choice = nil
			if b:needsChoice(false) and rng then
				local roll = rng:NextNumber()
				local ready = b:readyAbilities(b.current)
				if roll < 0.45 and #ready > 0 then
					choice = ready[rng:NextInteger(1, #ready)]
				elseif roll < 0.65 then
					choice = 0
				elseif roll < 0.7 then
					choice = ({ 99, -1, 2.5, 4 })[rng:NextInteger(1, 4)] -- what a hacked client could send
				end
			end
			local acted = b:resolveAction(choice)
			if not eventsOk(t, b, acted, label) then
				return nil, log, false
			end
			for _, e in acted do
				table.insert(log, e.type .. ":" .. tostring(e.source) .. ">" .. tostring(e.target) .. "=" .. tostring(e.amount))
			end
		end
		if not sane(t, b, label) then
			return nil, log, false
		end
		local result = b:endTurn()
		steps += 1
		if steps % 7 == 0 then
			local ok, err = pcall(function()
				return serde.encode("json", b:snapshot())
			end)
			if not t.check(ok, "the battle snapshot can be sent to the client", label .. ": " .. tostring(err)) then
				return nil, log, false
			end
		end
		if result then
			t.check(b.round <= b.roundLimit + 1, "fights end by their round limit", string.format("%s ended in round %d, limit %d", label, b.round, b.roundLimit))
			table.insert(log, "result:" .. result .. "@" .. b.round)
			return result, log, true
		end
		if not t.check(steps < limit, "fights always end", label .. " still going after " .. steps .. " turns") then
			return nil, log, false
		end
	end
end

-- One random fight of a random kind, built from a seed so it can be replayed exactly.
local KINDS = { "campaign", "tower", "duo", "pvp", "tutorial" }
local function build(seed)
	local rng = Random.new(seed)
	local kind = KINDS[(seed % #KINDS) + 1]
	local tie = if rng:NextInteger(1, 2) == 1 then "P" else "E"
	local label = kind .. " seed " .. seed
	if kind == "campaign" then
		local i = rng:NextInteger(1, #Campaign)
		local stage = Campaign[i]
		local team = randomTeam(rng, rng:NextInteger(1, 5))
		return BattleEngine.new(team, stage.enemies, { heroMult = randomMults(rng, team), enemyScale = stage.scale, enemyHpScale = stage.hpScale, tieFirst = tie }), rng, label .. " stage " .. stage.name
	elseif kind == "tower" then
		local n = rng:NextInteger(1, 150)
		local floor = Tower.floor(n)
		local ids, humble, sealed = {}, false, false
		for _, rule in floor.rules do
			table.insert(ids, rule.id)
			humble = humble or rule.id == "Humble"
			sealed = sealed or rule.id == "Sealed"
		end
		local team = randomTeam(rng, if sealed then Tower.SEALED_SLOTS else rng:NextInteger(1, 5), if humble then function(id)
			return Tower.HUMBLE_RARITIES[HeroData[id].rarity] == true
		end else nil)
		return BattleEngine.new(team, floor.enemies, { heroMult = randomMults(rng, team), enemyScale = floor.scale, enemyHpScale = floor.hpScale, rules = ids, tieFirst = tie }), rng, label .. " floor " .. n .. " rules " .. table.concat(ids, "+")
	elseif kind == "duo" then
		local n = rng:NextInteger(1, 60)
		local floor = DuoTower.floor(n)
		local ids = {}
		for _, rule in floor.rules do
			if rule.id ~= "Humble" and rule.id ~= "Sealed" then
				table.insert(ids, rule.id)
			end
		end
		local host = randomTeam(rng, rng:NextInteger(1, 5))
		local guest = randomTeam(rng, rng:NextInteger(1, 5))
		return BattleEngine.new(host, floor.enemies, {
			heroMult = randomMults(rng, host), partnerTeam = guest, partnerMult = randomMults(rng, guest),
			enemyScale = floor.scale, enemyHpScale = floor.hpScale, enemyHeroMult = floor.heroMult, enemyHeroStars = floor.heroStars, rules = ids, tieFirst = tie,
		}), rng, label .. " Duo floor " .. n
	elseif kind == "pvp" then
		local a, e = randomTeam(rng, rng:NextInteger(1, 5)), randomTeam(rng, rng:NextInteger(1, 5))
		return BattleEngine.new(a, e, {
			pvp = { roundLimit = EchoDuels.ROUND_LIMIT, limitRule = EchoDuels.LIMIT_RULE, suddenDeathRound = EchoDuels.SUDDEN_DEATH_ROUND, suddenDeathStep = EchoDuels.SUDDEN_DEATH_STEP },
			heroMult = EchoDuels.mults(a), enemyMult = EchoDuels.mults(e), tieFirst = tie,
		}), rng, label .. " Echo Duel"
	end
	return BattleEngine.new(Tutorial.TEAM, Tutorial.ENEMIES, { enemyScale = Tutorial.ENEMY_SCALE, enemyHpScale = Tutorial.ENEMY_HP_SCALE, tieFirst = tie }), rng, label
end

return {
	run = function(t)
		serde = t.serde
		local count = t.n(600, 10000)
		local results, broken = {}, 0
		for seed = 1, count do
			local b, rng, label = build(seed)
			local opts = if string.find(label, "tutorial", 1, true) then { addHeroAfterRound = 1, addHero = Tutorial.GUEST.hero, addRow = Tutorial.GUEST.row } else nil
			local ok, result, log, fine = pcall(play, t, b, rng, label, opts)
			if not t.check(ok, "fights never crash", label .. ": " .. tostring(result)) then
				broken += 1
			elseif fine then
				local kind = string.match(label, "^%a+")
				results[kind] = results[kind] or { n = 0, win = 0, draw = 0 }
				results[kind].n += 1
				results[kind].win += if result == "win" then 1 else 0
				results[kind].draw += if result == "draw" then 1 else 0
				-- Same seed, same fight: replay a few and compare every event.
				if seed % 10 == 0 then
					local b2, rng2 = build(seed)
					local ok2, result2, log2 = pcall(play, t, b2, rng2, label .. " (replay)", opts)
					t.check(ok2 and result2 == result and table.concat(log2, "\n") == table.concat(log, "\n"), "the same choices give the same fight", label)
				end
			else
				broken += 1
			end
		end
		local rows = { "| Kind | Fights | Side P won | Draws |", "|---|---|---|---|" }
		for _, kind in KINDS do
			local r = results[kind]
			if r then
				table.insert(rows, string.format("| %s | %d | %.0f%% | %d |", kind, r.n, r.win / r.n * 100, r.draw))
			end
		end
		t.note(string.format("%d random fights with random choices (%d broke).\n\n%s", count, broken, table.concat(rows, "\n")))

		-- End rules, checked directly (random fights almost never reach the round limit).
		local function fresh(pvp)
			local team = { Front = { "Guard" }, Back = { "Stoker" } }
			if pvp then
				return BattleEngine.new(team, team, { pvp = { roundLimit = EchoDuels.ROUND_LIMIT, limitRule = EchoDuels.LIMIT_RULE, suddenDeathRound = EchoDuels.SUDDEN_DEATH_ROUND, suddenDeathStep = EchoDuels.SUDDEN_DEATH_STEP }, tieFirst = "P" })
			end
			return BattleEngine.new(team, Campaign[1].enemies, { tieFirst = "P" })
		end
		local b = fresh(false)
		b.round = b.roundLimit + 1
		t.check(b:endTurn() == "lose", "PvE: reaching the round limit is a loss for the player (D-015)", "")
		b = BattleEngine.new({ Front = { "Guard" }, Back = {} }, Campaign[1].enemies, { rules = { "ShortFuse" }, tieFirst = "P" })
		b.round = BattleEngine.Tuning.RULE_ROUND_LIMIT + 1
		t.check(b:endTurn() == "lose", "Short fuse floors end at their own round limit", "")
		b = fresh(false)
		for _, u in b.units do
			if u.side == "E" then
				u.alive, u.hp = false, 0
			end
		end
		t.check(b:endTurn() == "win", "PvE: no enemies left is a win", "")
		if EchoDuels.LIMIT_RULE ~= "draw" then
			b = fresh(true)
			b.round = b.roundLimit + 1
			t.check(b:endTurn() == "draw", "Echo Duels: equal health at the round limit is a draw", "")
			b = fresh(true)
			b.round = b.roundLimit + 1
			b.units[3].hp -= 1
			t.check(b:endTurn() == "win", "Echo Duels: more health left at the round limit wins", "")
		end
		b = fresh(true)
		for _, u in b.units do
			u.alive, u.hp = false, 0
		end
		t.check(b:endTurn() == "draw", "Echo Duels: both teams down at once is a draw", "")

		-- Echo Duels fairness: the same team on both sides, once with each side winning the round-1 tie.
		-- Whoever is "player 1" (side P) must not have an edge.
		local rng = Random.new(777)
		local mirrors, pWins, eWins, draws, flipped = t.n(150, 1200), 0, 0, 0, 0
		for i = 1, mirrors do
			local team = randomTeam(rng, rng:NextInteger(1, 5))
			local outcome = {}
			for _, tie in { "P", "E" } do
				local b = BattleEngine.new(team, team, {
					pvp = { roundLimit = EchoDuels.ROUND_LIMIT, limitRule = EchoDuels.LIMIT_RULE, suddenDeathRound = EchoDuels.SUDDEN_DEATH_ROUND, suddenDeathStep = EchoDuels.SUDDEN_DEATH_STEP },
					heroMult = EchoDuels.mults(team), enemyMult = EchoDuels.mults(team), tieFirst = tie,
				})
				local ok, result = pcall(play, t, b, nil, "Echo mirror " .. i, nil)
				t.check(ok, "fights never crash", "Echo mirror " .. i .. ": " .. tostring(result))
				outcome[tie] = if ok and result then result else "broken"
				pWins += if outcome[tie] == "win" then 1 else 0
				eWins += if outcome[tie] == "lose" then 1 else 0
				draws += if outcome[tie] == "draw" then 1 else 0
			end
			-- Swapping who wins the tie should swap the result (or both draw).
			local mirrored = (outcome.P == "win" and outcome.E == "lose") or (outcome.P == "lose" and outcome.E == "win") or (outcome.P == "draw" and outcome.E == "draw")
			flipped += if mirrored then 1 else 0
			if not mirrored and outcome.P == outcome.E and outcome.P ~= "draw" then
				t.warn("Echo Duels mirror fight: the same side wins no matter who acts first", string.format("team %s / %s: %s both times", table.concat(team.Front, ","), table.concat(team.Back, ","), outcome.P))
			end
		end
		local fights = mirrors * 2
		local pShare = pWins / math.max(1, pWins + eWins)
		t.metric("echo.sideP.winShare", math.floor(pShare * 1000 + 0.5) / 1000, 0.05, "Echo Duels mirror: share of decided fights won by side P (fair = 0.5)")
		t.metric("echo.mirrorSymmetric", math.floor(flipped / mirrors * 1000 + 0.5) / 1000, 0.05, "Echo Duels mirror: share where swapping the tie swaps the result")
		t.check(flipped / mirrors >= 0.95, "Echo Duels mirror fights are fair: swapping who wins the round-1 tie swaps the result", string.format("only %d of %d mirror teams flipped", flipped, mirrors))
		if math.abs(pShare - 0.5) > 0.06 then
			t.warn("Echo Duels is not fair between the two sides", string.format("side P won %.1f%% of %d decided mirror fights", pShare * 100, pWins + eWins))
		end
		t.note(string.format("Echo Duels mirror test: %d fights, side P won %d, side E won %d, %d draws; swapping the round-1 tie swapped the result in %d of %d teams.", fights, pWins, eWins, draws, flipped, mirrors))
	end,
}
