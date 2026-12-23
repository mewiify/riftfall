-- Day-by-day economy: how many days a typical player needs to clear each chapter and the whole campaign,
-- played the way people play: a few short sessions a day, offline rewards in between, daily tasks, the
-- login calendar and summons. It uses the real reward tables and the real fight code, and changes nothing.
-- It is a report, not a pass/fail test: the only checks are that the simulation finishes and its days make
-- sense. The median days are metrics, so a balance change that moves them shows up as a WARN.
--
-- MODEL OF A TYPICAL PLAYER (assumptions; change them here, never in game code):
--   * 3 sessions a day of 20 minutes, 8, 13 and 19 hours after the 05:00 UTC daily reset (08:00, 13:00 and
--     19:00 US Eastern in winter, where the reset is midnight). Every day, no days missed.
--   * Fights run on Auto at 2x speed (the fastest free speed). A fight's length is counted the way
--     BattleService counts it; each fight also costs MENU_SECONDS of menus and results screens.
--   * Offline (AFK) rewards are collected at the start of every session with the real Afk rules: capped at
--     12 hours, the timer runs between sessions and in menus but not in fights, and a new player has the
--     welcome bonus. So the overnight gap (about 12 h 40 min) hits the cap.
--   * Each session: collect offline rewards, daily tasks and the login calendar, spend, then push the next
--     campaign stage until a loss. After a loss the player replays their best cleared stage (gold, XP, cores
--     and the replay gems) and tries the wall again whenever the team's power went up, until time is up.
--     Rewards are collected and spent after every fight.
--   * Spending: every 1,000 gems become a ten-pull on the featured banner, rolled as HubService rolls it
--     (odds, pity, first ten-pull guarantee, Featured.pick at the session's time). Then Sim.upgrade (the
--     nightly careers' rules) spends gold: star-ups when they are worth it, the Auto team (Rules.autoFill)
--     and levels on the lowest team hero. Rift Cores only go to levels: no copies bought, no evolutions.
--   * Daily tasks (3 a day, no swaps) and the calendar use Dailies. Wins, combos, level-ups and offline
--     collects count as the server counts them. A Tower or Boss Challenge task is done with one fight of
--     SIDE_FIGHT_SECONDS whose rewards are not counted.
--   * Stage stars and chapter chests (StageStars) are collected as soon as they are earned.
--   * Not counted: Tower, Duo Tower, Boss Challenge and weekly challenge rewards, Expeditions, the season
--     track, codes, events, gold boosts, friends' bonuses and anything paid.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local BattleStats = require(Shared.Combat.BattleStats)
local Afk = require(Shared.Progression.Afk)
local BossChallenge = require(Shared.Progression.BossChallenge)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Dailies = require(Shared.Progression.Dailies)
local Evolution = require(Shared.Progression.Evolution)
local Featured = require(Shared.Progression.Featured)
local HeroData = require(Shared.Combat.HeroData)
local Rules = require(Shared.Progression.Rules)
local StageStars = require(Shared.Progression.StageStars)
local Tower = require(Shared.Progression.Tower)

local SESSION_TIMES = { 8 * 3600, 13 * 3600, 19 * 3600 } -- seconds after the daily reset
local SESSION_SECONDS = 20 * 60
local SPEED = 2
local MENU_SECONDS = 10
local SIDE_FIGHT_SECONDS = 90
-- The same delays as BattleService.server.luau: a fight's length in seconds at normal speed.
local BATTLE_START_DELAY, TURN_START_DELAY, ACTION_DELAY = 0.8, 0.45, 0.9
-- Day 1 starts at the daily reset of 2026-01-01 (any fixed day works; it only moves the featured heroes).
local START = 20454 * 86400 + Dailies.RESET_HOUR_UTC * 3600
local CHAPTERS = #Campaign // StageStars.PER_CHAPTER
local RANK = Config.RarityRank

local function highest(p): number
	return if p.done then #Campaign else p.stage - 1
end

local function openModes(p): { [string]: boolean }
	return { tower = Tower.unlocked(p.stage, p.done), boss = BossChallenge.unlocked(p.stage, p.done) }
end

-- Summoning, as HubService does it.
local function rollRarity(rng): string
	local roll, total = rng:NextNumber(0, 100), 0
	for _, entry in Config.RarityOdds do
		total += entry.chance
		if roll < total then
			return entry.rarity
		end
	end
	return Config.RarityOdds[1].rarity
end
local function atLeast(rarity: string, minimum: string): string
	return if RANK[rarity] >= RANK[minimum] then rarity else minimum
end
local function summonOne(p, force: string?, now: number): number
	local rarity = rollRarity(p.rng)
	if force then
		rarity = atLeast(rarity, force)
	end
	local due = nil
	if p.pity.Mythic + 1 >= Config.Pity.Mythic then
		due = "Mythic"
	elseif p.pity.Legendary + 1 >= Config.Pity.Legendary then
		due = "Legendary"
	elseif p.pity.Epic + 1 >= Config.Pity.Epic then
		due = "Epic"
	end
	if due then
		rarity = atLeast(rarity, due)
	end
	local rank = RANK[rarity]
	for _, r in { "Epic", "Legendary", "Mythic" } do
		p.pity[r] = if rank >= RANK[r] then 0 else p.pity[r] + 1
	end
	local id = Featured.pick(rarity, now, p.rng, rarity == due)
	local new, spare = Rules.grantHero(p.heroes, id, p)
	p.coreFrom.spares += spare
	if not new then
		p.summonCopies += 1
		p.copiesOf[id] = (p.copiesOf[id] or 0) + 1
	end
	return rank
end
local function tenPull(p, now: number)
	p.gems -= Config.SummonTenCost
	local best = 0
	for i = 1, 10 do
		local force = if not p.firstTenDone and i == 10 and best < RANK[Config.FirstTenGuarantee] then Config.FirstTenGuarantee else nil
		best = math.max(best, summonOne(p, force, now))
	end
	p.firstTenDone = true
	p.pulls += 10
end

-- Ten-pulls with every 1,000 gems, then gold the way the nightly careers spend it.
local function spend(Sim, p, now: number)
	while p.gems >= Config.SummonTenCost do
		tenPull(p, now)
	end
	local before = 0
	for _, h in p.heroes do
		before += h.level
	end
	Sim.upgrade(p)
	local after = 0
	for _, h in p.heroes do
		after += h.level
	end
	if after > before then
		Dailies.record(p.dailies, "levelUp", after - before)
	end
end

local function collectDailies(p, day: number)
	for i in p.dailies.tasks do
		local gems = Dailies.claimTask(p.dailies, i)
		if gems then
			p.gems += gems
			p.income.tasks += gems
		end
	end
	local reward = Dailies.claimCalendar(p.dailies, day)
	if reward then
		p.gems += reward.gems
		p.cores += reward.cores
		p.coreFrom.dailies += reward.cores
		p.income.calendar += reward.gems
	end
	local bonus = Dailies.claimBonus(p.dailies)
	if bonus then
		p.gold += bonus.gold or 0
		p.cores += bonus.cores
		p.coreFrom.dailies += bonus.cores
	end
end

-- One campaign fight on Auto, as BattleService runs it. Returns won, rounds, heroes lost, seconds at
-- normal speed, combos landed by the player's heroes.
local function fight(p, index: number)
	local stage = Campaign[index]
	local mult = {}
	for id, h in p.heroes do
		mult[id] = Rules.multiplier(h)
	end
	local b = BattleEngine.new(p.team, stage.enemies, {
		heroMult = mult,
		heroEvo = Evolution.choices(p.heroes),
		enemyScale = stage.scale,
		enemyHpScale = stage.hpScale,
		tieFirst = if p.ties:NextInteger(1, 2) == 1 then "P" else "E",
	})
	local stats = BattleStats.new(b)
	local length = BATTLE_START_DELAY
	while true do
		local events, can = b:startTurn()
		stats:record(events)
		length += TURN_START_DELAY
		if can then
			stats:record(b:resolveAction(nil))
			length += ACTION_DELAY
		end
		local result = b:endTurn()
		if result then
			local lost, combos = 0, 0
			for _, u in b.units do
				lost += if u.side == "P" and not u.alive then 1 else 0
			end
			for _, row in stats:summary() do
				combos += if row.side == "P" then row.combos else 0
			end
			return result == "win", b.round, lost, length, combos
		end
	end
end

-- A campaign win, paid as BattleService pays it (no gold boosts), with stage stars and chapter chests.
local function won(p, index: number, rounds: number, lost: number, length: number, day: number)
	local stage = Campaign[index]
	local r = stage.rewards
	local firstClear = index == p.stage and not p.done
	local gems = if firstClear then r.gems else Config.ReplayGems
	p.gold += r.gold + (if firstClear then r.firstGold or 0 else 0)
	p.cores += r.cores
	p.coreFrom[if firstClear then "firstClears" else "replays"] += r.cores
	p.xp += r.xp
	p.gems += gems
	if firstClear then
		p.income.firstClears += gems
		p.cleared[index] = day
		if p.stage < #Campaign then
			p.stage += 1
		else
			p.done = true
		end
	else
		p.income.replays += gems
	end
	Afk.record(p.afk, highest(p), index, length)
	local key = StageStars.key(index)
	p.stars[key] = math.max(p.stars[key] or 0, StageStars.earned(lost, rounds, stage.roundLimit))
	local chapter = StageStars.chapterOf(index)
	local have = StageStars.inChapter(p.stars, chapter, #Campaign)
	for chest, need in StageStars.CHEST_STARS do
		local chestKey = StageStars.chestKey(chapter, chest)
		if have >= need and not p.chests[chestKey] then
			p.chests[chestKey] = true
			local c = StageStars.CHESTS[chapter][chest]
			p.gems += c.gems
			p.gold += c.gold
			p.cores += c.cores
			p.coreFrom.chests += c.cores
			p.income.chests += c.gems
		end
	end
end

-- One session of SESSION_SECONDS that starts at `now`.
local function session(Sim, p, now: number)
	local resetDay = Dailies.dayNumber(now) -- the game's day number, for daily tasks and the calendar
	Dailies.refresh(p.dailies, resetDay, p.seed, openModes(p))
	local used = 0
	local function pass(fightSeconds: number, menuSeconds: number)
		used += fightSeconds + menuSeconds
		now += fightSeconds + menuSeconds
		p.fightSince += fightSeconds -- the AFK timer pauses in fights
	end

	-- Offline rewards (HubService claimOffline: at least a minute, then the timer restarts).
	local pay = Afk.pay(p.afk, highest(p), now - p.lastClaim - p.fightSince)
	if pay.minutes >= 1 then
		p.gold += pay.gold
		p.xp += pay.xp
		p.afk.bonus -= pay.bonusUsed
		p.lastClaim, p.fightSince = now, 0
		p.income.afkGold += pay.gold
		Dailies.record(p.dailies, "collect")
	end
	-- A Tower or Boss Challenge task: one fight there.
	for _, task in p.dailies.tasks do
		local def = Dailies.byId[task.id]
		if def and def.needs and not Dailies.isDone(task) and openModes(p)[def.needs] then
			pass(SIDE_FIGHT_SECONDS, MENU_SECONDS)
			Dailies.record(p.dailies, def.stat, 1)
		end
	end
	collectDailies(p, resetDay)
	spend(Sim, p, now)

	local wall: number? = nil -- team power when the next stage last beat us this session
	local farm = highest(p)
	while used < SESSION_SECONDS do
		local power = Rules.teamPower(p.team, p.heroes)
		local index = if p.done then farm elseif wall == nil or power > wall then p.stage else farm
		if index < 1 then
			break -- nothing cleared yet to replay
		end
		local win, rounds, lost, length, combos = fight(p, index)
		pass(length / SPEED, MENU_SECONDS)
		p.fights += 1
		if win then
			local wasNext = index == p.stage
			won(p, index, rounds, lost, length, p.day)
			Dailies.record(p.dailies, "win", 1)
			if wasNext then
				wall, farm = nil, highest(p)
			end
		elseif index == p.stage then
			wall = power
		else
			farm -= 1 -- a replay was lost: replay an easier stage
		end
		if combos > 0 then
			Dailies.record(p.dailies, "combo", combos)
		end
		collectDailies(p, resetDay)
		spend(Sim, p, now)
	end
end

-- Where copies come from in the first COPY_DAYS days, or until the campaign is cleared if that is sooner (the
-- player stops there) (Gabr 2026-12-20): duplicates from summons, and the Rift Cores earned (unspent plus what levels took), which could buy copies at Config.CoreCopyCost instead.
local COPY_DAYS = 14
local function copySnapshot(p)
	local spent = 0
	for _, h in p.heroes do
		for level = 1, h.level - 1 do
			spent += Config.CoreLevels[level] or 0
		end
	end
	local owned = 0
	for _ in p.heroes do
		owned += 1
	end
	-- The copies that matter are for the heroes the player fights with: from summons, and what the Rift Cores
	-- earned would buy for them (each team hero's CoreCopyCost, in turn).
	local team, teamSummons, cost = {}, 0, 0
	for _, row in { p.team.Front, p.team.Back } do
		for _, id in row do
			table.insert(team, id)
			teamSummons += p.copiesOf[id] or 0
			cost += Config.CoreCopyCost[HeroData[id].rarity] or 0
		end
	end
	local earned = p.cores + spent
	local teamCores = if cost > 0 then earned / cost * #team else 0
	return { coreFrom = table.clone(p.coreFrom), summons = p.summonCopies, teamSummons = teamSummons, teamCores = teamCores, cores = earned, levelCores = spent, owned = owned, bossDay = p.cleared[BossChallenge.UNLOCK_STAGE] or 0, day = p.day }
end

-- One player from their first session to the campaign's end or maxDays.
local function career(Sim, seed: number, maxDays: number)
	local p = {
		seed = seed, rng = Random.new(seed), ties = Random.new(seed + 1000003),
		heroes = {}, gems = Config.StartingGems, gold = Config.StartingGold, xp = 0, cores = 0,
		pity = { Epic = 0, Legendary = 0, Mythic = 0 }, pulls = 0, firstTen = true, maxTen = 0, -- Sim.upgrade never summons
		firstTenDone = false, stage = 1, done = false, day = 0, fights = 0, summonCopies = 0, copiesOf = {}, coreFrom = { firstClears = 0, replays = 0, dailies = 0, chests = 0, spares = 0 },
		afk = { stage = 0, clear = 0, bonus = Config.AfkWelcomeSeconds }, lastClaim = START + SESSION_TIMES[1], fightSince = 0,
		dailies = Dailies.new(), stars = {}, chests = {}, cleared = {},
		income = { tasks = 0, calendar = 0, firstClears = 0, replays = 0, chests = 0, afkGold = 0 },
	} :: any
	for _, id in Config.StarterHeroes do
		p.heroes[id] = Rules.newHero()
	end
	for day = 1, maxDays do
		p.day = day
		-- A steady player keeps logging in to day COPY_DAYS after the campaign, replaying its last stage.
		for _, offset in SESSION_TIMES do
			if not p.done or day <= COPY_DAYS then
				session(Sim, p, START + (day - 1) * 86400 + offset)
			end
		end
		if day == COPY_DAYS then
			p.copies = copySnapshot(p)
		end
		if p.done and day >= COPY_DAYS then
			break
		end
	end
	local cleared = {}
	for i = 1, #Campaign do
		cleared[i] = p.cleared[i] or 0 -- 0 = not cleared within maxDays
	end
	return {
		cleared = cleared, days = p.day, pulls = p.pulls, fights = p.fights,
		tasks = p.income.tasks, calendar = p.income.calendar, firstClears = p.income.firstClears,
		replays = p.income.replays, chests = p.income.chests, afkGold = p.income.afkGold,
		copies = p.copies or copySnapshot(p),
	}
end

local function median(list: { number }): number?
	if #list == 0 then
		return nil
	end
	local sorted = table.clone(list)
	table.sort(sorted)
	return sorted[(#sorted + 1) // 2]
end

return {
	-- One worker's players: job = { seeds, maxDays }.
	worker = function(job, t)
		local Sim = t.load("tests/lune/Sim.luau")
		local out = {}
		for _, seed in job.seeds do
			table.insert(out, career(Sim, seed, job.maxDays))
		end
		return out
	end,

	run = function(t)
		local players, maxDays = t.n(4, 16), t.n(60, 120)
		local jobs = {}
		for w = 1, 4 do
			local seeds = {}
			for s = w, players, 4 do
				table.insert(seeds, s)
			end
			table.insert(jobs, { seeds = seeds, maxDays = maxDays })
		end
		local all = {}
		for _, part in t.parallel("days", jobs, 4) do
			for _, c in part do
				table.insert(all, c)
			end
		end
		t.check(#all == players, "every simulated player finished", string.format("%d of %d", #all, players))

		-- Sanity: clear days are whole days from 1 to maxDays, never earlier than the stage before,
		-- and nothing after the first stage that was not cleared.
		for n, c in all do
			local last, stopped = 1, false
			for i = 1, #Campaign do
				local d = c.cleared[i]
				if d == 0 then
					stopped = true
				else
					t.check(not stopped, "no stage is cleared after one that was not", string.format("player %d, %s", n, Campaign[i].name))
					t.check(d >= 1 and d <= maxDays and d == math.floor(d), "clear days are whole days within the run", string.format("player %d, %s: day %s", n, Campaign[i].name, tostring(d)))
					t.check(d >= last, "clear days never go back", string.format("player %d, %s: day %d after day %d", n, Campaign[i].name, d, last))
					last = d
				end
			end
		end

		local rows = { "| Chapter | Median day cleared | Fastest | Slowest | Players who cleared |", "|---|---|---|---|---|" }
		for chapter = 1, CHAPTERS do
			local boss = chapter * StageStars.PER_CHAPTER
			local days, missing = {}, 0
			for _, c in all do
				if c.cleared[boss] > 0 then
					table.insert(days, c.cleared[boss])
				else
					missing += 1
				end
			end
			table.sort(days)
			-- A player who never cleared counts as slower than everyone who did.
			local withMissing = table.clone(days)
			for _ = 1, missing do
				table.insert(withMissing, math.huge)
			end
			local mid = median(withMissing)
			if mid == math.huge then
				mid = nil
			end
			local label = if chapter == CHAPTERS then string.format("%d (whole campaign)", chapter) else tostring(chapter)
			table.insert(rows, string.format("| %s | %s | %s | %s | %d of %d |", label,
				if mid then tostring(mid) else "not by day " .. maxDays,
				if days[1] then tostring(days[1]) else "-",
				if missing > 0 then "not by day " .. maxDays elseif days[#days] then tostring(days[#days]) else "-",
				#days, #all))
			local value = mid or -1
			t.metric("chapter" .. chapter .. ".medianDay", value, math.max(1, math.floor(value * 0.15 + 0.5)),
				string.format("Days: median day a player clears chapter %d%s", chapter, if chapter == CHAPTERS then " (whole campaign)" else ""))
		end

		local function mid(key, sub: string?)
			local list = {}
			for _, c in all do
				table.insert(list, if sub then c.copies[key][sub] else c.copies[key])
			end
			return median(list) or 0
		end
		local from = {}
		for _, k in { "replays", "firstClears", "chests", "dailies", "spares" } do
			table.insert(from, string.format("%s %d", k, mid("coreFrom", k)))
		end
		local cores = mid("cores")
		local buys = {}
		for _, r in { "Common", "Rare", "Epic", "Legendary", "Mythic" } do
			table.insert(buys, string.format("%s %.1f", r, cores / Config.CoreCopyCost[r]))
		end
		t.note(string.format(
			"**Copies in the first %d days** (median player, steady play to day %d: after the campaign, the last stage is replayed): %d copies of your team heroes from summons, %.1f copies of them that the Rift Cores earned would buy. All copies from summons: %d. %d Rift Cores earned (%d went to levels; median by source: %s), "
				.. "enough for this many copies if spent on copies instead: %s. Timekeeper shards: the Clock Boss opens on day %d and "
				.. "each win drops a shard %s%% of the time, so 1 copy per %d wins (the day-by-day player does not farm it). "
				.. "Heroes owned: %d.",
			COPY_DAYS, mid("day"), mid("teamSummons"), mid("teamCores"), mid("summons"), cores, mid("levelCores"), table.concat(from, ", "), table.concat(buys, ", "), mid("bossDay"),
			tostring(BossChallenge.SHARD_CHANCE), math.floor(BossChallenge.SHARDS_NEEDED * 100 / BossChallenge.SHARD_CHANCE + 0.5), mid("owned")))

		local sum = { tasks = 0, calendar = 0, firstClears = 0, replays = 0, chests = 0, afkGold = 0, pulls = 0, days = 0, fights = 0 }
		for _, c in all do
			for k in sum do
				sum[k] += c[k]
			end
		end
		local function per(k)
			return math.floor(sum[k] / #all + 0.5)
		end
		local days = math.max(1, sum.days / #all)
		t.note(string.format(
			"**Day by day**, %d players (fixed seeds), up to %d days: 3 sessions of 20 minutes a day, Auto at 2x, offline rewards "
				.. "capped at 12 hours, daily tasks, login calendar, summons. Assumptions are at the top of `tests/nightly/suites/days.luau`.\n\n%s\n\n"
				.. "Average player over %.1f days played: %d fights, %d summons. Gems from daily tasks %d, login calendar %d, "
				.. "first clears %d, replays %d, chapter chests %d. Gold from offline rewards %d.",
			#all, maxDays, table.concat(rows, "\n"), days, per("fights"), per("pulls"), per("tasks"), per("calendar"),
			per("firstClears"), per("replays"), per("chests"), per("afkGold")))
	end,
}
