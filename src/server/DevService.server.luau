--!strict
-- The server side of the dev panel (DevUI.client.luau): cheats for testing.
-- Every request is checked here, so a player who fakes one gets nothing. Studio only (play tests and
-- Team Test): in the published game nobody can use it, the owner included, because cheated runs would
-- land on the live leaderboards and in the owner's real save (audit, 2026-12-19).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerData = require(script.Parent.PlayerData)
local BetaTesters = require(script.Parent.BetaTesters)
local BetaWipe = require(script.Parent.BetaWipe)
local DataErasureLive = require(script.Parent.DataErasureLive)
local WeeklyBoard = require(script.Parent.WeeklyBoard)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleEngine = require(Shared:WaitForChild("Combat"):WaitForChild("BattleEngine")) :: any
local HeroData = require(Shared.Combat:WaitForChild("HeroData"))
local Progression = Shared:WaitForChild("Progression")
local BossChallenge = require(Progression:WaitForChild("BossChallenge"))
local Campaign = require(Progression:WaitForChild("Campaign"))
local DuoTower = require(Progression:WaitForChild("DuoTower"))
local Config = require(Progression:WaitForChild("Config"))
local Rules = require(Progression:WaitForChild("Rules"))
local Tower = require(Progression:WaitForChild("Tower"))
local WeeklyChallenge = require(Progression:WaitForChild("WeeklyChallenge"))
local Tweaks = require(Shared:WaitForChild("Dev"):WaitForChild("Tweaks"))
local Events = require(Shared:WaitForChild("Events"))

local MAX_MONEY = 1e9
local MAX_PLAYER_LEVEL = 1000
local MAX_FLOOR = 10000

local rng = Random.new()

-- Who may use it --------------------------------------------------------------------

local function allowed(_player: Player): boolean
	return RunService:IsStudio()
end

-- Battles ---------------------------------------------------------------------------

type Cheats = { god: boolean, oneHit: boolean, battle: any?, ending: string? }
local cheats: { [Player]: Cheats } = {}

local function cheatsOf(player: Player): Cheats
	if not cheats[player] then
		cheats[player] = { god = false, oneHit = false }
	end
	return cheats[player]
end

-- Every saved team besides the campaign team: Tower, boss, Duo, weekly and each event's own.
local function modeTeamKeys(): { string }
	local keys = { "towerTeam", "bossTeam", "duoTeam", "weeklyTeam" }
	for _, event in Events.list do
		if not table.find(keys, event.save.team) then
			table.insert(keys, event.save.team)
		end
	end
	return keys
end
local MODE_TEAMS = modeTeamKeys()

-- BattleService hands the saved team itself to the engine, which tells us whose battle it is.
-- The guided first battle uses its own team, so it is never changed.
local function ownerOf(team: any): Player?
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player) :: any
		if not data then
			continue
		end
		if team == data.team then
			return player
		end
		for _, key in MODE_TEAMS do
			if team == data[key] then
				return player
			end
		end
	end
	return nil
end

local newBattle = BattleEngine.new
BattleEngine.new = function(team: any, enemies: any, opts: any): any
	local battle = newBattle(team, enemies, opts)
	local player = ownerOf(team)
	if not player or not allowed(player) then
		return battle
	end
	local cheat = cheatsOf(player)
	cheat.battle = battle
	cheat.ending = nil

	battle.applyDamage = function(self: any, target: any, amount: number, sourceId: string, kind: string, events: any)
		local source = self.byId[sourceId]
		if cheat.god and target.side == "P" then
			amount = 0
		elseif cheat.oneHit and target.side == "E" and source and source.side == "P" then
			amount = target.hp + target.shield
		end
		return BattleEngine.applyDamage(self, target, amount, sourceId, kind, events)
	end
	battle.endTurn = function(self: any): string?
		local ending = cheat.ending
		if cheat.battle == self and (ending == "win" or ending == "lose") then
			self.result = ending
			return ending
		end
		local result = BattleEngine.endTurn(self)
		-- "finish" plays the rest of the fight at once, with the real rules, on auto.
		while cheat.battle == self and ending == "finish" and not result do
			local _, canAct = self:startTurn()
			if canAct then
				self:resolveAction(nil)
			end
			result = BattleEngine.endTurn(self)
		end
		return result
	end
	return battle
end

-- Helpers ---------------------------------------------------------------------------

-- A whole number inside the range, or nil when the client sent something else.
local function whole(value: any, min: number, max: number): number?
	if typeof(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(math.round(value), min, max)
end

-- Gives one copy of a hero, the way a summon does.
local function grant(data: PlayerData.Data, id: string): { [string]: any }
	local isNew, spare = Rules.grantHero(data.heroes, id, data)
	return { id = id, rarity = HeroData[id].rarity, new = isNew, spare = if spare > 0 then spare else nil }
end

-- Keeps the saved teams legal after heroes or team slots were taken away.
local function fixTeams(data: PlayerData.Data)
	local slots = Config.teamSlots(Rules.playerLevel(data.xp))
	if not Rules.validTeam(data.team, data.heroes, slots) then
		data.team = Rules.autoFill(data.heroes, slots)
	end
	for _, key in MODE_TEAMS do
		if not Rules.validTeam((data :: any)[key], data.heroes, slots) then
			(data :: any)[key] = { Front = {}, Back = {} } -- empty means "same as the campaign team"
		end
	end
end

local function setPlayerLevel(data: PlayerData.Data, level: number)
	data.xp = Rules.xpForLevel(level)
	fixTeams(data)
end

-- stage = the highest open stage. One past the last means the whole campaign is cleared.
local function setStage(data: PlayerData.Data, stage: number)
	data.stage = math.min(stage, #Campaign)
	data.campaignDone = stage > #Campaign
	data.tutorialDone = true
end

-- Actions ---------------------------------------------------------------------------

local actions: { [string]: (Player, PlayerData.Data, any) -> (boolean, any) } = {}

actions.hello = function(player)
	local cheat = cheatsOf(player)
	return true, {
		studio = RunService:IsStudio(),
		god = cheat.god,
		oneHit = cheat.oneHit,
		tweaks = Tweaks.changed(),
	}
end

-- Pays for a normal summon, so the panel can use the real one with its real odds and guarantees.
actions.summonGems = function(_player, data, count)
	if count ~= 1 and count ~= 10 then
		return false, "Bad summon"
	end
	data.gems += if count == 10 then Config.SummonTenCost else Config.SummonCost
	return true, nil
end

actions.summonRarity = function(_player, data, arg)
	if typeof(arg) ~= "table" or (arg.count ~= 1 and arg.count ~= 10) then
		return false, "Bad summon"
	end
	local pool = {}
	for id, def in HeroData do
		if def.rarity == arg.rarity then
			table.insert(pool, id)
		end
	end
	if #pool == 0 then
		return false, "Unknown rarity"
	end
	local results = {}
	for _ = 1, arg.count do
		table.insert(results, grant(data, pool[rng:NextInteger(1, #pool)]))
	end
	return true, results
end

actions.summonHero = function(_player, data, arg)
	if typeof(arg) ~= "table" or typeof(arg.id) ~= "string" or not HeroData[arg.id] or (arg.count ~= 1 and arg.count ~= 10) then
		return false, "Unknown hero"
	end
	local results = {}
	for _ = 1, arg.count do
		table.insert(results, grant(data, arg.id))
	end
	return true, results
end

-- rarity = the guarantee that comes due on the next summon, or nil to start all of them over.
actions.pity = function(_player, data, rarity)
	if rarity ~= nil and not (typeof(rarity) == "string" and Config.Pity[rarity]) then
		return false, "Unknown rarity"
	end
	data.pity = { Epic = 0, Legendary = 0, Mythic = 0 }
	if rarity then
		(data.pity :: any)[rarity] = Config.Pity[rarity] - 1
	end
	return true, nil
end

actions.giveHero = function(_player, data, id)
	if typeof(id) ~= "string" or not HeroData[id] then
		return false, "Unknown hero"
	end
	return true, grant(data, id)
end

actions.giveAll = function(_player, data)
	for id in HeroData do
		if not data.heroes[id] then
			data.heroes[id] = Rules.newHero()
		end
	end
	return true, nil
end

actions.removeHero = function(_player, data, id)
	if typeof(id) ~= "string" or not data.heroes[id] then
		return false, "You don't own that hero"
	end
	if next(data.heroes, next(data.heroes)) == nil then
		return false, "You need at least one hero"
	end
	data.heroes[id] = nil
	fixTeams(data)
	return true, nil
end

-- arg = { id = hero id or "all", level = number?, stars = number?, dupes = number? }
actions.setHero = function(_player, data, arg)
	if typeof(arg) ~= "table" then
		return false, "Bad request"
	end
	local targets = {}
	if arg.id == "all" then
		for _, hero in data.heroes do
			table.insert(targets, hero)
		end
	elseif typeof(arg.id) == "string" and data.heroes[arg.id] then
		table.insert(targets, data.heroes[arg.id])
	else
		return false, "You don't own that hero"
	end
	local level = whole(arg.level, 1, Config.MaxLevel)
	local stars = whole(arg.stars, 1, Config.MaxStars)
	local dupes = whole(arg.dupes, 0, 1000)
	if not level and not stars and not dupes then
		return false, "Type a number first"
	end
	for _, hero in targets do
		if level then
			hero.level = level
			hero.goldSpent = 0 -- free levels give nothing back on a reset
			hero.coresSpent = 0
		end
		hero.stars = stars or hero.stars
		hero.dupes = dupes or hero.dupes
	end
	return true, nil
end

local MONEY = { gold = MAX_MONEY, gems = MAX_MONEY, cores = MAX_MONEY, shards = BossChallenge.SHARDS_NEEDED - 1 }
actions.money = function(_player, data, arg)
	if typeof(arg) ~= "table" or typeof(arg.key) ~= "string" or not MONEY[arg.key] then
		return false, "Unknown currency"
	end
	local amount = whole(arg.amount, -MAX_MONEY, MAX_MONEY)
	if not amount then
		return false, "Type a number first"
	end
	local now = if arg.add == true then (data :: any)[arg.key] else 0
	;(data :: any)[arg.key] = math.clamp(now + amount, 0, MONEY[arg.key])
	return true, nil
end

actions.playerLevel = function(_player, data, value)
	local level = whole(value, 1, MAX_PLAYER_LEVEL)
	if not level then
		return false, "Type a number first"
	end
	setPlayerLevel(data, level)
	return true, nil
end

actions.stage = function(_player, data, value)
	local stage = whole(value, 1, #Campaign + 1)
	if not stage then
		return false, "Type a number first"
	end
	setStage(data, stage)
	return true, nil
end

-- Opens the Tower too, if it is still locked.
actions.towerFloor = function(_player, data, value)
	local floor = whole(value, 1, MAX_FLOOR)
	if not floor then
		return false, "Type a number first"
	end
	if not Tower.unlocked(data.stage, data.campaignDone) then
		setStage(data, Tower.UNLOCK_STAGE + 1)
	end
	data.towerBest = floor - 1
	data.towerSeason.season, data.towerSeason.best = DuoTower.season(os.time()), floor - 1
	return true, nil
end

actions.openBoss = function(_player, data)
	if not BossChallenge.unlocked(data.stage, data.campaignDone) then
		setStage(data, BossChallenge.UNLOCK_STAGE + 1)
	end
	return true, nil
end

-- Moves the last claim back in time, so the rewards screen has something to collect.
actions.away = function(_player, data, value)
	local hours = whole(value, 1, 1000)
	if not hours then
		return false, "Type a number first"
	end
	data.lastOfflineClaim -= hours * 3600
	return true, nil
end

actions.maxAccount = function(player, data)
	actions.giveAll(player, data, nil)
	actions.setHero(player, data, { id = "all", level = Config.MaxLevel, stars = Config.MaxStars })
	data.gold, data.gems, data.cores = 1e6, 1e6, 1e4
	setPlayerLevel(data, math.max(Rules.playerLevel(data.xp), Config.SlotUnlocks[5]))
	setStage(data, #Campaign + 1)
	return true, nil
end

-- Back to a brand new player, the same as the template in PlayerData.
actions.resetSave = function(player, data)
	local battle = cheatsOf(player).battle
	if battle and not battle.result then
		cheatsOf(player).ending = "lose" -- a fight in progress must not pay the new save
	end
	-- Start from a brand new save, so every part resets: the Winter event, weekly challenge, dailies, expeditions,
	-- stage stars, codex, tips and the rest (before, only the lines below were reset and the others carried over).
	-- Kept: sound and battle settings, shop purchases (real receipts and passes) and the save's upkeep version.
	local keep = { settings = true, shop = true, version = true }
	for key in table.clone(data :: any) do
		if not keep[key] then
			(data :: any)[key] = nil
		end
	end
	for key, value in PlayerData.freshSave() do
		if not keep[key] then
			(data :: any)[key] = value
		end
	end
	data.gold = Config.StartingGold
	data.gems = Config.StartingGems
	data.cores, data.xp, data.shards = 0, 0, 0
	data.heroes = {} :: any
	for _, id in Config.StarterHeroes do
		data.heroes[id] = Rules.newHero()
	end
	data.team = { Front = { "Guard" }, Back = { "Herbalist", "Stoker" } }
	for _, key in MODE_TEAMS do
		(data :: any)[key] = { Front = {}, Back = {} }
	end
	data.duoBest = 0
	data.duoSeason = { season = 0, best = 0, partnerId = 0, partnerName = "" }
	data.duoCapsules = { checked = 0, seasons = {} }
	data.stage, data.campaignDone, data.tutorialDone = 1, false, false
	data.towerBest, data.bossWins = 0, 0
	data.towerSeason = { season = 0, best = 0 }
	data.pity = { Epic = 0, Legendary = 0, Mythic = 0 }
	data.firstTenDone = false
	data.lastOfflineClaim = os.time()
	data.afk = { stage = 0, clear = 0, bonus = Config.AfkWelcomeSeconds }
	return true, nil
end

actions.cheat = function(player, _data, arg)
	if typeof(arg) ~= "table" or (arg.name ~= "god" and arg.name ~= "oneHit") then
		return false, "Unknown cheat"
	end
	(cheatsOf(player) :: any)[arg.name] = arg.on == true
	return true, nil
end

actions.endFight = function(player, _data, ending)
	if ending ~= "win" and ending ~= "lose" and ending ~= "finish" then
		return false, "Bad request"
	end
	local cheat = cheatsOf(player)
	if not cheat.battle or cheat.battle.result then
		return false, "Start a fight first (not the tutorial)"
	end
	cheat.ending = ending
	return true, nil
end

actions.tweak = function(_player, _data, arg)
	if not RunService:IsStudio() then
		return false, "Game numbers can only be changed in Studio"
	end
	local value = if typeof(arg) == "table" then Tweaks.set(arg.id, arg.value) else nil
	if not value then
		return false, "Type a number first"
	end
	return true, value
end

actions.resetTweaks = function()
	if not RunService:IsStudio() then
		return false, "Game numbers can only be changed in Studio"
	end
	Tweaks.reset()
	return true, nil
end

-- The private-test wipe (D-165, BetaWipe.luau). A dry run unless arg.dryRun is false; the real run also needs
-- arg.confirm = BetaWipe.CONFIRM, and outside Studio BetaWipe.ALLOW_LIVE. Only with Earl or Gabr's OK.
-- From the client command bar: game.ReplicatedStorage.RiftfallRemotes.DevRequest:InvokeServer("betaWipe", { dryRun = true })
actions.betaWipe = function(player, _data, arg)
	local args = if typeof(arg) == "table" then arg else {}
	local report, why = BetaWipe.run({
		testers = BetaTesters,
		dryRun = args.dryRun ~= false,
		confirm = if typeof(args.confirm) == "string" then args.confirm else nil,
		studio = RunService:IsStudio(),
		owner = allowed(player),
		read = PlayerData.readOffline,
		fresh = PlayerData.freshSave,
		online = function(userId: number): boolean
			return Players:GetPlayerByUserId(userId) ~= nil
		end,
		week = WeeklyChallenge.weekOf(os.time()),
		clearScore = WeeklyBoard.clear,
	})
	if not report then
		return false, why
	end
	print("Beta wipe" .. (if report.dryRun then " (dry run)" else "") .. ":", #report.wiped, "saves, skipped", #report.skipped)
	for _, skip in report.skipped do
		print("  skipped", skip.id, skip.reason)
	end
	return true, report
end

-- Right to erasure: deletes another player's data from every store (DataErasureLive.luau). The player
-- must be offline, so it can't be used on yourself while you play.
actions.eraseUser = function(_player, _data, userId)
	return DataErasureLive.run(userId)
end

-- Requests --------------------------------------------------------------------------

local request = Instance.new("RemoteFunction")
request.Name = "DevRequest"
request.OnServerInvoke = function(player: Player, action: any, arg: any): any
	if not allowed(player) or typeof(action) ~= "string" or not actions[action] then
		return nil
	end
	local data = PlayerData.wait(player)
	if not data then
		return { ok = false, message = "Still loading" }
	end
	local ok, result = actions[action](player, data, arg)
	return { ok = ok, message = if ok then nil else result, result = if ok then result else nil }
end
request.Parent = ReplicatedStorage:WaitForChild("RiftfallRemotes")

Players.PlayerRemoving:Connect(function(player)
	cheats[player] = nil
end)
