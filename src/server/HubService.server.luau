--!strict
-- Hub actions outside battle: summoning, hero growth, team, offline rewards.
-- The client asks; the server checks everything and changes the saved data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerData = require(script.Parent.PlayerData)
local RateLimit = require(script.Parent.RateLimit)
local DailyRewards = require(script.Parent.DailyRewards)
local Analytics = require(script.Parent.Analytics)
local SocialServer = require(script.Parent.SocialServer) -- guild gold bonus
local GoldBoost = require(script.Parent:WaitForChild("Shop"):WaitForChild("GoldBoost")) -- paid gold boosts
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Progression.Config)
local Rules = require(Shared.Progression.Rules)
local SavedTeams = require(Shared.Progression.SavedTeams)
local Featured = require(Shared.Progression.Featured)
local Summoning = require(Shared.Progression.Summoning)
local Tower = require(Shared.Progression.Tower)
local Campaign = require(Shared.Progression.Campaign)
local StageStars = require(Shared.Progression.StageStars)
local Expeditions = require(Shared.Progression.Expeditions)
local EventTower = require(Shared.Progression.EventTower)
local Events = require(Shared.Events)
local DuoTower = require(Shared.Progression.DuoTower)
local HeroData = require(Shared.Combat.HeroData)
local Evolution = require(Shared.Progression.Evolution)

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local hubRequest = Instance.new("RemoteFunction")
hubRequest.Name = "HubRequest"
hubRequest.Parent = remotes

local rng = Random.new()
local allow = RateLimit.new(20, 1)
local allowFill = RateLimit.new(1, 1) -- the search is slow with every hero owned

-- One summon, with pity per rarity (D-032). Returns the hero id and whether it was new.
-- featuredAt = the time that decides the featured heroes; an event banner gives its event instead.
local function summonOne(data: PlayerData.Data, forceAtLeast: string?, featuredAt: number?, event: Events.Event?): (string, string, boolean, number)
	local rarity, fromPity = Summoning.rollRarity(data.pity, rng, forceAtLeast)
	local heroId = if event then EventTower.pickNormal(event, rarity, rng) else Featured.pick(rarity, featuredAt, rng, fromPity)
	local isNew, spare = Rules.grantHero(data.heroes, heroId, data) -- spare: Rift Cores from a spare max-star copy
	return heroId, rarity, isNew, spare
end

local handlers: { [string]: (Player, PlayerData.Data, any) -> (boolean, any) } = {}

-- New heroes step into empty slots of the campaign party (Earl, 2026-12-17).
local function joinParty(data: PlayerData.Data, results: { any })
	local new = {}
	for _, r in results do
		if r.new then
			table.insert(new, r.id)
		end
	end
	Rules.joinTeam(data.team, data.heroes, new, Config.teamSlots(Rules.playerLevel(data.xp)))
end

handlers.get = function()
	return true, nil
end

-- arg = { count = 1 or 10, featured = { [rarity] = heroId } }: the featured heroes the player was shown.
handlers.summon = function(player, data, arg)
	if typeof(arg) ~= "table" or typeof(arg.featured) ~= "table" then
		return false, "Bad summon"
	end
	local count = arg.count
	if count ~= 1 and count ~= 10 then
		return false, "Bad summon"
	end
	local now = os.time() -- one set of featured heroes for the whole 10-summon
	for rarity, id in Featured.current(now) do
		if typeof(arg.featured[rarity]) ~= "string" then
			return false, "Bad summon"
		elseif arg.featured[rarity] ~= id then
			return false, "The featured heroes just changed. Take a look and summon again."
		end
	end
	local cost = if count == 10 then Config.SummonTenCost else Config.SummonCost
	if data.gems < cost then
		return false, "Not enough " .. Config.CurrencyNames.gems
	end
	data.gems -= cost
	Analytics:spent(player, data, "gems", cost, "Shop", "summon" .. count)
	local results = {}
	local bestRank = 0
	for i = 1, count do
		-- D-066: the first 10-summon guarantees at least an Epic on its last pull if none came earlier.
		local force = nil
		if count == 10 and not data.firstTenDone and i == 10 and bestRank < Config.RarityRank[Config.FirstTenGuarantee] then
			force = Config.FirstTenGuarantee
		end
		local heroId, rarity, isNew, spare = summonOne(data, force, now)
		bestRank = math.max(bestRank, Config.RarityRank[rarity])
		table.insert(results, { id = heroId, rarity = rarity, new = isNew, spare = if spare > 0 then spare else nil })
	end
	if count == 10 then
		data.firstTenDone = true
	end
	joinParty(data, results)
	DailyRewards.record(player, "summon", count) -- the "Summon a hero" daily task
	return true, results
end

-- Event banner: event currency only, no pity (Earl, 2026-12-17). Each pull has a small chance at an
-- event hero; otherwise it is a normal summon (which still counts toward normal pity).
handlers.winterSummon = function(player, data, count)
	local event = Events.shown(os.time())
	local cost = EventTower.pullCost(event, count)
	if not cost then
		return false, "Bad summon"
	end
	if not PlayerData.winterOpen(data) then
		return false, "This event isn't running now"
	end
	local save = PlayerData.eventSave(data, event)
	if save.bells < cost then
		return false, "Not enough " .. event.currency.name
	end
	save.bells -= cost
	local results: { any } = {}
	for _ = 1, count do
		local eventId = EventTower.roll(event, rng)
		if eventId then
			local isNew, spare = Rules.grantHero(data.heroes, eventId, data)
			table.insert(results, { id = eventId, rarity = HeroData[eventId].rarity, new = isNew, event = true, spare = if spare > 0 then spare else nil })
		else
			local heroId, rarity, isNew, spare = summonOne(data, nil, nil, event)
			table.insert(results, { id = heroId, rarity = rarity, new = isNew, spare = if spare > 0 then spare else nil })
		end
	end
	joinParty(data, results)
	DailyRewards.record(player, "summon", count) -- the "Summon a hero" daily task
	return true, results
end

handlers.levelUp = function(player, data, heroId)
	local hero = typeof(heroId) == "string" and data.heroes[heroId]
	if not hero then
		return false, "Unknown hero"
	end
	local gold, cores = Rules.levelCost(hero)
	if not gold then
		return false, "Already max level"
	end
	if data.gold < gold then
		return false, "Not enough " .. Config.CurrencyNames.gold
	end
	if data.cores < cores then
		return false, string.format("Needs %d %s (from harder stages)", cores, Config.CurrencyNames.cores)
	end
	data.gold -= gold
	Analytics:spent(player, data, "gold", gold, "Gameplay", "levelUp")
	data.cores -= cores
	hero.goldSpent += gold
	hero.coresSpent += cores
	hero.level += 1
	DailyRewards.record(player, "levelUp")
	return true, nil
end

handlers.starUp = function(player, data, heroId)
	-- "Star up all" on the Units screen: arg = { all = true }. The server redoes every check itself.
	if typeof(heroId) == "table" and heroId.all == true then
		local steps, copies, gold = Rules.starUpAll(data.heroes, data.gold)
		if #steps == 0 then
			return false, "No hero can star up right now"
		end
		data.gold -= gold -- D-037: duplicates and star gold are never refunded
		Analytics:spent(player, data, "gold", gold, "Gameplay", "starUpAll")
		return true, { steps = steps, copies = copies, gold = gold }
	end
	local hero = typeof(heroId) == "string" and data.heroes[heroId]
	if not hero then
		return false, "Unknown hero"
	end
	local problem = Rules.starProblem(hero, data.gold)
	if problem then
		return false, problem
	end
	hero.dupes -= Rules.starCost(hero) :: number -- D-037: duplicates are never refunded
	data.gold -= Rules.starGoldCost(hero) :: number -- star gold is never refunded either (resets give back level costs only)
	Analytics:spent(player, data, "gold", Rules.starGoldCost(hero), "Gameplay", "starUp") -- before stars go up, so the same cost
	hero.stars += 1
	return true, nil
end

-- Buy one copy of an owned hero with Rift Cores; it works like a summoned duplicate.
handlers.buyCopy = function(_player, data, heroId)
	if typeof(heroId) ~= "string" then
		return false, "Unknown hero"
	end
	local problem = Rules.copyProblem(data.heroes, heroId, data.cores)
	if problem then
		return false, problem
	end
	data.cores -= (Rules.copyCost(heroId) :: number)
	Rules.grantHero(data.heroes, heroId, data)
	return true, nil
end

-- Hero evolution: the first pick pays duplicates and Rift Cores; swapping options later is free.
-- arg = { id = hero id, path = option key, for example "Tough" }
handlers.evolve = function(_player, data, arg)
	local heroId = typeof(arg) == "table" and arg.id or nil
	local hero = typeof(heroId) == "string" and data.heroes[heroId]
	if not hero then
		return false, "Unknown hero"
	end
	local key = arg.path
	local problem = Evolution.problem(heroId, hero, key, data.cores)
	if problem then
		return false, problem
	end
	if not hero.evo then
		local dupes, cores = Evolution.cost(heroId)
		hero.dupes -= dupes -- D-037: duplicates are never refunded
		data.cores -= cores
	end
	hero.evo = key
	return true, nil
end

-- D-035: reset levels and get part of the cost back.
handlers.reset = function(player, data, heroId)
	local hero = typeof(heroId) == "string" and data.heroes[heroId]
	if not hero or hero.level <= 1 then
		return false, "Nothing to reset"
	end
	local gold, cores = Rules.refund(hero)
	data.gold += gold
	Analytics:earned(player, data, "gold", gold, "Gameplay", "levelReset")
	data.cores += cores
	hero.level = 1
	hero.goldSpent = 0
	hero.coresSpent = 0
	return true, { gold = gold, cores = cores }
end

-- The save key of a mode's own team. "winterTeam" is whichever seasonal event is being shown.
local function teamKey(key: string): string
	return if key == "winterTeam" then Events.shown(os.time()).save.team else key
end

local SET_TEAM: { [string]: string } = { setTeam = "team", setTowerTeam = "towerTeam", setBossTeam = "bossTeam", setDuoTeam = "duoTeam", setWinterTeam = "winterTeam", setWeeklyTeam = "weeklyTeam" }
for action, key in SET_TEAM do
	handlers[action] = function(_player, data, team)
		local slots = Config.teamSlots(Rules.playerLevel(data.xp))
		if not Rules.validTeam(team, data.heroes, slots, true) then
			return false, "That team doesn't fit"
		end
		if key == "towerTeam" then
			-- Some floor rules limit who may fight on the next floor.
			local problem = Tower.saveProblem(Tower.floor(PlayerData.towerSeasonBest(data) + 1), PlayerData.modeTeam(data, key), team)
			if problem then
				return false, problem
			end
		end
		local saved: any = data
		saved[teamKey(key)] = { Front = table.clone(team.Front), Back = table.clone(team.Back) }
		return true, nil
	end
end

-- Rift Pass owners keep three teams per mode and switch between them (Earl, 2026-12-22). arg = { which = a team key, n = 1 to 3 }.
local SWITCHABLE: { [string]: boolean } = {}
for _, key in SET_TEAM do
	SWITCHABLE[key] = true
end
handlers.useTeam = function(player, data, arg)
	if typeof(arg) ~= "table" or typeof(arg.which) ~= "string" or not SWITCHABLE[arg.which] or not SavedTeams.valid(arg.n) then
		return false, "Unknown team"
	end
	local n: number = arg.n
	-- Team 1 is everyone's, so someone without the pass can always get back to it.
	if n ~= 1 and player:GetAttribute("RiftPass") ~= true then
		return false, "Extra saved teams come with the Rift Pass"
	end
	local key = teamKey(arg.which)
	if n == SavedTeams.active(data.savedTeams, key) then
		return true, nil
	end
	local slots = Config.teamSlots(Rules.playerLevel(data.xp))
	local current = PlayerData.modeTeam(data, key)
	local team = SavedTeams.peek(data.savedTeams, key, n, current, function(saved)
		return Rules.validTeam(saved, data.heroes, slots, true)
	end)
	if key == "towerTeam" then
		local problem = Tower.saveProblem(Tower.floor(PlayerData.towerSeasonBest(data) + 1), current, if Rules.teamSize(team) > 0 then team else data.team)
		if problem then
			return false, problem
		end
	end
	local saves: any = data
	SavedTeams.switch(data.savedTeams, key, n, saves[key])
	saves[key] = team
	return true, nil
end

-- Pin a hero to the top of the Units page, or unpin it (Earl, 2026-12-22). arg = { id = hero id, on = boolean }.
handlers.favorite = function(_player, data, arg)
	if typeof(arg) ~= "table" or typeof(arg.id) ~= "string" or typeof(arg.on) ~= "boolean" then
		return false, "Unknown hero"
	end
	local id: string = arg.id
	if not data.heroes[id] then
		return false, "Unknown hero"
	end
	data.favorites[id] = if arg.on then true else nil :: any
	return true, nil
end

handlers.autoFill = function(player, data)
	if not allowFill(player) then
		return false, "Slow down a little"
	end
	data.team = Rules.autoFill(data.heroes, Config.teamSlots(Rules.playerLevel(data.xp)))
	return true, nil
end

local function offlineBonus(player: Player): number
	return GoldBoost.total(player, SocialServer.goldBonus(player))
end
PlayerData.offlineGoldBonus = offlineBonus -- so the amount shown is the amount paid

handlers.claimOffline = function(player, data)
	local pay = PlayerData.afkPay(player, data)
	if pay.minutes < 1 then
		return false, "Nothing to collect yet"
	end
	local gold = math.floor(pay.gold * (1 + offlineBonus(player)))
	data.gold += gold
	Analytics:earned(player, data, "gold", gold, "TimedReward", "offline")
	local joined = Rules.addXp(data, pay.xp)
	data.afk.bonus -= pay.bonusUsed
	data.lastOfflineClaim = os.time()
	DailyRewards.record(player, "collect")
	return true, { gold = gold, xp = pay.xp, minutes = pay.minutes, joined = joined }
end

-- Chapter chests: arg = { chapter = 2, chest = 1 }. Each opens once, after enough stage stars in that chapter.
handlers.claimChest = function(player, data, arg)
	if typeof(arg) ~= "table" or typeof(arg.chapter) ~= "number" or typeof(arg.chest) ~= "number" then
		return false, "Bad chest"
	end
	local chapter, chest = arg.chapter, arg.chest
	local chests = StageStars.CHESTS[chapter]
	local pay = chests and chests[chest]
	if not pay then
		return false, "Bad chest"
	end
	local key = StageStars.chestKey(chapter, chest)
	if data.stageStars.chests[key] then
		return false, "Already opened"
	end
	local need = StageStars.CHEST_STARS[chest]
	if StageStars.inChapter(data.stageStars.stages, chapter, #Campaign) < need then
		return false, string.format("Earn %d stars in this chapter first", need)
	end
	data.stageStars.chests[key] = true
	data.gems += pay.gems
	data.gold += pay.gold
	data.cores += pay.cores
	Analytics:paid(player, data, pay, "Gameplay", "chapterChest")
	return true, { gems = pay.gems, gold = pay.gold, cores = pay.cores }
end

-- Expeditions: send up to 3 heroes on one of today's missions. They can still fight while away.
handlers.expeditionSend = function(player, data, arg)
	if not Expeditions.unlocked(data.stage, data.campaignDone) then
		return false, string.format("Clear stage %s to open Expeditions", Campaign[Expeditions.UNLOCK_STAGE].name)
	end
	local board = PlayerData.expeditionBoard(player, data)
	local index = typeof(arg) == "table" and arg.mission or nil
	local heroes = typeof(arg) == "table" and arg.heroes or nil
	local problem = Expeditions.sendProblem(data.expeditions, board, index, heroes, data.heroes)
	if problem then
		return false, problem
	end
	local mission = board[index]
	local picked = table.clone(heroes)
	table.insert(data.expeditions.sent, index)
	table.insert(data.expeditions.away, {
		mission = mission,
		heroes = picked,
		ends = os.time() + mission.hours * 3600,
		pay = Expeditions.pay(mission, picked, data.team),
	})
	return true, nil
end

handlers.expeditionCollect = function(player, data, slot)
	local away = typeof(slot) == "number" and data.expeditions.away[slot]
	if not away then
		return false, "Nothing to collect"
	elseif os.time() < away.ends then
		return false, "Still away"
	end
	table.remove(data.expeditions.away, slot)
	data.gold += away.pay.gold
	data.gems += away.pay.gems
	data.cores += away.pay.cores
	Analytics:paid(player, data, away.pay, "TimedReward", "expedition")
	return true, away.pay
end

-- Studio only: opens the Tower at any floor with every hero at one level, to test floor rules.
-- From the client command bar: HubRequest:InvokeServer("debugTower", { floor = 60, level = 25, stars = 3 })
-- It also sets the Duo Tower floor (duoFloor, or the same floor).
if RunService:IsStudio() then
	handlers.debugTower = function(_player, data, arg)
		local function bad(value: any, optional: boolean): boolean
			if value == nil then
				return not optional
			end
			return typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge
		end
		if typeof(arg) ~= "table" or bad(arg.floor, false) or bad(arg.level, false) or bad(arg.stars, true) or bad(arg.duoFloor, true) then
			return false, "Needs a floor and a level"
		end
		for id in HeroData do
			local hero = Rules.newHero()
			hero.level = math.clamp(arg.level // 1, 1, Config.MaxLevel)
			hero.stars = math.clamp(arg.stars or 1, 1, Config.MaxStars)
			data.heroes[id] = hero
		end
		data.tutorialDone = true
		data.stage = math.max(data.stage, Tower.UNLOCK_STAGE + 1)
		data.xp = math.max(data.xp, Rules.xpForLevel(Config.SlotUnlocks[5]))
		data.towerBest = math.max(0, arg.floor // 1 - 1)
		data.towerSeason.season, data.towerSeason.best = DuoTower.season(os.time()), data.towerBest
		data.duoBest = math.max(0, (arg.duoFloor or arg.floor) // 1 - 1)
		data.duoSeason.season, data.duoSeason.best = DuoTower.season(os.time()), data.duoBest
		return true, nil
	end
	-- Brings every expedition home now: HubRequest:InvokeServer("debugExpeditions")
	-- With { newDay = true } it also gives a fresh board.
	handlers.debugExpeditions = function(_player, data, arg)
		for _, away in data.expeditions.away do
			away.ends = os.time()
		end
		if typeof(arg) == "table" and arg.newDay then
			data.expeditions.sent = {}
		end
		return true, nil
	end
end

hubRequest.OnServerInvoke = function(player: Player, action: any, arg: any)
	if typeof(action) ~= "string" or not handlers[action] then
		return { ok = false, message = "Unknown request" }
	end
	if not allow(player) then
		return { ok = false, message = "Slow down a little" }
	end
	local data = PlayerData.wait(player)
	if not data then
		return { ok = false, message = "Still loading" }
	end
	local ok, result = handlers[action](player, data, arg)
	return {
		ok = ok,
		message = if ok then nil else result,
		result = if ok then result else nil,
		view = PlayerData.view(player),
	}
end
