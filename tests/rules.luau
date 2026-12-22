-- Checks the rules that decide teams, rewards and fights. An error means a rule broke.
-- Run it in Studio after a Rojo sync: paste this whole file into the command bar (View > Command Bar).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Afk = require(Shared.Progression.Afk)
local BattleEngine = require(Shared.Combat.BattleEngine)
local BattleStats = require(Shared.Combat.BattleStats)
local Campaign = require(Shared.Progression.Campaign)
local CodeRules = require(Shared.Progression.CodeRules)
local Config = require(Shared.Progression.Config)
local DuoTower = require(Shared.Progression.DuoTower)
local Effects = require(Shared.Combat.Effects)
local Expeditions = require(Shared.Progression.Expeditions)
local Evolution = require(Shared.Progression.Evolution)
local Evolutions = require(Shared.Combat.Evolutions)
local HeroData = require(Shared.Combat.HeroData)
local Rules = require(Shared.Progression.Rules)
local Shop = require(Shared.Progression.Shop)

-- Getting heroes
local heroes = {}
assert(Rules.grantHero(heroes, "Guard") == true, "the first copy is new")
assert(Rules.grantHero(heroes, "Guard") == false, "the second copy is a duplicate")
assert(heroes.Guard.dupes == 1 and heroes.Guard.level == 1 and heroes.Guard.stars == 1)
for _, id in { "Herbalist", "Stoker", "Pyre", "Tracker", "Warden", "Skater" } do
	Rules.grantHero(heroes, id)
end
assert(heroes.Pyre ~= heroes.Guard and heroes.Pyre.dupes == 0, "heroes must not share one save")

-- Teams, including the ones only a hacked client would send
local function valid(front: any, back: any, slots: number?): boolean
	return Rules.validTeam({ Front = front, Back = back }, heroes, slots or 5)
end
assert(valid({ "Guard" }, { "Herbalist", "Stoker" }))
assert(not valid({}, {}), "an empty team cannot fight")
assert(Rules.validTeam({ Front = {}, Back = {} }, heroes, 5, true), "an empty team can be saved")
assert(not valid({ "Guard", "Guard" }, {}), "same hero twice")
assert(not valid({ "Guard" }, { "Guard" }), "same hero in both rows")
assert(not valid({ "Guard", "Warden", "Pyre" }, {}), "front row too long")
assert(not valid({}, { "Herbalist", "Stoker", "Pyre", "Tracker" }), "back row too long")
assert(not valid({ "Guard", "Warden" }, { "Pyre" }, 2), "more heroes than open slots")
assert(not valid({ "Sniper" }, {}), "hero not owned")
assert(not valid({ 5 }, {}), "not a hero id")
assert(not valid({ "Guard", extra = "Warden" }, {}), "hidden extra hero")
assert(not valid({ [1] = "Guard", [3] = "Warden" }, {}), "list with a gap")
assert(not valid("Guard", {}), "row is not a list")
assert(not Rules.validTeam(nil, heroes, 5), "no team")
for slots = 1, 5 do
	local team = Rules.autoFill(heroes, slots)
	assert(Rules.validTeam(team, heroes, slots) and Rules.teamSize(team) == slots, "auto-fill must be legal and full")
end
local function classes(team: any): { [string]: number }
	local count = { DPS = 0, Tank = 0, Support = 0, Healer = 0 }
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			count[HeroData[id].class] += 1
		end
	end
	return count
end
local everyone = {}
for id, def in HeroData do
	assert(({ DPS = true, Tank = true, Support = true, Healer = true })[def.class], id .. " needs a class in HeroData")
	everyone[id] = Rules.newHero()
end
local count = classes(Rules.powerFill(everyone, 5)) -- with 5 heroes autoFill picks a tested team (tests/autofill.luau)
assert(count.DPS == 2 and count.Tank == 2 and count.Support == 1, "auto-fill builds 2 DPS, 2 tanks and a support")
count = classes(Rules.autoFill({ Guard = Rules.newHero(), Herbalist = Rules.newHero(), Stoker = Rules.newHero() }, 3))
assert(count.DPS == 1 and count.Tank == 1 and count.Healer == 1, "a healer stands in for a missing support")
assert(Rules.teamSize(Rules.autoFill({ Stoker = Rules.newHero(), Pyre = Rules.newHero() }, 5)) == 2, "only two heroes owned")
local strong = { Guard = Rules.newHero(), Skater = Rules.newHero(), Stoker = Rules.newHero() }
strong.Skater.level = 20
assert(table.find(Rules.autoFill(strong, 2).Back, "Skater"), "power comes first")

local weak = { Bellringer = Rules.newHero(), IceFisher = Rules.newHero(), FrostKnight = Rules.newHero(), Skater = Rules.newHero() }
weak.Bellringer.level = 12
assert(table.find(Rules.autoFill(weak, 3).Back, "Bellringer"), "a synergy never beats a much stronger hero")
weak.Bellringer.level = 1
local trio = Rules.autoFill(weak, 3) -- the best trio of the four in the exact dump (0.51, next 0.47)
assert(trio.Front[1] == "FrostKnight" and table.find(trio.Back, "Bellringer") and table.find(trio.Back, "Skater"), "between equals, the ones that fit the team win")

-- AFK pay
local save = { stage = 1, clear = 30, bonus = 0 }
local cap = Afk.pay(save, 1, Config.AfkCapSeconds)
local over = Afk.pay(save, 1, Config.AfkCapSeconds * 10)
assert(cap.gold > 0 and over.gold == cap.gold and over.xp == cap.xp, "time past the cap pays nothing")
local before = Afk.pay(save, 1, -100)
assert(before.gold == 0 and before.xp == 0, "a clock that runs backwards pays nothing")
assert(Afk.pay({ stage = 1, clear = 30, bonus = 60 }, 1, 3600).bonusUsed == 60, "the bonus is used once")

-- Duo score
assert(DuoTower.score(6, 60) > DuoTower.score(5, 1), "a higher floor always wins")
assert(DuoTower.score(5, 10) > DuoTower.score(5, 11), "fewer rounds break a tie")
local floor, rounds = DuoTower.unscore(DuoTower.score(61, 23))
assert(floor == 61 and rounds == 23)

-- Effect texts follow the numbers
assert(Effects.Info.Poison.text == "Deals 15% of the applying unit's attack as damage every turn for 3 turns. A Poisoned unit deals 10% less damage.")
assert(Effects.Info.Chill.text:sub(1, 26) == "40% less speed for 2 turns")

-- Every move shows its number, and Expeditions still finds the same effects in the texts
assert(HeroData.Tracker.abilities[1].text == `Hit every enemy for {math.floor(HeroData.Tracker.abilities[1].value * 100 + 0.5)}% of my attack.`)
for id, def in HeroData do
	local texts = { def.passive.text }
	for _, ability in def.abilities do
		table.insert(texts, ability.text)
	end
	assert(not string.find(table.concat(texts), "[{}]"), id .. " has a text with an unfilled number")
	assert(def.event or not string.find(table.concat(texts), "TODO", 1, true), id .. " is still a draft (tools/new-hero) and can't be in summons")
end
for id, effects in {
	Tracker = { "Poison", "Mark" }, Stoker = { "Burn" }, Pyre = { "Burn" }, Guard = { "Shield" }, Alchemist = { "Poison" },
} do
	local found = 0
	for _ in Expeditions.effectsOf(id) do
		found += 1
	end
	assert(found == #effects, id .. " uses other effects than before")
	for _, effect in effects do
		assert(Expeditions.effectsOf(id)[effect], id .. " should use " .. effect)
	end
end

-- New heroes join empty party slots, and nobody already there is moved
do
	local owned = {}
	for _, id in { "Guard", "Herbalist", "Stoker", "Warden", "Pyre", "Tracker" } do
		Rules.grantHero(owned, id)
	end
	local function start()
		return { Front = { "Guard" }, Back = { "Herbalist", "Stoker" } }
	end
	local full = start()
	assert(#Rules.joinTeam(full, owned, { "Pyre" }, 3) == 0 and Rules.teamSize(full) == 3, "a full party stays as it is")
	local open = start()
	Rules.joinTeam(open, owned, { "Guard", "Warden", "Pyre", "Tracker" }, 5)
	assert(Rules.teamSize(open) == 5 and Rules.validTeam(open, owned, 5), "open slots are filled with a legal party")
	assert(open.Front[1] == "Guard" and open.Back[1] == "Herbalist" and open.Back[2] == "Stoker")
	local empty = { Front = {}, Back = {} }
	Rules.joinTeam(empty, owned, { "Herbalist", "Stoker", "Pyre", "Tracker" }, 5)
	assert(Rules.teamSize(empty) == 4 and Rules.validTeam(empty, owned, 5))

	-- A slot that opens through XP is filled by the strongest hero not in the party
	local level = Config.PlayerXpPerLevel
	local four = Rules.xpForLevel(Config.SlotUnlocks[4])
	owned.Tracker.level = 40
	local data = { xp = four - 10, team = start(), heroes = owned }
	assert(Rules.addXp(data, 5) == nil and Rules.teamSize(data.team) == 3 and data.xp == four - 5, "no new slot, nobody joins")
	local joined = Rules.addXp(data, 5) :: { string }
	assert(#joined == 1 and joined[1] == "Tracker" and Rules.joinedText(joined) == "Tracker joined your party!")
	assert(Rules.teamSize(data.team) == 4 and data.team.Front[1] == "Guard" and data.team.Back[1] == "Herbalist")
	assert(Rules.addXp(data, 5) == nil and Rules.joinedText(nil) == "", "only the opened slot is filled, once")
	data.team = { Front = { "Guard" }, Back = {} } -- the player keeps slots empty on purpose
	assert(#(Rules.addXp(data, 2 * level) :: { string }) == 1 and Rules.teamSize(data.team) == 2, "one new slot, one hero")
	local jump = { xp = 0, team = start(), heroes = owned }
	assert(#(Rules.addXp(jump, 10 * level) :: { string }) == 2 and Rules.validTeam(jump.team, owned, 5), "two slots at once")
	local few = { xp = 0, team = start(), heroes = { Guard = owned.Guard, Herbalist = owned.Herbalist, Stoker = owned.Stoker } }
	assert(Rules.addXp(few, 10 * level) == nil and Rules.teamSize(few.team) == 3, "nobody left to join")

	-- XP per level: 1 more each level, and past level 5 that increase grows by 1 each level
	for at, more in { 0, 1, 2, 3, 4, 6, 9, 13, 18, 24 } do
		assert(Rules.xpNeeded(at) == level + more, "XP needed at level " .. at)
		local total = Rules.xpForLevel(at)
		assert(Rules.playerLevel(total) == at, "reaches level " .. at)
		assert(total == 0 or Rules.playerLevel(total - 1) == at - 1, "1 XP short of level " .. at)
	end
end

-- Fight stats: Guard shields himself or a friend, Herbalist heals
local battle = BattleEngine.new({ Front = { "Guard" }, Back = { "Herbalist", "Lamplighter" } }, Campaign[1].enemies)
local stats = BattleStats.new(battle)
local over: string? = nil
while not over do
	local events, canAct = battle:startTurn()
	stats:record(events)
	if canAct then
		stats:record(battle:resolveAction(nil))
	end
	over = battle:endTurn()
end
local healed, healedSelf, blocked = 0, 0, 0
for _, row in stats:summary() do
	assert(row.healedSelf <= row.healing and row.blocked >= 0)
	if row.side == "P" then
		healed, healedSelf, blocked = healed + row.healing, healedSelf + row.healedSelf, blocked + row.blocked
	end
end
assert(healed > healedSelf and blocked > 0, "healing and blocking must show up in the stats")

-- A whole fight on auto
local result, turns = BattleEngine.simulateAuto({ Front = { "Guard", "Warden" }, Back = { "Herbalist", "Stoker", "Pyre" } }, Campaign[1].enemies)
assert(result == "win" and turns > 0, "five heroes must beat stage 1")

-- The guided first battle starts mid-fight, and following Guard (or only attacking) still wins
do
	local Tutorial = require(Shared.Progression.Tutorial)
	local lost = 0
	for run = 1, 300 do
		local battle = BattleEngine.new(Tutorial.TEAM, Tutorial.ENEMIES, { enemyScale = Tutorial.ENEMY_SCALE, enemyHpScale = Tutorial.ENEMY_HP_SCALE })
		Tutorial.setScene(battle)
		for _, u in battle.units do
			assert(u.hp > 0 and u.hp < u.maxHp, "everyone starts hurt")
			assert(u.shield > 0 or u.regen ~= nil or #u.poisons > 0 or u.marked, u.name .. " starts with no effect on it")
			assert(#u.burns == 0, "nobody starts Burning, or Stoker's double hit comes before Pyre teaches it")
		end
		local listen = run % 2 == 0 -- half follow every lesson, half only use basic attacks
		local taught, over = {}, nil
		local herbalist
		for _, u in battle.units do
			herbalist = if u.def.id == "Herbalist" then u else herbalist
		end
		for _, poison in herbalist.poisons do
			-- The fight now ends in round 3 (on Pyre's Detonate), so the length is checked here as well.
			assert(poison.ticks <= 3, "the starting Poison on Herbalist must wear off by round 4")
		end
		while not over do
			if battle.round == 4 and not taught.ticked then
				taught.ticked = true -- the effects she arrived with run out like any others
				assert(#herbalist.poisons == 0, "the starting Poison wore off")
			end
			if battle.round == 1 and #battle.queue == 0 and not taught.guest then
				taught.guest = true
				battle:addHero(Tutorial.GUEST.hero, Tutorial.GUEST.row)
			end
			local _, canAct = battle:startTurn()
			if canAct then
				local choice = 0
				for _, move in Tutorial.MOVES do
					if listen and not taught[move.step] and move.hero == battle.current.def.id and (move.ability == 0 or table.find(battle:readyAbilities(battle.current), move.ability)) then
						taught[move.step] = true
						choice = move.ability
						break
					end
				end
				battle:resolveAction(if battle:needsChoice(false) then choice else nil)
			end
			over = battle:endTurn()
		end
		if over ~= "win" then
			lost += 1
		end
	end
	assert(lost == 0, lost .. " of 300 guided first battles were lost")

	-- Played the way BattleService.runTutorial plays it (each lesson's move is the one used), the fight
	-- always ends on Pyre's Detonate killing the last enemy, and the moves before it never finish the fight.
	local ended = 0
	for _ = 1, 1000 do
		local battle = BattleEngine.new(Tutorial.TEAM, Tutorial.ENEMIES, { enemyScale = Tutorial.ENEMY_SCALE, enemyHpScale = Tutorial.ENEMY_HP_SCALE })
		Tutorial.setScene(battle)
		local taught, over, finisher = {}, nil, nil
		while not over do
			if battle.round == 1 and #battle.queue == 0 and not taught.guest then
				taught.guest = true
				battle:addHero(Tutorial.GUEST.hero, Tutorial.GUEST.row)
			end
			local _, canAct = battle:startTurn()
			local unit = battle.current
			if canAct and unit then
				local choice = nil
				if battle:needsChoice(false) then
					choice = 0
					local ready = battle:readyAbilities(unit)
					for _, move in Tutorial.MOVES do
						if not taught[move.step] and move.hero == unit.def.id and (move.ability == 0 or table.find(ready, move.ability)) then
							taught[move.step] = true
							choice = move.ability
							break
						end
					end
				end
				local alive = 0
				for _, u in battle.units do
					alive += if u.side == "E" and u.hp > 0 then 1 else 0
				end
				battle:resolveAction(choice)
				local left = 0
				for _, u in battle.units do
					left += if u.side == "E" and u.hp > 0 then 1 else 0
				end
				if alive > 0 and left == 0 then
					finisher = unit.def.id .. ":" .. tostring(choice)
				end
			end
			over = battle:endTurn()
		end
		assert(over == "win", "a guided first battle was lost")
		assert(finisher == Tutorial.GUEST.hero .. ":2", "the guided first battle must end on Pyre's Detonate, not " .. tostring(finisher))
		assert(taught.detonate, "Pyre never got to Detonate")
		ended += 1
	end
	assert(ended == 1000)
end

-- Codes: each works once, until its last day
do
	local codes = { GIFT = { gems = 5 }, DATED = { gold = 2, expires = "2026-12-31" }, TYPO = { gold = 2, expires = "soon" }, ODD = { gold = -5, gems = 0 / 0 } } :: any
	local day = os.time({ year = 2026, month = 12, day = 31, hour = 12 })
	local function check(text: any, used: { string }, now: number?)
		return CodeRules.check(codes, used, CodeRules.clean(text), now or day)
	end
	local pay = check(" gi ft ", {})
	assert(pay and pay.gems == 5 and pay.gold == 0 and pay.cores == 0, "case and spaces don't matter")
	assert(not check("GIFT", { "GIFT" }), "a code works once")
	assert(not check("NOPE", {}) and not check("", {}) and not check(5, {}) and not check(string.rep("A", 500), {}))
	assert(check("DATED", {}) and not check("DATED", {}, day + 2 * 86400), "a code ends after its last day")
	assert(not check("TYPO", {}), "a wrong date closes the code")
	local odd = check("ODD", {})
	assert(odd and odd.gold == 0 and odd.gems == 0, "strange amounts pay nothing")
end

-- Group-only codes: pay only members of the group, and fail closed when the group can't be checked
do
	local codes = {
		JOIN = { gems = 50, group = true },
		THEIRS = { gems = 5, group = 777 },
		BADGROUP = { gems = 5, group = "yes" },
		HALF = { gems = 5, group = 1.5 },
		OLDJOIN = { gems = 5, group = true, expires = "2020-01-01" },
		OPEN = { gems = 1, group = false },
	} :: any
	local now = os.time({ year = 2026, month = 12, day = 20, hour = 12 })
	local OWNER = 4242
	local asked: { number } = {}
	local function member(answer: boolean?, fails: boolean?)
		return function(groupId: number): boolean?
			table.insert(asked, groupId)
			if fails then
				error("Roblox is down")
			end
			return answer
		end
	end
	local function check(code: string, m: any, used: { string }?, owner: number?)
		return CodeRules.check(codes, used or {}, code, now, m, owner)
	end
	local pay = check("JOIN", member(true), nil, OWNER)
	assert(pay and pay.gems == 50, "a group member gets a group code")
	assert(asked[#asked] == OWNER, "group = true asks about the group that owns the game")
	local none, why = check("JOIN", member(false), nil, OWNER)
	assert(not none and why == CodeRules.JOIN_GROUP, "a player outside the group is told to join")
	none, why = check("JOIN", member(nil), nil, OWNER)
	assert(not none and why == CodeRules.GROUP_CHECK_FAILED, "a failed check asks to try again and pays nothing")
	none, why = check("JOIN", member(true, true), nil, OWNER)
	assert(not none and why == CodeRules.GROUP_CHECK_FAILED, "an error in the check pays nothing")
	none = check("JOIN", member("yes" :: any), nil, OWNER)
	assert(not none, "only a real true counts as a member")
	assert(not check("JOIN", member(true), nil, nil), "group = true in a person-owned game never pays")
	assert(not check("JOIN", nil, nil, OWNER), "no group check given: group codes never pay")
	pay = check("THEIRS", member(true), nil, OWNER)
	assert(pay and asked[#asked] == 777, "a group id asks about that group")
	assert(not check("BADGROUP", member(true), nil, OWNER), "a group typo keeps the code closed")
	assert(not check("HALF", member(true), nil, OWNER), "a group id must be a whole number")
	local count = #asked
	none, why = check("JOIN", member(true), { "JOIN" }, OWNER)
	assert(not none and why == "You already used that code" and #asked == count, "a used code doesn't ask Roblox again")
	none, why = check("OLDJOIN", member(true), nil, OWNER)
	assert(not none and why == "That code has expired" and #asked == count, "an expired code doesn't ask Roblox")
	pay = check("OPEN", nil, nil, nil)
	assert(pay and pay.gems == 1 and #asked == count, "group = false is a normal code")
	assert(CodeRules.check({ GIFT = { gems = 5 } } :: any, {}, "GIFT", now), "codes without a group work as before")
	print("Group code checks passed")
end

-- Robux receipts: Roblox may send the same receipt again, and it must never pay twice
do
	local s = Shop.newSave()
	assert(Shop.markPaid(s, "r1") == true, "a new receipt pays")
	assert(Shop.markPaid(s, "r1") == false, "the same receipt again pays nothing")
	for i = 2, 60 do
		Shop.markPaid(s, "r" .. i)
	end
	assert(#s.receipts == 50 and s.receipts[50] == "r60", "only the newest receipts are kept")
	assert(Shop.markPaid(s, "r60") == false, "the newest receipt is still remembered")
end

-- Buying one hero copy with Rift Cores (Gabr's 10x cheaper prices).
do
	local expect = { Common = 10, Rare = 30, Epic = 100, Legendary = 300, Mythic = 600 }
	local checked = 0
	for id, def in HeroData do
		if typeof(def) == "table" and def.rarity then
			local cost, why = Rules.copyCost(id)
			if Config.ShardHeroes[id] or def.event then
				assert(cost == nil and why, id .. " must not be buyable")
			else
				assert(cost == expect[def.rarity], id .. " copy costs the wrong amount")
				checked += 1
			end
		end
	end
	assert(checked > 10, "copy prices checked for every hero")
	for rarity, cost in Config.CoreCopyCost do
		assert(Config.CoreSpareCopy[rarity] <= cost, rarity .. " copies must not pay back more than they cost")
	end
	assert(Rules.copyCost("Timekeeper") == nil, "the shard hero can't be bought")
	assert(Rules.copyCost("SnowglobeKeeper") == nil, "event heroes can't be bought")
	local mine = { Guard = Rules.newHero() }
	assert(Rules.copyProblem(mine, "Pyre", 99999) == "Not owned", "only owned heroes")
	assert(Rules.copyProblem(mine, "Guard", 9) ~= nil, "not enough cores")
	assert(Rules.copyProblem(mine, "Guard", 10) == nil, "exactly enough cores works")
end

-- Star-ups cost copies, and gold from 4 stars on (2,500 x the new star)
do
	local h = Rules.newHero()
	for star, gold in { [1] = 0, [2] = 0, [3] = 10000, [4] = 12500 } do
		h.stars = star
		assert(Rules.starGoldCost(h) == gold, "star gold to " .. (star + 1))
	end
	h.stars = Config.MaxStars
	assert(Rules.starGoldCost(h) == nil and Rules.starProblem(h, 1e9) == "Already max stars", "no cost at max stars")
	h.stars, h.dupes = 1, 0
	assert(Rules.starProblem(h, 1e9) ~= nil, "needs the copies")
	h.dupes = 1
	assert(Rules.starProblem(h, 0) == nil, "2 stars need no gold")
	h.stars, h.dupes = 3, 3
	assert(Rules.starProblem(h, 9999) ~= nil, "not enough gold")
	assert(Rules.starProblem(h, 10000) == nil, "exactly enough gold works")
end

-- Star up all: free star-ups first, then gold ones best rarity first until the gold runs out
do
	local common, legend
	for id, def in HeroData do
		if not def.event then
			if def.rarity == "Common" and (not common or id < common) then
				common = id
			end
			if def.rarity == "Legendary" and (not legend or id < legend) then
				legend = id
			end
		end
	end
	local mine = { [common] = Rules.newHero(), [legend] = Rules.newHero() }
	mine[common].dupes, mine[legend].dupes = 10, 10 -- enough copies to reach 5 stars (1+2+3+4)
	local steps, copies, gold = Rules.starUpAll(mine, Rules.starGoldCost({ stars = 3 } :: any) :: number)
	assert(mine[common].stars == 3, "the Common gets its free stars but no gold is left for 4")
	assert(mine[legend].stars == 4, "the Legendary gets the gold first")
	assert(#steps == 2 and copies == 3 + 3 + 3 and gold == Rules.starGoldCost({ stars = 3 } :: any), "totals")
	local again = Rules.starUpAll(mine, 0)
	assert(#again == 0, "nothing left without gold")
	mine[common].dupes = 0
	assert(#(Rules.starUpAll(mine, 1e9)) == 1 and mine[legend].stars == 5, "one more star for the one with copies")
end

-- Spare copies of a max-star hero turn into Rift Cores, after the Evolution copies
do
	local plain
	for id, def in HeroData do
		if def.rarity == "Legendary" and not def.event and Config.CoreCopyCost[def.rarity] then
			plain = id
			break
		end
	end
	assert(plain, "a Legendary hero")
	local wallet = { cores = 0 }
	local mine = { [plain] = Rules.newHero() }
	local done: any = mine[plain]
	done.evo = "A" -- already evolved (or nothing to evolve): no copies held back
	mine[plain].stars = Config.MaxStars - 1
	local isNew, cores = Rules.grantHero(mine, plain, wallet)
	assert(not isNew and cores == 0 and mine[plain].dupes == 1, "below max stars every copy is kept")
	mine[plain].stars = Config.MaxStars
	isNew, cores = Rules.grantHero(mine, plain, wallet)
	assert(cores == 2 * 300 and wallet.cores == 600 and mine[plain].dupes == 0, "a max-star hero turns the new copy and old extras into Cores")
	assert(Rules.copyProblem(mine, plain, 1e9) == Rules.MAX_STARS_NOTE, "no buying copies that would turn into Cores")

	local evo = "Pyre"
	assert(Evolutions.ByHero[evo], "Pyre evolves")
	local need = (Evolution.cost(evo))
	local rate = Config.CoreSpareCopy[HeroData[evo].rarity]
	mine[evo] = Rules.newHero()
	mine[evo].stars = Config.MaxStars
	mine[evo].dupes = need - 1
	assert(Rules.copyProblem(mine, evo, 1e9) == nil, "copies can still be bought for evolving")
	isNew, cores = Rules.grantHero(mine, evo)
	assert(cores == 0 and mine[evo].dupes == need, "copies Evolution needs are kept")
	isNew, cores = Rules.grantHero(mine, evo)
	assert(cores == rate and mine[evo].dupes == need, "copies past the Evolution reserve convert")
	assert(Rules.copyProblem(mine, evo, 1e9) == Rules.MAX_STARS_NOTE, "reserve full: no buying")
	local evolved: any = mine[evo]
	evolved.evo = "A"
	mine[evo].dupes = 0
	isNew, cores = Rules.grantHero(mine, evo)
	assert(cores == rate and mine[evo].dupes == 0, "after evolving every new copy converts")
	assert(Config.CoreSpareCopy.Common == 10 and Config.CoreSpareCopy.Mythic == 600, "spare copy rates")
end


-- Team power for the defeat screen: hero powers added up, the weakest hero, and a recommended power per stage
do
	local mine = { Guard = Rules.newHero(), Pyre = Rules.newHero(), Herbalist = Rules.newHero() }
	mine.Pyre.level = 10
	local team = { Front = { "Guard" }, Back = { "Pyre", "Herbalist" } }
	local sum = Rules.power("Guard", mine.Guard) + Rules.power("Pyre", mine.Pyre) + Rules.power("Herbalist", mine.Herbalist)
	assert(Rules.teamPower(team, mine) == sum, "team power adds up the hero powers")
	assert(Rules.teamPower({ Front = { "Guard", "Lancer" }, Back = {} }, mine) == Rules.power("Guard", mine.Guard), "heroes not owned count nothing")
	assert(Rules.weakestHero(team, mine) == "Herbalist", "the weakest hero is the lowest power")
	assert(Rules.weakestHero({ Front = {}, Back = {} }, mine) == nil, "no weakest hero in an empty team")
	mine.Guard.stars = 3
	assert(Rules.teamPower(team, mine) > sum, "more hero stars, more power")
	for i in Campaign do
		local three, five = Rules.recommendedPower(i, 3) :: number, Rules.recommendedPower(i, 5) :: number
		assert(three and five and three > 0 and five > 0 and three % 100 == 0, "every stage has a recommended power")
	end
	assert((Rules.recommendedPower(#Campaign, 5) :: number) > (Rules.recommendedPower(1, 5) :: number), "the last stage needs more than the first")
	assert(Rules.recommendedPower(#Campaign + 1, 5) == nil, "no recommendation past the last stage")
	-- Where a starter-team number exists and is higher, it counts for every slot count (feedback board: 1-6)
	local StagePower = require(Shared.Progression.StagePower)
	for i, need in StagePower do
		if need.starters and need.starters > need.all then
			assert(Rules.recommendedPower(i, 5) == math.floor(25 * need.starters + 0.5) * 100, "stage " .. i .. " uses the starter number with 5 slots")
		end
	end
end

-- The defeat screen's main reason: the most specific one, with "Under-powered." first when power is well short
do
	local LossReason = require(Shared.Progression.LossReason)
	local stats = { { side = "P", name = "Guard", damage = 1000, healing = 0 }, { side = "E", name = "Mender", damage = 500, healing = 200 } }
	assert((LossReason.pick({ hitLimit = true, stats = stats })) == "time", "the round limit comes first")
	stats[2].healing = 400
	assert((LossReason.pick({ stats = stats })) == "healer", "enemy healing near your damage is the reason")
	local key, text, under = LossReason.pick({ stats = stats })
	assert(key == "healer" and string.find(text, "Mender", 1, true) and not under, "it names the healer")
	stats[2].healing = 100
	local hit = { by = "Boss", target = "Guard", amount = 500, maxHp = 1000 }
	assert((LossReason.pick({ stats = stats, bigHit = hit })) == "bigHit", "a hit for half a hero's health")
	-- Under-powered and a specific reason: both, power first
	key, text, under = LossReason.pick({ stats = stats, bigHit = hit, power = 1485, recommended = 3200 })
	assert(key == "bigHit" and under and string.sub(text, 1, #LossReason.UNDER + 1) == LossReason.UNDER .. " " and string.find(text, "Boss hit Guard", 1, true), "under-powered, then the big hit")
	-- Close to recommended: only the specific reason
	key, text, under = LossReason.pick({ stats = stats, bigHit = hit, power = 900, recommended = 1000 })
	assert(key == "bigHit" and not under and not string.find(text, LossReason.UNDER, 1, true), "power close enough: no under-powered line")
	hit.amount = 100
	local fall = { name = "Guard", row = "Front", by = "Brute", round = 2, enemiesDown = 0 }
	assert((LossReason.pick({ stats = stats, bigHit = hit, firstFall = fall })) == "frontLine", "the front line fell before any enemy")
	-- The strongest hero fell first: no "level up your front heroes" advice
	key, text = LossReason.pick({ stats = stats, bigHit = hit, firstFall = fall, strongest = "Guard" })
	assert(key == "frontLine" and string.find(text, "your strongest hero", 1, true) and not string.find(text, "Level up your front heroes", 1, true), "strongest front hero fell: other advice")
	key, text = LossReason.pick({ stats = stats, bigHit = hit, firstFall = fall, strongest = "Pyre" })
	assert(key == "frontLine" and string.find(text, "Level up your front heroes", 1, true), "a weaker front hero fell: level the front")
	fall.enemiesDown = 1
	-- Under-powered and nothing specific: the general hint after it
	key, text, under = LossReason.pick({ stats = stats, firstFall = fall, power = 500, recommended = 1000 })
	assert(key == "general" and under and text == LossReason.UNDER .. " " .. LossReason.GENERAL, "under-powered plus the general hint")
	key, text, under = LossReason.pick({})
	assert(key == "general" and not under and text == LossReason.GENERAL, "nothing else fits")
end


-- The results screen's fight tally: Codex combos of the player's team, the biggest hit, the first hero lost
do
	local FightTally = require(Shared.Combat.FightTally)
	local units = {
		{ id = "P1", name = "Stoker", side = "P", row = "Front", maxHp = 1000 },
		{ id = "P2", name = "Herbalist", side = "P", row = "Back", maxHp = 800 },
		{ id = "E1", name = "Brute", side = "E", row = "Front", maxHp = 900 },
	}
	FightTally.track({ type = "start", state = { round = 1, units = units } })
	FightTally.track({ type = "turn", state = { round = 1, units = units }, events = {
		{ type = "codex", combo = "Kindling", source = "P1" },
		{ type = "codex", combo = "Kindling", source = "P1" },
		{ type = "codex", combo = "Shatter", source = "P2" },
		{ type = "codex", combo = "Kindling", source = "E1" }, -- the enemy's never count
		{ type = "damage", source = "E1", target = "P1", amount = 300 },
		{ type = "damage", source = "E1", target = "P1", amount = 700 },
		{ type = "defeat", target = "P1" },
	} })
	local tally = FightTally.get()
	assert(FightTally.comboText(tally.combos) == "Kindling x2, Shatter x1", "combos, most first")
	assert(tally.bigHit and tally.bigHit.amount == 700 and tally.bigHit.by == "Brute", "the biggest hit on the team")
	assert(tally.firstFall and tally.firstFall.name == "Stoker" and tally.firstFall.by == "Brute" and tally.firstFall.enemiesDown == 0, "the first hero lost")
	FightTally.track({ type = "start", state = { round = 1, units = units } })
	assert(FightTally.comboText(FightTally.get().combos) == nil, "a new fight starts a new tally")
end

-- Duo signals: one every 2 seconds and at most 5 in any 20, and only the six presets
do
	local Social = require(Shared.Social.Social)
	assert(#Social.Signals == 6)
	for _, signal in Social.Signals do
		assert(Social.signal(signal.id) == signal.text)
	end
	assert(Social.signal("gg") == nil and Social.signal(nil) == nil and Social.signal({}) == nil, "not a signal")
	local times, passed = {}, {}
	for now = 0, 40 do
		if Social.signalReady(times, now) then
			table.insert(times, now)
			table.insert(passed, now)
		end
	end
	assert(table.concat(passed, " ") == "0 2 4 6 8 20 22 24 26 28 40", table.concat(passed, " "))
	assert(#times <= 5, "old sends are forgotten")
end

-- Focus target: a tapped enemy is preferred among the ones the hero could already hit
do
	local function fight(duo: boolean?)
		local b = BattleEngine.new({ Front = { "Guard", "Acrobat" }, Back = { "Sniper" } }, { Front = { "Grunt", "Grunt" }, Back = { "Slinger", "Slinger" } }, {
			tieFirst = "P", partnerTeam = if duo then { Front = { "Guard" }, Back = {} } else nil,
		})
		local found = {}
		for _, u in b.units do
			local key = if u.side == "E" then u.row .. u.slot else u.def.id .. u.owner
			found[key] = u
		end
		return b, found
	end

	local b, u = fight()
	assert(b:pickTarget("E", u.Guard1) == u.Front1, "no focus: the first enemy of the front row")
	assert(b:setFocus(1, u.Front2.id) and b:pickTarget("E", u.Guard1) == u.Front2, "the tapped enemy is hit instead")
	b.current = u.Guard1
	local hitId
	for _, e in b:resolveAction(0) do
		hitId = hitId or (if e.type == "attack" then e.target else nil)
	end
	assert(hitId == u.Front2.id, "a real attack goes there")
	assert(b:pickTarget("P", u.Front1) == u.Guard1, "enemies don't use it")
	for _, bad in { u.Guard1.id, "nobody", 5, {}, 0 / 0 } :: { any } do
		assert(not b:setFocus(1, bad), "refused: " .. tostring(bad))
	end
	assert(b.focus[1] == u.Front2.id, "a refused tap keeps the old focus")

	u.Front1.taunt = 2
	assert(b:pickTarget("E", u.Guard1) == u.Front1, "Taunt wins")
	u.Front1.taunt = 0
	u.Back1.hp = 1
	assert(b:pickTarget("E", u.Sniper1) == u.Back1, "a hero that hunts the least health still does")
	assert(b:pickTarget("E", u.Acrobat1) == u.Back1, "a back row attacker ignores a front row focus")

	b:setFocus(1, u.Back2.id)
	assert(b:pickTarget("E", u.Guard1) == u.Front1, "the front row protects a focused back row enemy")
	assert(b:pickTarget("E", u.Acrobat1) == u.Back2, "a back row attacker can reach it")
	u.Front1.alive, u.Front2.alive = false, false
	assert(b:pickTarget("E", u.Guard1) == u.Back2, "the focus counts once the front row is gone")
	u.Back2.trapped = 1
	assert(b:pickTarget("E", u.Guard1) == u.Back1, "not while it is in a snow globe")
	u.Back2.trapped = 0

	b:applyDamage(u.Back2, 1e6, u.Guard1.id, "attack", {})
	assert(not u.Back2.alive and b.focus[1] == nil, "the focus clears when that enemy dies")
	assert(not b:setFocus(1, u.Back2.id), "a fallen enemy can't be focused")
	assert(b:setFocus(1, u.Back1.id) and b:setFocus(1, nil) and b.focus[1] == nil, "nil clears it")

	local lunger = BattleEngine.new({ Front = { "Duelist" }, Back = {} }, { Front = { "Grunt" }, Back = { "Slinger", "Slinger" } }, { heroEvo = { Duelist = "B" }, tieFirst = "P" })
	local duelist, wanted = lunger.units[1], lunger.units[4]
	lunger.current = duelist
	lunger:setFocus(1, wanted.id)
	local slot
	for i, ability in duelist.def.abilities do
		slot = if ability.id == "EvoLunge" then i else slot
	end
	duelist.cooldowns[slot] = 0
	lunger:resolveAction(slot)
	assert(wanted.hp < wanted.maxHp, "Lunge hits the focused back row enemy")

	local d, v = fight(true)
	d:setFocus(2, v.Front2.id)
	assert(d:pickTarget("E", v.Guard1) == v.Front1 and d:pickTarget("E", v.Guard2) == v.Front2, "Duo: only your own heroes follow your focus")
end

print("All rule tests passed")
