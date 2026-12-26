--!strict
-- Loads and saves each player's progress with ProfileStore (D-071).
-- Keys use the player's UserId so data can be found and erased per player.
-- In Studio without API access ProfileStore keeps data in memory only (nothing is saved).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Packages.ProfileStore)
local Progression = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression")
local Config = require(Progression:WaitForChild("Config"))
local Rules = require(Progression:WaitForChild("Rules"))
local SavedTeams = require(Progression:WaitForChild("SavedTeams"))
local Campaign = require(Progression:WaitForChild("Campaign"))
local Tower = require(Progression:WaitForChild("Tower"))
local DuoTower = require(Progression:WaitForChild("DuoTower"))
local Afk = require(Progression:WaitForChild("Afk"))
local BossChallenge = require(Progression:WaitForChild("BossChallenge"))
local Expeditions = require(Progression:WaitForChild("Expeditions"))
local EventTower = require(Progression:WaitForChild("EventTower"))
local Events = require(ReplicatedStorage.Shared:WaitForChild("Events"))
local WeeklyChallenge = require(Progression:WaitForChild("WeeklyChallenge"))
local RunService = game:GetService("RunService")
local HeroData = require(ReplicatedStorage.Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local SaveMigrations = require(script.Parent.SaveMigrations)

local function starterHeroes()
	local heroes = {}
	for _, id in Config.StarterHeroes do
		heroes[id] = Rules.newHero()
	end
	return heroes
end

local TEMPLATE = {
	gold = Config.StartingGold,
	gems = Config.StartingGems,
	cores = 0,
	xp = 0,
	heroes = starterHeroes(),
	-- Gabr OK'd these two entries 2026-12-18 (SaveMigrations). version = upkeep steps this save has had; 0 also for
	-- saves from before it existed. retiredHeroes = heroes whose id is not in the game right now, kept whole.
	version = 0,
	retiredHeroes = {} :: { [string]: any },
	team = { Front = { "Guard" }, Back = { "Herbalist", "Stoker" } },
	stage = 1, -- highest unlocked campaign stage
	campaignDone = false,
	tutorialDone = false, -- won or skipped the guided first battle
	towerBest = 0, -- highest Tower floor ever cleared; Rift Cores are paid only above it
	-- Each Tower season everyone climbs from floor 1 again (Earl, 2026-12-18: 4-week seasons like Duo, progress
	-- resets, gems paid again). best = highest floor cleared in that season.
	towerSeason = { season = 0, best = 0 },
	towerTeam = { Front = {} :: { string }, Back = {} :: { string } }, -- empty means "same as the campaign team"
	bossTeam = { Front = {} :: { string }, Back = {} :: { string } },
	duoBest = 0, -- highest Duo Tower floor cleared (Earl OK'd this save entry 2026-12-17)
	duoTeam = { Front = {} :: { string }, Back = {} :: { string } }, -- own half of a Duo team; empty = campaign team
	-- Duo season mystery capsules (top 50 of a season), unopened until update 1 (Earl OK'd 2026-12-17).
	-- checked = the last finished season already looked at; seasons = the seasons that earned one.
	duoCapsules = { checked = 0, seasons = {} :: { number } },
	-- Each Duo season everyone climbs from floor 1 again (Earl chose this and OK'd the entry, 2026-12-17). best = highest floor
	-- cleared in that season; duoBest above stays the all-time best that gems and cores are paid on.
	-- partnerId/partnerName: the partner this player is locked with for the season (Earl, 2026-12-17:
	-- "lock duos in once they confirm their partner"); 0 = not locked yet.
	duoSeason = { season = 0, best = 0, partnerId = 0, partnerName = "" },
	bossWins = 0,
	shards = 0, -- Timekeeper shards (BossChallenge)
	pity = { Epic = 0, Legendary = 0, Mythic = 0 },
	firstTenDone = false,
	lastOfflineClaim = 0, -- os.time() the AFK timer counts from; 0 means "set on first load"
	afk = { stage = 0, clear = 0, bonus = 0 }, -- Afk.Save
	-- SettingsService (Earl OK'd this save entry 2026-12-17; auto and speed OK'd later the same day)
	settings = { music = 0.5, effects = 0.6, muted = false, auto = false, speed = 1 },
	codes = {} :: { string }, -- codes already redeemed, so each works once (Earl OK'd this save entry 2026-12-17)
	-- Expeditions.Save: day = the board's day, sent = board missions already sent that day,
	-- away = missions out now or done but not collected.
	-- board: the day's missions, made once a day (audit 2026-12-22; nil until the first look of the day)
	expeditions = { day = 0, sent = {} :: { number }, away = {} :: { any }, board = nil :: { any }? },
	-- Winter Tower event (Earl OK'd this save entry 2026-12-17): best = highest floor ever cleared,
	-- bells = the event's bells to spend on the winter banner. Bells are kept when a run is lost.
	winter = { best = 0, bells = 0 },
	winterTeam = { Front = {} :: { string }, Back = {} :: { string } },
	-- Weekly rule challenge: paid = the last finished week whose reward was handed out.
	weekly = { paid = 0 },
	weeklyTeam = { Front = {} :: { string }, Back = {} :: { string } },
	combos = {} :: { [string]: boolean }, -- Codex combos found, by name (Earl OK'd this save entry 2026-12-17)
	-- Stage stars (Earl OK'd this save entry 2026-12-18; old saves start at 0 stars). stages = best stars per
	-- campaign stage, keyed by stage number as text ("12"); chests = chapter chests claimed, "chapter-chest" ("2-1").
	stageStars = { stages = {} :: { [string]: number }, chests = {} :: { [string]: boolean } },
	-- First-time tips already shown, by tip id from Shared/Progression/Tips (TipsService). Old saves start empty.
	-- Earl OK'd this save entry 2026-12-18.
	tips = {} :: { [string]: boolean },
	favorites = {} :: { [string]: boolean }, -- hero ids pinned on the Units page (Earl OK'd this save entry 2026-12-22)
	-- The teams a Rift Pass owner has put away, per mode (Progression/SavedTeams). The team in use stays in `team`,
	-- `towerTeam` and so on. Earl OK'd this save entry 2026-12-22.
	savedTeams = {} :: SavedTeams.Save,
	-- Teams that lost a hero this server's code doesn't know, kept whole until it does (SaveMigrations.keepTeams).
	-- Earl OK'd this save entry 2026-12-26.
	heldTeams = {} :: { [string]: any },
}

local store = ProfileStore.New("RiftfallPlayers_v1", TEMPLATE)

-- The save key of a player. Every read and session of a player's save uses this one key.
local function keyOf(userId: number): string
	return "User_" .. userId
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local PlayerData = {}
local profiles: { [Player]: any } = {}
local loaded = Instance.new("BindableEvent")
local fightSince: { [Player]: number } = {} -- os.time() up to which a running battle was left out of the AFK timer

export type Data = typeof(TEMPLATE)

function PlayerData.get(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

-- Saves now and waits for a save in which `done(savedData)` is true. False if none came within `timeout`.
function PlayerData.saveNow(player: Player, done: (saved: any) -> boolean, timeout: number?): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return false
	end
	local saved = false
	local connection = profile.OnAfterSave:Connect(function(last: any)
		saved = saved or done(last)
	end)
	profile:Save()
	local deadline = os.clock() + (timeout or 15)
	while not saved and os.clock() < deadline do
		task.wait(0.1)
	end
	connection:Disconnect()
	return saved
end

-- Waits up to `timeout` seconds for the player's data.
function PlayerData.wait(player: Player, timeout: number?): Data?
	local deadline = os.clock() + (timeout or 15)
	-- Short sleeps rather than loaded.Event:Wait(), which only woke when some save loaded or a player left,
	-- so the timeout was ignored on a quiet server (a caller could wait forever).
	while not profiles[player] and player.Parent and os.clock() < deadline do
		task.wait(0.1)
	end
	return PlayerData.get(player)
end

-- "winter" in function, view and message names means the seasonal event being shown, whichever it is (Shared/Events).
-- Can this player play that event now? Studio can always play it.
function PlayerData.winterOpen(data: Data): boolean
	local event = Events.shown(os.time())
	return EventTower.unlocked(event, data.stage, data.campaignDone) and EventTower.open(event, os.time(), RunService:IsStudio())
end

-- An event's own save entry: best floor and unspent currency.
function PlayerData.eventSave(data: Data, event: Events.Event): { best: number, bells: number }
	return (data :: any)[event.save.entry]
end

-- The Tower and the boss each have their own saved team (D-064), "towerTeam" and "bossTeam".
-- Each starts as a copy of the campaign team.
function PlayerData.modeTeam(data: Data, key: string): Rules.Layout
	local team = (data :: any)[key]
	return if Rules.teamSize(team) > 0 then team else data.team
end

-- Only brand new players get the guided first battle.
function PlayerData.needsTutorial(data: Data): boolean
	return not data.tutorialDone and data.stage == 1 and data.xp == 0
end

-- Moves the start of the AFK timer past the time spent fighting.
local function skipFight(player: Player)
	local since, data = fightSince[player], PlayerData.get(player)
	if since and data then
		local now = os.time()
		data.lastOfflineClaim += now - since
		fightSince[player] = now
	end
end

-- The AFK timer pauses while the player is in a battle.
function PlayerData.setFighting(player: Player, fighting: boolean)
	skipFight(player)
	fightSince[player] = if fighting and profiles[player] then os.time() else nil
end

function PlayerData.highestCleared(data: Data): number
	return if data.campaignDone then #Campaign else data.stage - 1
end

-- What the player's saved-up AFK time is worth right now.
function PlayerData.afkPay(player: Player, data: Data): Afk.Pay
	skipFight(player)
	return Afk.pay(data.afk, PlayerData.highestCleared(data), os.time() - data.lastOfflineClaim)
end

-- Today's expedition board. A new day clears the list of missions already sent.
function PlayerData.expeditionBoard(player: Player, data: Data): { Expeditions.Mission }
	-- No board before Expeditions unlock. It is kept for the day and pays by the best stage, so one made on the
	-- first join (stage 1) left a player who unlocked them that day with almost worthless missions.
	if not Expeditions.unlocked(data.stage, data.campaignDone) then
		return {}
	end
	local day = Expeditions.today(os.time())
	local save = data.expeditions :: any
	if save.day ~= day then
		save.day = day
		save.sent = {}
		save.board = nil
	end
	-- The day's board is kept in the save the first time it is made. Before, it was made again on every look,
	-- and it depends on the heroes owned: a new hero mid-day changed the missions under the player (a sent
	-- slot could show a different mission, and players could re-roll asks).
	if typeof(save.board) ~= "table" or #save.board ~= Expeditions.BOARD_SIZE then
		save.board = Expeditions.board(player.UserId, day, PlayerData.highestCleared(data), data.heroes)
	end
	return save.board
end

-- What the client sees: everything it needs to draw the hub screens.

-- Highest Tower floor cleared this season. A new season starts everyone at floor 1 again.
-- Tower seasons follow the Duo Tower's calendar (season 0 = preseason until launch).
function PlayerData.towerSeasonBest(data: Data): number
	local season = DuoTower.season(os.time())
	if data.towerSeason.season ~= season then
		data.towerSeason.season = season
		data.towerSeason.best = 0
	end
	if season == 0 and data.towerSeason.best < data.towerBest then
		-- Preseason (before launch): saves from before Tower seasons keep their climb.
		data.towerSeason.best = data.towerBest
	end
	return data.towerSeason.best
end

-- Highest Duo floor cleared this season. A new season starts everyone at floor 1 again.
function PlayerData.duoSeasonBest(data: Data): number
	local season = DuoTower.season(os.time())
	if data.duoSeason.season ~= season then
		data.duoSeason.season = season
		data.duoSeason.best = 0
		data.duoSeason.partnerId = 0
		data.duoSeason.partnerName = ""
	end
	return data.duoSeason.best
end

-- The partner this player is locked with this season (userId, name), or nil.
function PlayerData.duoLockedPartner(data: Data): (number?, string?)
	PlayerData.duoSeasonBest(data) -- clears the lock when a new season has started
	local id = data.duoSeason.partnerId or 0
	if id == 0 then
		return nil, nil
	end
	return id, data.duoSeason.partnerName
end

-- The gold bonus on offline rewards (Rift Pass, boosts, guild). HubService sets it; those modules need this one.
PlayerData.offlineGoldBonus = (nil :: any) :: ((Player) -> number)?

function PlayerData.view(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local level = Rules.playerLevel(data.xp)
	local heroes = {}
	for id, hero in data.heroes do
		local gold, cores = Rules.levelCost(hero)
		local refundGold, refundCores = Rules.refund(hero)
		table.insert(heroes, {
			id = id,
			level = hero.level,
			stars = hero.stars,
			dupes = hero.dupes,
			power = Rules.power(id, hero),
			mult = Rules.multiplier(hero),
			levelGold = gold,
			levelCores = cores,
			starCost = Rules.starCost(hero),
			evo = hero.evo, -- evolution option; options and costs: Progression/Evolution
			refundGold = refundGold,
			refundCores = refundCores,
		})
	end
	table.sort(heroes, function(a, b)
		return a.power > b.power
	end)
	local afk = PlayerData.afkPay(player, data)
	local event = Events.shown(os.time())
	local eventSave = PlayerData.eventSave(data, event)
	return {
		gold = data.gold,
		gems = data.gems,
		cores = data.cores,
		coresKnown = data.cores > 0 or data.tips.cores == true, -- the top bar shows Rift Cores once some were earned
		level = level,
		xpInLevel = data.xp - Rules.xpForLevel(level),
		xpPerLevel = Rules.xpNeeded(level),
		slots = Config.teamSlots(level),
		heroes = heroes,
		team = data.team,
		favorites = data.favorites,
		teamNumber = { -- which of the three saved teams each mode has out
			team = SavedTeams.active(data.savedTeams, "team"),
			towerTeam = SavedTeams.active(data.savedTeams, "towerTeam"),
			bossTeam = SavedTeams.active(data.savedTeams, "bossTeam"),
			duoTeam = SavedTeams.active(data.savedTeams, "duoTeam"),
			winterTeam = SavedTeams.active(data.savedTeams, event.save.team),
			weeklyTeam = SavedTeams.active(data.savedTeams, "weeklyTeam"),
		},
		stage = data.stage,
		campaignDone = data.campaignDone,
		stageCount = #Campaign,
		towerOpen = Tower.unlocked(data.stage, data.campaignDone),
		towerBest = PlayerData.towerSeasonBest(data), -- this season's climb; the screens read it as "best"
		towerAllBest = data.towerBest,
		towerTeam = PlayerData.modeTeam(data, "towerTeam"),
		bossOpen = BossChallenge.unlocked(data.stage, data.campaignDone),
		bossWins = data.bossWins,
		bossTeam = PlayerData.modeTeam(data, "bossTeam"),
		duoOpen = DuoTower.unlocked(data.stage, data.campaignDone),
		duoBest = data.duoBest,
		duoSeasonBest = PlayerData.duoSeasonBest(data),
		duoTeam = PlayerData.modeTeam(data, "duoTeam"),
		duoCapsules = #data.duoCapsules.seasons,
		shards = data.shards,
		pity = data.pity,
		firstTenDone = data.firstTenDone,
		offline = { gold = math.floor(afk.gold * (1 + (if PlayerData.offlineGoldBonus then PlayerData.offlineGoldBonus(player) else 0))), xp = afk.xp, minutes = afk.minutes },
		winterOpen = PlayerData.winterOpen(data),
		winter = {
			id = event.id,
			best = eventSave.best,
			bells = eventSave.bells,
			pullCost = event.banner.pullCost,
			tenCost = event.banner.tenPullCost,
			chance = event.banner.chance,
			heroes = EventTower.pool(event),
			starts = event.start,
			ends = event.finish,
		},
		winterTeam = PlayerData.modeTeam(data, event.save.team),
		weeklyOpen = WeeklyChallenge.unlocked(data.stage, data.campaignDone),
		weekly = (function()
			local week = WeeklyChallenge.week(WeeklyChallenge.weekOf(os.time()))
			local rules = {}
			for _, rule in week.rules do
				table.insert(rules, { name = rule.name, text = rule.text })
			end
			return { week = week.week, rules = rules, boss = week.boss, endsIn = WeeklyChallenge.secondsLeft(os.time()) }
		end)(),
		weeklyTeam = PlayerData.modeTeam(data, "weeklyTeam"),
		expeditionsOpen = Expeditions.unlocked(data.stage, data.campaignDone),
		expeditions = {
			board = PlayerData.expeditionBoard(player, data),
			sent = data.expeditions.sent,
			away = data.expeditions.away,
			nextDay = Expeditions.nextReset(data.expeditions.day),
		},
		combos = data.combos,
		stageStars = data.stageStars, -- best stars per stage and chests claimed (StageStars.luau)
	}
end

-- Keeps old saves working when a hero leaves the game: puts it aside in retiredHeroes (it comes back if the hero
-- returns) and adds any missing starter.
local function updateRoster(data: any)
	SaveMigrations.keepHeroes(data, HeroData)
	for id, hero in starterHeroes() do
		if not data.heroes[id] then
			data.heroes[id] = hero
		end
	end
	local before = Rules.teamSize(data.team)
	local teams = { team = data.team, towerTeam = data.towerTeam, bossTeam = data.bossTeam, duoTeam = data.duoTeam, weeklyTeam = data.weeklyTeam }
	for _, event in Events.list do
		teams[event.save.team] = data[event.save.team]
	end
	for key, shelf in data.savedTeams do
		for n, team in shelf.away do
			teams[key .. " " .. n] = team
		end
	end
	SaveMigrations.keepTeams(data, teams, HeroData)
	-- A team the player emptied on purpose stays empty.
	if before > 0 and Rules.teamSize(data.team) == 0 then
		data.team = Rules.autoFill(data.heroes, Config.teamSlots(Rules.playerLevel(data.xp)))
		SaveMigrations.replacedTeam(data, "team", data.team)
	end
end

-- A save that finished the campaign moves on when new stages are added.
local function updateCampaign(data: any)
	if data.campaignDone and data.stage < #Campaign then
		data.stage += 1
		data.campaignDone = false
	end
end

local starting: { [Player]: { profile: any, original: any } } = {}

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(keyOf(player.UserId), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		player:Kick("Your data could not be loaded. Please rejoin.")
		return
	end
	-- Kept until setup finishes: if a step below errors, safePlayerAdded puts the save back exactly as it was
	-- loaded (so a half-run migration is never written) and closes the session.
	starting[player] = { profile = profile, original = deepCopy(profile.Data) }
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	if SaveMigrations.run(profile.Data) == "newer" then
		warn("Save for " .. player.UserId .. " is from a newer version of the game; left as it is")
	end
	updateRoster(profile.Data)
	updateCampaign(profile.Data)
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if not ProfileStore.IsClosing then -- a server shutting down shows Roblox's own message instead
			player:Kick("Your data was loaded on another server. Please rejoin.")
		end
	end)
	if player.Parent ~= Players then
		starting[player] = nil
		profile:EndSession()
		return
	end
	if profile.Data.lastOfflineClaim == 0 then
		profile.Data.lastOfflineClaim = os.time()
		profile.Data.afk.bonus = Config.AfkWelcomeSeconds -- brand new players only
	end
	starting[player] = nil
	profiles[player] = profile
	loaded:Fire()
end

-- For the private-test wipe only (BetaWipe, DevService). Reads a player's save without starting a session: a
-- ProfileStore view with .Data and :SetAsync(), or nil if the player has no save. Changes nothing by itself.
function PlayerData.readOffline(userId: number): any?
	return store:GetAsync(keyOf(userId))
end

-- A brand new save, exactly as the template makes it (a copy, so changing it changes no one else's).
function PlayerData.freshSave(): any
	return deepCopy(TEMPLATE)
end

-- A save that errors while it is set up (a bad value a migration trips on, say) used to leave the player on the
-- loading screen for good. Now they are told and sent back, and the session is closed so the next join can try.
local function safePlayerAdded(player: Player)
	local ok, err = pcall(function()
		onPlayerAdded(player)
	end)
	if not ok then
		warn("Save for " .. player.UserId .. " failed to load:", err)
		local start = starting[player]
		starting[player] = nil
		profiles[player] = nil
		if start then
			pcall(function()
				start.profile.Data = start.original -- unchanged: nothing from the failed setup is saved
				start.profile:EndSession()
			end)
		end
		pcall(function()
			player:Kick("Your data could not be loaded. Please rejoin.")
		end)
		loaded:Fire()
	end
end

Players.PlayerAdded:Connect(safePlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(safePlayerAdded, player)
end

-- Other scripts that need the save while a player leaves (guild points, profile card) register here.
-- Each gets (player, data) before the session ends. They must not yield.
local leaveHooks: { (Player, any) -> () } = {}
function PlayerData.beforeLeave(hook: (Player, any) -> ())
	table.insert(leaveHooks, hook)
end

Players.PlayerRemoving:Connect(function(player)
	skipFight(player)
	fightSince[player] = nil
	local profile = profiles[player]
	if profile then
		for _, hook in leaveHooks do
			local data = profile.Data
			local ok, err = pcall(function()
				hook(player, data)
			end)
			if not ok then
				warn("PlayerData leave hook failed:", err)
			end
		end
	end
	profiles[player] = nil
	if profile then
		profile:EndSession()
	end
	loaded:Fire()
end)

return PlayerData
