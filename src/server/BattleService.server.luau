--!strict
-- Runs campaign, Tower, boss and Duo Tower battles on the server (D-069). The client only animates and sends choices.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleEngine = require(Shared:WaitForChild("Combat"):WaitForChild("BattleEngine"))
local BattleStats = require(Shared:WaitForChild("Combat"):WaitForChild("BattleStats"))
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local Traits = require(Shared:WaitForChild("Combat"):WaitForChild("Traits")) -- Daily Challenge enemy traits
local Progression = Shared:WaitForChild("Progression")
local Afk = require(Progression:WaitForChild("Afk"))
local Campaign = require(Progression:WaitForChild("Campaign"))
local StageStars = require(Progression:WaitForChild("StageStars"))
local Config = require(Progression:WaitForChild("Config"))
local Tower = require(Progression:WaitForChild("Tower"))
local DuoTower = require(Progression:WaitForChild("DuoTower"))
local BossChallenge = require(Progression:WaitForChild("BossChallenge"))
local Rules = require(Progression:WaitForChild("Rules"))
local Evolution = require(Progression:WaitForChild("Evolution"))
local Tutorial = require(Progression:WaitForChild("Tutorial"))

-- Made before the server modules below load: some of them wait for this folder.
local remotes = Instance.new("Folder")
remotes.Name = "RiftfallRemotes"
local battleEvent = Instance.new("RemoteEvent")
battleEvent.Name = "BattleEvent" -- server -> client
battleEvent.Parent = remotes
local battleAction = Instance.new("RemoteEvent")
battleAction.Name = "BattleAction" -- client -> server
battleAction.Parent = remotes
remotes.Parent = ReplicatedStorage

local PlayerData = require(script.Parent.PlayerData)
local Codex = require(script.Parent.Codex)
local Rejoin = require(script.Parent.Rejoin)
local SocialServer = require(script.Parent.SocialServer) -- guild gold bonus, Duo invite tags
local GoldBoost = require(script.Parent:WaitForChild("Shop"):WaitForChild("GoldBoost")) -- paid gold boosts
local DuoBoard = require(script.Parent.DuoBoard)
local DuoFight = require(script.Parent.DuoFight)
local DuoReturn = require(script.Parent.DuoReturn) -- back to a Duo fight after dropping out
local DuoQueue = require(script.Parent.DuoQueue) -- find a Duo partner in any server
local EchoDuel = require(script.Parent.EchoDuel)
local EchoQueue = require(script.Parent.EchoQueue)
local Analytics = require(script.Parent.Analytics)
local DailyRewards = require(script.Parent.DailyRewards)
local DailyChallenge = require(script.Parent.DailyChallenge)
local WeeklyBoard = require(script.Parent.WeeklyBoard)
local EventTower = require(Progression:WaitForChild("EventTower"))
local Events = require(ReplicatedStorage.Shared:WaitForChild("Events"))
local WeeklyChallenge = require(Progression:WaitForChild("WeeklyChallenge"))
local Dailies = require(Progression:WaitForChild("Dailies"))

local BATTLE_START_DELAY = 0.8
local TURN_START_DELAY = 0.45
local ACTION_DELAY = 0.9
local REPLAY_DELAY = 1.5 -- pause between two boss fights on auto replay
local IDLE_MOVE_AFTER = 12 * 60 -- seconds in this server before a hub player can be moved; the client reports idle at 13 minutes
local IDLE_MOVE_RETRY = 60 -- seconds until the next try after a failed move, or after leaving a Duo or Echo queue

local rng = Random.new()

type Session = {
	player: Player,
	auto: boolean,
	speed: number,
	running: boolean,
	waitingFor: string?,
	quit: boolean, -- the player pressed Surrender
	replay: boolean, -- fight the boss again after every win
	replayWins: number, -- wins in a row on auto replay
	campaignAuto: string?, -- "replay" (Auto retry), "next" (Auto next) or "both"; see runBattle
	idle: boolean, -- no input for a long time, so rejoin after this fight
	idleMoveAt: number, -- os.clock() from which an idle hub player may be moved; stops faked notices from causing endless moves
	resume: Rejoin.Farm?, -- farming to pick up again after a rejoin
	choiceSignal: BindableEvent,
	closed: boolean,
	waitToken: {}?, -- the Duo turn timer only ends the wait it was started for
	duoPartner: Player?, -- the other player of this Duo pair
	duoHost: boolean, -- the one who sent the invite starts the fights
	aim: ((any) -> boolean)?, -- sets or clears (nil) the enemy this player focuses in the running fight
	inDuo: boolean, -- the running fight is the pair's Duo fight, not a solo one
	duoInvites: { [Player]: boolean }, -- invites this player has not answered yet
	rejoinAsk: string?, -- see DuoReturn.luau
	winterRun: EventTower.Run?, -- the event tower run in progress; a loss or quit ends it
	inEcho: boolean, -- the running fight is an Echo Duel (live PvP)
	echoOpponent: Player?,
	codexUnits: { [string]: boolean }?, -- set during Duo and Echo fights: this player's own heroes (Codex credit)
	tipHold: number?, -- os.clock() until which a first-time tip pop-up holds a solo fight (Tips.luau)
}

local sessions: { [Player]: Session } = {}

local function autoNext(session: Session): boolean
	return session.campaignAuto == "next" or session.campaignAuto == "both"
end

local function send(session: Session, message: { [string]: any })
	if not session.closed then
		message.codex = Codex.record(session.player, message.events, session.codexUnits) -- new Codex combos, shown as a toast
		battleEvent:FireClient(session.player, message)
	end
end

-- Auto aims by the normal rules, so turning it on (or leaving) drops the focus.
local function clearFocus(session: Session)
	if session.aim and session.aim(nil) then
		send(session, { type = "focus" })
	end
end

-- Pays one boss win. Returns the rewards, with the shard roll.
-- goldBonus = the guild gold bonus (0 to 0.10), which only raises the gold.
local function payBoss(data: PlayerData.Data, goldBonus: number): { [string]: any }
	local pay = table.clone(if data.bossWins == 0 then BossChallenge.FIRST_WIN else BossChallenge.REWARDS)
	pay.gold = math.floor((pay.gold :: number) * (1 + goldBonus))
	data.bossWins += 1
	data.gold += pay.gold
	data.cores += pay.cores
	data.gems += pay.gems
	local rewards: { [string]: any } = table.clone(pay) :: any
	rewards.joined = Rules.addXp(data, pay.xp)
	if BossChallenge.shardDrop(rng) then
		rewards.shard = true
		data.shards += 1
		if data.shards >= BossChallenge.SHARDS_NEEDED then
			data.shards -= BossChallenge.SHARDS_NEEDED
			local id = BossChallenge.SHARD_HERO
			rewards.unlocked = if Rules.grantHero(data.heroes, id, data) then "new" else "copy"
		end
	end
	return rewards
end

-- The most abilities one unit can have: the most any hero has. A choice above it is refused.
local MAX_ABILITIES = 0
for _, def in HeroData do
	MAX_ABILITIES = math.max(MAX_ABILITIES, #def.abilities)
end

-- A first-time tip pop-up holds a solo fight while the player reads it. It can never hold one for long.
local TIP_HOLD_MAX = 45
local function waitForTip(session: Session)
	while session.tipHold and os.clock() < session.tipHold and not session.closed and not session.quit do
		task.wait(0.1)
	end
	session.tipHold = nil
end

local function heroMults(data: PlayerData.Data): { [string]: number }
	local mult = {}
	for id, hero in data.heroes do
		mult[id] = Rules.multiplier(hero)
	end
	return mult
end

local function heroStars(data: PlayerData.Data): { [string]: number }
	local stars = {}
	for id, hero in data.heroes do
		stars[id] = hero.stars
	end
	return stars
end

-- mode is "campaign", "tower", "boss", "winter" (event tower floor), "weekly" (index = week number)
-- or "dailyChallenge" (index = day number; picked = the team the player picked from the day's pool, already checked);
-- index is the stage or floor.
-- Returns the result, or nil if the player left the game, and the campaign stage or tower floor that
-- Auto retry or Auto next goes on to, if any.
-- The team that would fight in this mode.
local function fightTeam(data: PlayerData.Data, mode: string, event: any, picked: Rules.Layout?): Rules.Layout
	local slots = Config.teamSlots(Rules.playerLevel(data.xp))
	if not Rules.validTeam(data.team, data.heroes, slots, true) then
		data.team = Rules.autoFill(data.heroes, slots)
	end
	local key = if mode == "boss" then "bossTeam"
		elseif mode == "tower" then "towerTeam"
		elseif mode == "winter" then event.save.team
		elseif mode == "weekly" then "weeklyTeam"
		else nil
	local team = if key then PlayerData.modeTeam(data, key)
		elseif mode == "dailyChallenge" and picked then picked
		else data.team
	if mode ~= "dailyChallenge" and not Rules.validTeam(team, data.heroes, slots) then
		team = data.team
	end
	return team
end

-- The next floor of a tower climb may start: Auto next is still on, it is still the floor the player is on,
-- and its rules take the team.
local function floorOpen(session: Session, mode: string, index: number): boolean
	local data = PlayerData.get(session.player)
	if not data or session.closed or not autoNext(session) then
		return false
	end
	if mode == "tower" then
		return Tower.unlocked(data.stage, data.campaignDone)
			and index == PlayerData.towerSeasonBest(data) + 1
			and not Tower.teamProblem(Tower.floor(index), fightTeam(data, mode, nil))
	end
	local run = session.winterRun
	if not (PlayerData.winterOpen(data) and run and run.event == Events.shown(os.time()) and index == run.floor) then
		return false
	end
	return not EventTower.teamProblem(EventTower.floor(run.event, index), fightTeam(data, mode, run.event))
end

-- When each player last invited each other player to Duo Tower (weak keys: players who leave drop out).
local inviteAt: { [Player]: { [Player]: number } } = setmetatable({}, { __mode = "k" }) :: any
local INVITE_COOLDOWN = 5

-- Set below, once sendDuoState exists: refreshes the Duo screen's "Looking for a partner" state.
local refreshDuo: ((Session) -> ())? = nil

-- A solo fight takes the player out of the Find a partner and Echo Duels queues. Before, a match found
-- mid-fight teleported them away and the fight (and its rewards) was lost.
local function leaveQueues(session: Session)
	local player = session.player
	local was = false
	if DuoQueue.isQueued(player) then
		DuoQueue.leave(player)
		was = true
	end
	if EchoQueue.isQueued(player) then
		EchoQueue.leave(player)
		was = true
	end
	if was then
		send(session, { type = "duoNote", text = "You started a fight, so you stopped looking for a partner." })
		if refreshDuo then
			task.spawn(refreshDuo, session)
		end
	end
end

local function runBattle(session: Session, mode: string, index: number, again: boolean?, picked: Rules.Layout?): (string?, number?)
	local data = PlayerData.get(session.player)
	if not data then
		return nil
	end
	local tower = mode == "tower"
	local boss = mode == "boss"
	local winter = mode == "winter"
	local event = if session.winterRun then session.winterRun.event else Events.shown(os.time())
	local weekly = mode == "weekly"
	-- The Daily Challenge brings its own enemies and hero pool; the player's own heroes and saved teams are not used.
	local challenge = mode == "dailyChallenge"
	local _, daily = DailyChallenge.forDay(index)
	-- Event floors and weekly fights have the same shape as Tower floors (enemies, scale, rules).
	local floor: any = if tower then Tower.floor(index)
		elseif winter then EventTower.floor(event, index)
		elseif weekly then WeeklyChallenge.week(index)
		else nil
	local stage: any = if boss then { name = BossChallenge.NAME, enemies = BossChallenge.ENEMIES }
		elseif challenge then { name = daily.name, enemies = daily.enemies }
		else floor or Campaign[index]
	local team = fightTeam(data, mode, event, picked)
	if challenge and not (picked and DailyChallenge.validPick(daily, picked)) then
		return nil -- startChallenge checks the pick first; this only guards against a bad call
	end
	if Rules.teamSize(team) == 0 then
		return nil -- the hub opens the party editor instead
	end
	if floor and Tower.teamProblem(floor, team) then
		return nil -- the Tower screen explains why
	end
	local ruleIds, ruleNames = {}, {}
	for _, rule in if floor then floor.rules else {} do
		table.insert(ruleIds, rule.id)
		table.insert(ruleNames, rule.name)
	end
	local battle = BattleEngine.new(team, stage.enemies, if challenge then DailyChallenge.battleOptions(daily, team) else {
		heroMult = heroMults(data),
		heroStars = heroStars(data),
		heroEvo = Evolution.choices(data.heroes),
		enemyScale = stage.scale,
		enemyHpScale = stage.hpScale,
		rules = ruleIds,
	})
	local stats = BattleStats.new(battle)
	-- Seconds this fight takes at normal speed, without the time a player spends choosing.
	local length = BATTLE_START_DELAY

	session.running = true
	if not challenge then
		session.aim = function(id)
			return battle:setFocus(1, id)
		end
	end
	PlayerData.setFighting(session.player, true)
	session.quit = false
	leaveQueues(session)
	-- There is room for one rule in full. Two rules show their names.
	local info = if floor and #floor.rules == 1 then floor.rules[1].text else table.concat(ruleNames, " + ")
	if boss then
		info = string.format("Shards %d/%d", data.shards, BossChallenge.SHARDS_NEEDED)
		if session.replayWins > 0 then
			info ..= string.format("   Replay wins %d", session.replayWins)
		end
	elseif challenge then
		local trait = if daily.trait then Traits.LIST[daily.trait] else nil
		info = if trait then trait.name .. ": " .. trait.text else "Auto battle"
	end
	send(session, {
		type = "start",
		mode = mode,
		fight = index,
		name = if boss then stage.name
			elseif tower then "Tower " .. stage.name
			elseif winter or weekly or challenge then stage.name
			else "Stage " .. stage.name,
		info = info,
		replay = session.replay,
		again = again, -- auto replay started this one
		state = battle:snapshot(),
		auto = session.auto or challenge,
		autoLocked = if challenge then true else nil, -- the Daily Challenge always plays on Smart Auto
	})
	task.wait(BATTLE_START_DELAY)

	local final: string? = nil
	local chainTo: number? = nil
	while not session.closed do
		waitForTip(session)
		local events, canAct = battle:startTurn()
		stats:record(events)
		send(session, { type = "turn", events = events, state = battle:snapshot() })
		length += TURN_START_DELAY
		task.wait(TURN_START_DELAY / session.speed)
		waitForTip(session)

		if canAct and not session.quit then
			local choice: number? = nil
			-- The Daily Challenge never waits for a choice: Smart Auto plays every turn (resolveAction(nil)).
			if battle:needsChoice(session.auto or challenge) then
				local unit = battle.current :: BattleEngine.Unit
				session.waitingFor = unit.id
				send(session, { type = "await", unit = unit.id, ready = battle:readyAbilities(unit) })
				choice = session.choiceSignal.Event:Wait()
				session.waitingFor = nil
				if session.closed then
					break
				end
			end
			waitForTip(session)
			if not session.quit then
				local actionEvents = battle:resolveAction(choice)
				stats:record(actionEvents)
				send(session, { type = "action", events = actionEvents, state = battle:snapshot() })
				length += ACTION_DELAY
				task.wait(ACTION_DELAY / session.speed)
			end
		end

		-- A fight that was already decided still counts; otherwise leaving gives no rewards.
		local result: string? = battle:endTurn()
		if not result and session.quit then
			result = "quit"
		end
		if result then
			-- Placeholder reward rule: gold, XP and cores on every win; most gems on the first clear, a few on a campaign replay.
			-- A Tower floor can be won once per season: it pays gems and gold again each season, cores only the first time ever.
			local rewards: { [string]: any }? = nil
			local firstClear = false
			local current = PlayerData.get(session.player)
			if result == "win" and current then
				-- The "Win without losing a hero" daily task.
				local fell = false
				for _, u in battle.units do
					fell = fell or (u.side == "P" and not u.alive)
				end
				if not fell then
					DailyRewards.record(session.player, "flawless")
				end
			end
			if result == "win" and current and boss then
				firstClear = current.bossWins == 0
				rewards = payBoss(current, GoldBoost.total(session.player, SocialServer.goldBonus(session.player)))
			elseif result == "win" and current and winter then
				-- Bells are saved right away, so a later loss keeps them. Every win pays, every run.
				local run = session.winterRun
				local bells = if run then EventTower.win(run) else EventTower.bells(event, index)
				local save = PlayerData.eventSave(current, event)
				save.bells += bells
				firstClear = index > save.best
				-- Floor rewards (event.tower.milestones) pay once per event, the first time the best floor passes them.
				-- They are worked out from the saved best floor, so they need no save entry of their own.
				local earned = EventTower.milestonesFor(event, save.best, index)
				save.best = EventTower.newBest(save.best, index)
				local towerPay: { [string]: any } = { bells = bells }
				if #earned > 0 then
					local pay = EventTower.milestoneTotal(earned)
					current.gems += pay.gems
					current.gold += pay.gold
					current.cores += pay.cores
					towerPay.milestone = { gems = pay.gems, gold = pay.gold, cores = pay.cores }
				end
				rewards = towerPay
			elseif result == "win" and current and challenge then
				-- Pays for the first win of the day the fight started on; the challenge then locks until the next day.
				local save = DailyRewards.save(session.player, current)
				firstClear = DailyChallenge.claim(save, index)
				rewards = {}
				if firstClear then
					local pay = DailyChallenge.reward(PlayerData.highestCleared(current))
					current.gems += pay.gems
					current.gold += pay.gold
					rewards = { gems = pay.gems, gold = pay.gold }
				end
			elseif result == "win" and current and weekly then
				firstClear = false
				rewards = {}
				local player, rounds = session.player, battle.round
				task.spawn(WeeklyBoard.submit, player, rounds, index) -- index is the week the fight was built for
			elseif result == "win" and current then
				firstClear = if tower then index == PlayerData.towerSeasonBest(current) + 1 else index == current.stage and not current.campaignDone
				local r = stage.rewards
				local gold = math.floor(r.gold * (1 + GoldBoost.total(session.player, SocialServer.goldBonus(session.player)))) + (if firstClear then r.firstGold or 0 else 0)
				local cores = if tower and index <= current.towerBest then 0 else r.cores
				local pay = { gold = gold, xp = r.xp, cores = cores, gems = if firstClear then r.gems elseif tower then 0 else Config.ReplayGems }
				current.gold += pay.gold
				current.cores += pay.cores
				current.gems += pay.gems
				rewards = { gold = pay.gold, xp = pay.xp, cores = pay.cores, gems = pay.gems, joined = Rules.addXp(current, pay.xp) }
				if tower then
					-- Always keep the all-time best, so cores for a floor are paid once. (A fight that started before
					-- a season reset isn't this season's clear, but it did reach the floor.)
					current.towerBest = math.max(current.towerBest, index)
				end
				if firstClear and tower then
					current.towerSeason.best = index
				elseif firstClear then
					if current.stage < #Campaign then
						current.stage += 1
					else
						current.campaignDone = true
					end
					DailyRewards.record(session.player, "newStage") -- the "Clear a new campaign stage" daily task
				end
				if not tower then
					Afk.record(current.afk, PlayerData.highestCleared(current), index, length)
					-- Stage stars: one for the win, one for losing no hero, one for winning within the round limit.
					local lost = 0
					for _, u in battle.units do
						lost += if u.side == "P" and not u.alive then 1 else 0
					end
					local key = StageStars.key(index)
					local earned = StageStars.earned(lost, battle.round, stage.roundLimit)
					current.stageStars.stages[key] = math.max(current.stageStars.stages[key] or 0, earned)
					local shown = rewards :: any -- for the results screen
					shown.stars = earned
					shown.starGoals = StageStars.goals(lost, battle.round, stage.roundLimit)
					shown.bestStars = current.stageStars.stages[key]
					shown.roundLimit = stage.roundLimit
				end
			end
			Analytics:paid(session.player, current, rewards, "Gameplay", mode) -- campaign, Tower and boss gold and gems
			final = result
			DailyRewards.battleEnded(session.player, mode, result, stats:summary()) -- Daily Challenge fights count too (Gabr: "Count them")
			if winter and result ~= "win" then
				session.winterRun = nil -- the run is over; bells already earned are kept
			end
			if boss then
				if result ~= "win" then
					session.replay = false -- the same team would only lose again
				end
				session.replayWins = if session.replay then session.replayWins + 1 else 0
			end
			-- Campaign Auto retry / Auto next (Gabr, 2026-12-20: both can be on). Auto next: a win goes on
			-- to the next unlocked stage. Auto retry: a loss fights the same stage again, and so does a win
			-- when Auto next has no stage to go to (or is off). Anything else stops the chain.
			if mode == "campaign" and session.campaignAuto then
				local last = if current then math.min(current.stage, #Campaign) else 0
				local auto = session.campaignAuto
				local retry = auto == "replay" or auto == "both"
				local onward = auto == "next" or auto == "both"
				if result == "win" and onward and index + 1 <= last then
					chainTo = index + 1
				elseif (result == "win" or result == "lose") and retry and not session.quit then
					chainTo = index
				elseif session.quit then
					session.campaignAuto = nil -- End Battle turns the switches off
				end
				-- Otherwise (a loss without Auto retry, or nothing left to go on to) only this chain stops. The
				-- switches stay as the player set them: clearing them here quietly stopped the next Tower climb
				-- too (feedback board, 2026-12-21).
			elseif (tower or winter) and result == "win" then
				local after: number? = if winter then session.winterRun and session.winterRun.floor else index + 1
				chainTo = if after and floorOpen(session, mode, after) then after else nil
			end
			send(session, {
				type = "end",
				campaignAuto = session.campaignAuto or false, -- End Battle turns it off in any mode
				replay = (boss and session.replay) or chainTo ~= nil,
				replayWins = session.replayWins,
				result = result,
				mode = mode,
				fight = index,
				rewards = rewards,
				firstClear = firstClear,
				turns = battle.round,
				hitLimit = result == "lose" and battle.round > battle.roundLimit,
				stats = stats:summary(),
				nextFloor = if winter and session.winterRun then session.winterRun.floor else nil,
				runBells = if winter and session.winterRun then session.winterRun.bells else nil,
			})
			break
		end
	end
	session.running = false
	session.aim = nil
	PlayerData.setFighting(session.player, false)
	return final, chainTo
end

-- Fights the boss, again and again while auto replay is on and the team keeps winning.
local function runBoss(session: Session, wins: number?)
	session.replayWins = wins or 0
	local again = false
	while true do
		local result = runBattle(session, "boss", 1, again)
		if again and not result then
			send(session, { type = "replayStopped" }) -- no fight started (an empty team), and the client is waiting for one
		end
		if result ~= "win" or not session.replay then
			break
		end
		again = true
		session.running = true -- nothing else may start during the pause
		task.wait(REPLAY_DELAY)
		if session.idle and session.replay and not session.closed then
			session.idle = false -- if this fails, the next idle notice tries again
			if Rejoin.send(session.player, { speed = session.speed, wins = session.replayWins }) then
				break
			end
		end
		session.running = false
		if not session.replay or session.closed then
			-- Switched off during the pause, so the client is still waiting for a fight.
			send(session, { type = "replayStopped" })
			break
		end
	end
end

-- A campaign stage. With Auto retry or Auto next on, the fight goes straight on to another one
-- (runBattle picks which), until End Battle, the switches going off, nothing left to go on to, or leaving.
local function runCampaign(session: Session, index: number)
	local again = false
	while true do
		local result, nextStage = runBattle(session, "campaign", index, again)
		if again and not result then
			send(session, { type = "replayStopped", mode = "campaign" }) -- no fight started: the party was emptied during the pause
		end
		if not nextStage then
			break
		end
		index, again = nextStage, true
		session.running = true -- nothing else may start during the pause
		task.wait(REPLAY_DELAY)
		if session.idle and session.campaignAuto and not session.closed then
			session.idle = false -- if this fails, the next idle notice tries again
			if Rejoin.send(session.player, { speed = session.speed, wins = 0, stage = index, chain = session.campaignAuto }) then
				break
			end
		end
		session.running = false
		if not session.campaignAuto or session.closed then
			send(session, { type = "replayStopped", mode = "campaign" }) -- switched off during the pause
			break
		end
	end
end

-- A Tower or Winter Tower floor. With Auto next on, each win goes straight on to the next floor, until a
-- loss, End Battle, Auto next going off, the season or event ending, or leaving.
local function runClimb(session: Session, mode: string, index: number)
	local again = false
	while true do
		local result, nextFloor = runBattle(session, mode, index, again)
		if again and not result then
			send(session, { type = "replayStopped", mode = mode }) -- the floor refused the team; the tower page says why
		end
		if not nextFloor then
			break
		end
		index, again = nextFloor, true
		session.running = true -- nothing else may start during the pause
		task.wait(REPLAY_DELAY)
		session.running = false
		if session.idle and not session.closed then
			-- Away from the keyboard: stop climbing here, so the player isn't kicked by Roblox's 20 minute idle
			-- limit mid-climb. Back in the hub, the next idle notice moves them like any idle player.
			session.idle = false
			send(session, { type = "replayStopped", mode = mode })
			break
		end
		if not floorOpen(session, mode, index) then
			send(session, { type = "replayStopped", mode = mode })
			break
		end
	end
end

-- The guided first battle. It stops at each lesson until the player taps on.
local function runTutorial(session: Session)
	local battle = BattleEngine.new(Tutorial.TEAM, Tutorial.ENEMIES, {
		enemyScale = Tutorial.ENEMY_SCALE,
		enemyHpScale = Tutorial.ENEMY_HP_SCALE,
	})
	Tutorial.setScene(battle)
	session.running = true
	PlayerData.setFighting(session.player, true)
	session.quit = false
	send(session, { type = "start", mode = "tutorial", name = Tutorial.NAME, info = "", state = battle:snapshot() })
	task.wait(1.4) -- the player falls in first (Tutorial.client.luau)

	local taught: { [string]: boolean } = {}
	local function show(step: string)
		taught[step] = true
		send(session, { type = "guide", step = step })
	end
	local function lesson(step: string) -- waits for a tap
		if session.quit or session.closed then
			return
		end
		show(step)
		session.waitingFor = "guide:" .. step
		session.choiceSignal.Event:Wait()
		session.waitingFor = nil
	end
	for _, step in Tutorial.OPENING do
		lesson(step)
	end
	lesson("turns")

	while not session.closed do
		if battle.round == 1 and #battle.queue == 0 then
			-- Between the first two rounds: the team has no synergy, so Pyre offers to join.
			lesson("teams")
			lesson("sad")
			lesson("pyre")
			lesson("offer")
			if not session.quit and not session.closed then
				battle:addHero(Tutorial.GUEST.hero, Tutorial.GUEST.row)
				show("join")
				send(session, { type = "join", state = battle:snapshot() })
				task.wait(1.2)
			end
		end
		if session.quit or session.closed then
			break
		end
		local events, canAct = battle:startTurn()
		send(session, { type = "turn", events = events, state = battle:snapshot() })
		task.wait(TURN_START_DELAY)
		local unit = battle.current
		if canAct and unit and not session.quit then
			local choice: number? = nil
			if battle:needsChoice(false) then
				local ready = battle:readyAbilities(unit)
				local only: number? = nil -- the one move this lesson allows
				for _, move in Tutorial.MOVES do
					local possible = move.ability == 0 or table.find(ready, move.ability) ~= nil
					if not taught[move.step] and move.hero == unit.def.id and possible then
						show(move.step)
						only = move.ability
						ready = if only > 0 then { only :: number } else {}
						break
					end
				end
				if not only and not taught.pick then
					show("pick")
				end
				session.waitingFor = unit.id
				send(session, { type = "await", unit = unit.id, ready = ready })
				choice = session.choiceSignal.Event:Wait()
				session.waitingFor = nil
				choice = only or choice
			end
			if session.quit or session.closed then
				break
			end
			local actionEvents = battle:resolveAction(choice)
			send(session, { type = "action", events = actionEvents, state = battle:snapshot() })
			task.wait(ACTION_DELAY)
			if taught.protect and not taught.finish then
				show("finish")
			end
			for _, event in actionEvents do
				if event.type == "combo" and not taught.combo then
					task.wait(0.5) -- let the big number be seen first
					lesson("combo")
					lesson("synergy")
				end
			end
			-- The fight ends on Pyre's Detonate (Tutorial.luau): a short cheer before the results.
			if choice == 2 and unit.def.id == Tutorial.GUEST.hero and not taught.boom then
				local foesLeft = false
				for _, u in battle.units do
					foesLeft = foesLeft or (u.side == "E" and u.hp > 0)
				end
				if not foesLeft then
					task.wait(0.6)
					lesson("boom")
				end
			end
		end
		if battle:endTurn() then
			break
		end
	end

	-- Won or skipped, it never plays again. Leaving the game half way starts it over.
	local data = PlayerData.get(session.player)
	if data and not session.closed then
		data.tutorialDone = true
	end
	send(session, { type = "end", mode = "tutorial", result = if session.quit then "quit" else "win" })
	session.running = false
	PlayerData.setFighting(session.player, false)
end

-- Duo Tower -----------------------------------------------------------------
-- Two players in the same server team up (D-070) and fight one battle together: 5 heroes each, with their
-- real levels and stars. DuoFight.luau runs the fight and lets a player who dropped out back in.

local function duoTeam(data: PlayerData.Data): Rules.Layout?
	local slots = Config.teamSlots(Rules.playerLevel(data.xp))
	local team = PlayerData.modeTeam(data, "duoTeam")
	if Rules.validTeam(team, data.heroes, slots) then
		return team
	elseif Rules.validTeam(data.team, data.heroes, slots) then
		return data.team
	end
	return nil
end

-- What the hub's Duo screen shows: the partner, who starts, and the floor the pair fights next.
local function sendDuoState(session: Session)
	local partner = session.duoPartner
	local data = PlayerData.get(session.player)
	local partnerData = if partner then PlayerData.get(partner) else nil
	local invites = {}
	local lockedId = if data then PlayerData.duoLockedPartner(data) else nil
	for from in session.duoInvites do
		if not lockedId or from.UserId == lockedId then -- a locked player only sees their partner's invite
			table.insert(invites, { name = from.DisplayName, userId = from.UserId })
		end
	end
	-- Friends and guildmates: tags for players in this server, Join buttons for other servers.
	local tags = {}
	for _, other in Players:GetPlayers() do
		if other ~= session.player then
			tags[tostring(other.UserId)] = SocialServer.tag(session.player, other.UserId)
		end
	end
	local okContacts, contacts = pcall(SocialServer.contacts, session.player)
	send(session, {
		type = "duo",
		tags = tags,
		contacts = if okContacts then contacts else {},
		partner = if partner then partner.DisplayName else nil,
		partnerId = if partner then partner.UserId else nil,
		host = session.duoHost,
		floor = if data and partnerData then DuoTower.nextFloor(PlayerData.duoSeasonBest(data), PlayerData.duoSeasonBest(partnerData)) else nil,
		best = if data then data.duoBest else 0,
		seasonBest = if data then PlayerData.duoSeasonBest(data) else 0,
		queued = DuoQueue.isQueued(session.player),
		locked = if data then select(2, PlayerData.duoLockedPartner(data)) else nil,
		lockedId = if data then PlayerData.duoLockedPartner(data) else nil,
		invites = invites,
		turnSeconds = DuoTower.TURN_SECONDS,
	})
end
refreshDuo = sendDuoState

local function unpair(session: Session, note: string?)
	local partner = session.duoPartner
	session.duoPartner = nil
	session.duoHost = false
	sendDuoState(session)
	local other = if partner then sessions[partner] else nil
	if other and other.duoPartner == session.player then
		other.duoPartner = nil
		other.duoHost = false
		if note then
			send(other, { type = "duoNote", text = note })
		end
		sendDuoState(other)
	end
end

-- Pays one player for a won Duo floor. Every win pays gold; gems (50 + 5 per floor, Earl 2026-12-17)
-- and cores only the first time that player clears the floor this season. Floors can't be replayed, so
-- in practice every new floor pays. Both players get the full amount.
local function payDuo(data: PlayerData.Data, index: number, floor: DuoTower.Floor, goldBonus: number, season: number): ({ [string]: any }, boolean)
	local r = floor.rewards
	-- A fight that started last season (the reset came mid-fight) pays its gold and XP, but its floor
	-- belongs to the old season: it doesn't count as this season's clear.
	local sameSeason = DuoTower.season(os.time()) == season
	local firstClear = sameSeason and index > PlayerData.duoSeasonBest(data)
	local rewards: { [string]: any } = {
		gold = math.floor(r.gold * (1 + goldBonus)),
		xp = r.xp,
		cores = if firstClear then r.cores else 0,
		gems = if firstClear then r.gems else 0,
	}
	data.gold += rewards.gold
	rewards.joined = Rules.addXp(data, rewards.xp)
	data.cores += rewards.cores
	data.gems += rewards.gems
	data.duoBest = math.max(data.duoBest, index)
	if firstClear then
		data.duoSeason.best = index
	end
	return rewards, firstClear
end

local duoReturn = DuoReturn.new({
	map = if RunService:IsStudio() or game.PlaceId == 0 then nil else MemoryStoreService:GetHashMap("RiftfallDuoReturn_v1"),
	here = { job = game.JobId, vip = if game.PrivateServerOwnerId ~= 0 then game.PrivateServerId else nil },
	teleport = function(player: Player, note: DuoReturn.Note): boolean
		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({ duoRejoin = true })
		if note.vip then
			options.VipServerId = note.vip
		else
			options.ServerInstanceId = note.job
		end
		return Rejoin.teleport(player, options)
	end,
	send = send :: any,
})

local function runDuo(host: Session, guest: Session)
	local hostData, guestData = PlayerData.get(host.player), PlayerData.get(guest.player)
	if not hostData or not guestData then
		return
	end
	local hostTeam, guestTeam = duoTeam(hostData), duoTeam(guestData)
	local index = DuoTower.nextFloor(PlayerData.duoSeasonBest(hostData), PlayerData.duoSeasonBest(guestData))
	local floor = DuoTower.floor(index)
	local season = DuoTower.season(os.time())
	-- A pair that stayed together over a season reset is locked for the new season too.
	if not PlayerData.duoLockedPartner(hostData) and not PlayerData.duoLockedPartner(guestData) then
		hostData.duoSeason.partnerId, hostData.duoSeason.partnerName = guest.player.UserId, guest.player.DisplayName
		guestData.duoSeason.partnerId, guestData.duoSeason.partnerName = host.player.UserId, host.player.DisplayName
		task.spawn(DuoBoard.setSeen, host.player.UserId, guest.player.UserId)
		task.spawn(DuoBoard.setSeen, guest.player.UserId, host.player.UserId)
	end
	for _, pair in { { host, hostTeam }, { guest, guestTeam } } do
		local problem = if pair[2] then DuoTower.teamProblem(floor, pair[2] :: Rules.Layout) else "Set up your Duo team first."
		if problem then
			local who = (pair[1] :: Session).player.DisplayName
			send(host, { type = "duoNote", text = who .. ": " .. problem })
			send(guest, { type = "duoNote", text = who .. ": " .. problem })
			return
		end
	end
	local ruleIds, ruleNames = {}, {}
	for _, rule in floor.rules do
		table.insert(ruleIds, rule.id)
		table.insert(ruleNames, rule.name)
	end
	local battle = BattleEngine.new(hostTeam :: Rules.Layout, floor.enemies, {
		heroMult = heroMults(hostData),
		heroStars = heroStars(hostData),
		heroEvo = Evolution.choices(hostData.heroes),
		partnerTeam = guestTeam,
		partnerMult = heroMults(guestData),
		partnerStars = heroStars(guestData),
		partnerEvo = Evolution.choices(guestData.heroes),
		enemyScale = floor.scale,
		enemyHpScale = floor.hpScale,
		enemyHeroMult = floor.heroMult,
		enemyHeroStars = floor.heroStars,
		rules = ruleIds,
	})
	-- Pays a player who is here when the fight ends.
	local function finish(s: Session, partnerName: string, result: string, rounds: number, summary: { any }, flawless: boolean): ({ [string]: any }?, boolean)
		local rewards, firstClear = nil, false
		local bonus = GoldBoost.total(s.player, SocialServer.goldBonus(s.player))
		local data = PlayerData.get(s.player)
		if result == "win" and data then
			rewards, firstClear = payDuo(data, index, floor, bonus, season)
			Analytics:paid(s.player, data, rewards, "Gameplay", "duo")
			if DuoTower.season(os.time()) == season then
				-- Saving can take seconds, and the partner must not wait for it to be paid.
				task.spawn(DuoBoard.submit, s.player, partnerName, index, rounds)
			end
			if flawless then
				DailyRewards.record(s.player, "flawless") -- "Win without losing a hero": your own heroes
			end
		end
		-- Their own heroes' combos count for the combo goals (before, Duo fights never counted any).
		DailyRewards.battleEnded(s.player, "duo", result, summary)
		return rewards, firstClear
	end
	local players = DuoFight.run(host, guest, battle, {
		index = index,
		name = floor.name,
		rules = if #floor.rules == 1 then floor.rules[1].text else table.concat(ruleNames, " + "),
	}, {
		send = send :: any,
		setFighting = PlayerData.setFighting,
		finish = finish :: any,
		delays = { start = BATTLE_START_DELAY, turn = TURN_START_DELAY, action = ACTION_DELAY },
	})
	task.spawn(duoReturn.over, { host.player.UserId, guest.player.UserId })
	for _, s in players do
		if not s.closed then
			sendDuoState(s :: any)
		end
	end
end

-- Echo Duels (live PvP, update 1, off by default): see EchoDuel.luau.
local Echo = EchoDuel.new({
	sessions = sessions :: any,
	send = send :: any,
	delays = { start = BATTLE_START_DELAY, turn = TURN_START_DELAY, action = ACTION_DELAY },
})

-- Partner lock (Earl, 2026-12-17): confirmed partners stay together for the season, unless the partner
-- hasn't played for LOCK_AWAY_DAYS or is now locked with someone else. Reads a data store, so it yields.
-- Also records that this player is here and who they are locked with. Returns true if the lock ended.
local function refreshLock(player: Player): boolean
	local data = PlayerData.get(player)
	if not data then
		return false
	end
	local partnerId, partnerName = PlayerData.duoLockedPartner(data)
	local ended = false
	if partnerId and not Players:GetPlayerByUserId(partnerId) then
		local record, known = DuoBoard.getSeen(partnerId)
		local away = record and os.time() - record.at > DuoTower.LOCK_AWAY_DAYS * 86400
		local movedOn = record and record.partner ~= player.UserId
		-- No record at all (read fine): the partner's data was erased. Free the lock, and their name with it.
		local erased = known and record == nil
		if away or movedOn or erased then
			data.duoSeason.partnerId, data.duoSeason.partnerName = 0, ""
			ended = true
			local session = sessions[player]
			if session then
				local why = if erased then " is no longer in the game" elseif away then " hasn't played for a week" else " has a new partner"
				send(session, { type = "duoNote", text = (if erased then "Your partner" else partnerName or "Your partner") .. why .. ", so you can pick a new Duo partner." })
				sendDuoState(session)
			end
		end
	end
	DuoBoard.setSeen(player.UserId, data.duoSeason.partnerId or 0)
	return ended
end

local function duoAction(session: Session, action: string, value: any): boolean
	local player = session.player
	if action == "duoState" then
		sendDuoState(session)
	elseif action == "duoInvite" then
		local target = if typeof(value) == "number" then Players:GetPlayerByUserId(value) else nil
		local other = if target then sessions[target] else nil
		local data = PlayerData.get(player)
		local otherData = if target then PlayerData.get(target) else nil
		if not target or not other or target == player or not data or not otherData then
			return true
		end
		-- One invite to the same player every few seconds (each one reads saves and redraws their Duo screen).
		local sent = inviteAt[player] or setmetatable({}, { __mode = "k" }) :: any
		inviteAt[player] = sent
		if sent[target] and os.clock() - sent[target] < INVITE_COOLDOWN then
			return true
		end
		sent[target] = os.clock()
		if other.duoInvites[player] then
			send(session, { type = "duoNote", text = "You already invited " .. target.DisplayName .. "." })
			return true
		end
		local myLock, myLockName = PlayerData.duoLockedPartner(data)
		if myLock and myLock ~= target.UserId and refreshLock(player) then
			myLock, myLockName = nil, nil
		end
		local theirLock = PlayerData.duoLockedPartner(otherData)
		if theirLock and theirLock ~= player.UserId and refreshLock(target) then
			theirLock = nil
		end
		if myLock and myLock ~= target.UserId then
			send(session, { type = "duoNote", text = "You're locked with " .. (myLockName or "your partner") .. " for this season." })
		elseif theirLock and theirLock ~= player.UserId then
			send(session, { type = "duoNote", text = target.DisplayName .. " is locked with another partner this season." })
		elseif session.duoPartner or other.duoPartner then
			send(session, { type = "duoNote", text = target.DisplayName .. " already has a partner." })
		elseif not DuoTower.unlocked(otherData.stage, otherData.campaignDone) then
			send(session, { type = "duoNote", text = target.DisplayName .. " hasn't unlocked Duo Tower yet." })
		elseif DuoTower.unlocked(data.stage, data.campaignDone) then
			other.duoInvites[player] = true
			send(session, { type = "duoNote", text = "Invite sent to " .. target.DisplayName .. "." })
			sendDuoState(other)
		end
	elseif action == "duoAnswer" then
		-- value = { userId = number, accept = boolean }
		if typeof(value) ~= "table" or typeof(value.userId) ~= "number" then
			return true
		end
		local from = Players:GetPlayerByUserId(value.userId)
		if not from or not session.duoInvites[from] then
			return true
		end
		session.duoInvites[from] = nil
		local other = sessions[from]
		local data, fromData = PlayerData.get(player), PlayerData.get(from)
		local myLock = if data then PlayerData.duoLockedPartner(data) else nil
		if myLock and myLock ~= from.UserId and refreshLock(player) then
			myLock = nil
		end
		local theirLock = if fromData then PlayerData.duoLockedPartner(fromData) else nil
		if theirLock and theirLock ~= player.UserId and refreshLock(from) then
			theirLock = nil
		end
		-- refreshLock can wait on a data store read, so check that both are still here before pairing them.
		-- Before (audit, 2026-12-19), a player could be paired with someone who left during that wait and
		-- stay stuck with a partner who would never come back.
		if from.Parent == nil or player.Parent == nil or session.closed or (other and other.closed) then
			return true
		end
		if value.accept == true and ((myLock and myLock ~= from.UserId) or (theirLock and theirLock ~= player.UserId)) then
			send(session, { type = "duoNote", text = "One of you is already locked with another partner this season." })
		elseif value.accept == true and data and fromData and other and not other.duoPartner and not session.duoPartner and not other.running and not session.running then
			session.duoInvites = {}
			other.duoInvites[player] = nil
			session.duoPartner, session.duoHost = from, false
			other.duoPartner, other.duoHost = player, true
			-- Confirmed partners stay together for the rest of the season (Earl, 2026-12-17).
			data.duoSeason.partnerId, data.duoSeason.partnerName = from.UserId, from.DisplayName
			fromData.duoSeason.partnerId, fromData.duoSeason.partnerName = player.UserId, player.DisplayName
			other.duoInvites = {} -- locked now: older invites from anyone else can't be accepted
			DuoQueue.leave(player)
			DuoQueue.leave(from)
			EchoQueue.leave(player) -- paired for Duo now: an Echo match must not pull either of them away
			EchoQueue.leave(from)
			task.spawn(DuoBoard.setSeen, player.UserId, from.UserId)
			task.spawn(DuoBoard.setSeen, from.UserId, player.UserId)
			sendDuoState(other)
		elseif value.accept == true and other and (other.running or session.running) then
			-- Not a no: one of them is mid-fight. Keep the invite so it can be accepted afterwards.
			session.duoInvites[from] = true
			local busy = if session.running then "You are" else from.DisplayName .. " is"
			send(session, { type = "duoNote", text = busy .. " still in a battle. Try again after it ends." })
		elseif other then
			send(other, { type = "duoNote", text = player.DisplayName .. " said no this time." })
		end
		sendDuoState(session)
	elseif action == "duoLeave" then
		if session.duoPartner and not session.running then
			unpair(session, player.DisplayName .. " left the Duo.")
		end
	elseif action == "startDuo" then
		local partner = session.duoPartner
		local other = if partner then sessions[partner] else nil
		if session.duoHost and other and other.duoPartner == player and not session.running and not other.running then
			task.spawn(runDuo, session, other)
		elseif session.duoHost and partner and other and other.running and not session.running then
			send(session, { type = "duoNote", text = partner.DisplayName .. " is still in another battle." })
		end
	elseif action == "duoQueue" then
		-- Toggle "find a partner from any server" (Earl, 2026-12-18).
		local data = PlayerData.get(player)
		if DuoQueue.isQueued(player) then
			DuoQueue.leave(player)
			send(session, { type = "duoNote", text = "Stopped looking for a partner." })
		elseif not data or not DuoTower.unlocked(data.stage, data.campaignDone) then
			return true
		elseif session.duoPartner then
			send(session, { type = "duoNote", text = "You already have a partner." })
		elseif session.running then
			-- A match would teleport them out of the fight.
			send(session, { type = "duoNote", text = "Finish your fight first, then look for a partner." })
		else
			local lockedId, lockedName = PlayerData.duoLockedPartner(data)
			if lockedId and not refreshLock(player) then
				send(session, { type = "duoNote", text = "You're locked with " .. (lockedName or "your partner") .. " until the season ends." })
			elseif player.Parent and not session.closed and not session.duoPartner and not session.running then
				-- (refreshLock waits on a save read: they may have left, paired up or started a fight meanwhile.
				-- Before, a player who left in that moment stayed in the queue as a ghost.)
				DuoQueue.join(player)
			end
		end
		sendDuoState(session)
	elseif action == "duoSignal" then
		DuoFight.signal(session, value, send :: any)
	elseif action == "duoRejoin" then
		task.spawn(duoReturn.answer, session :: any, value == true)
	elseif action == "duoBoard" then
		send(session, { type = "duoBoard", season = DuoBoard.season(), entries = DuoBoard.top(), endsIn = DuoTower.secondsLeft(os.time()), capsules = DuoTower.CAPSULE_RANKS })
	else
		return false
	end
	return true
end

-- One player may send at most 20 battle actions a second. Taps and auto never come close; this only stops a
-- cheat script from flooding the server.
local allowAction = require(script.Parent.RateLimit).new(20, 1)

-- IsFriendsWith asks Roblox's web service each time, so answers are kept for a few minutes per player pair.
local FRIEND_CHECK_SECONDS = 300
local friendCache: { [Player]: { [number]: { yes: boolean, at: number } } } = {}
local function isFriend(player: Player, other: Player): boolean
	local mine = friendCache[player]
	if not mine then
		mine = {}
		friendCache[player] = mine
	end
	local known = mine[other.UserId]
	local now = os.clock()
	if known and now - known.at < FRIEND_CHECK_SECONDS then
		return known.yes
	end
	local ok, yes = pcall(player.IsFriendsWith, player, other.UserId)
	if not ok then
		return if known then known.yes else false -- web call failed: keep the old answer, try again next time
	end
	mine[other.UserId] = { yes = yes, at = now }
	return yes
end
Players.PlayerRemoving:Connect(function(player)
	friendCache[player] = nil
	for _, mine in friendCache do
		mine[player.UserId] = nil
	end
end)

-- Moves an idle player who is in the hub to a fresh server, before Roblox's 20 minute kick.
local function moveIdleHub(session: Session)
	local player = session.player
	local data = PlayerData.get(player)
	if session.running or not data or PlayerData.needsTutorial(data) then
		return
	end
	if session.duoPartner or DuoQueue.isQueued(player) or Echo.isQueued(player) then
		session.idleMoveAt = math.max(session.idleMoveAt, os.clock() + IDLE_MOVE_RETRY) -- a match may be about to send them somewhere
		return
	end
	if os.clock() < session.idleMoveAt then
		return
	end
	session.running = true -- nothing else may start while the move is tried
	-- Farming that never started here (the hub was still loading) goes along to the next server.
	local farm: Rejoin.Farm = if session.resume then table.clone(session.resume) else { speed = session.speed, wins = 0 }
	farm.hops = nil
	Rejoin.send(player, farm)
	session.running = false
	session.idleMoveAt = os.clock() + IDLE_MOVE_RETRY
end

-- Farming goes on at the speed it had. 3x needs the Rift Pass, which can take a moment to load after a join.
local function resumeSpeed(session: Session, farm: Rejoin.Farm)
	local player = session.player
	local function pass(): boolean
		return player:GetAttribute("RiftPass") == true
	end
	session.speed = if farm.speed == 3 and not pass() then 2 else farm.speed
	send(session, { type = "auto", auto = true, speed = session.speed })
	if session.speed == farm.speed then
		return
	end
	local connection: RBXScriptConnection
	connection = player:GetAttributeChangedSignal("RiftPass"):Connect(function()
		if not pass() then
			return
		end
		connection:Disconnect()
		if session.speed == 2 and not session.closed and not session.inDuo and not session.inEcho then
			session.speed = 3
			send(session, { type = "auto", auto = session.auto, speed = 3 })
		end
	end)
end

-- The hub has loaded and can follow a fight: pick up farming after an idle rejoin, or offer a Duo return.
local function hubReady(session: Session)
	local player = session.player
	local farm = session.resume
	session.resume = nil
	local data = PlayerData.get(player)
	if not data or session.running then
		return
	end
	if farm and not PlayerData.needsTutorial(data) and Rejoin.outdated(farm) then
		-- Roblox put the player on a server running an older game version: look for a newer one.
		session.running = true -- nothing else may start while the move is tried
		task.spawn(function()
			if Rejoin.moveOn(player, farm) then
				return
			end
			session.running = false
			if session.closed then
				return
			end
			farm.version = nil -- no newer server found, so farm on this one
			session.resume = farm
			hubReady(session)
		end)
		return
	end
	if PlayerData.needsTutorial(data) then
		task.spawn(runTutorial, session)
	elseif farm and farm.stage and farm.chain and farm.stage <= math.min(data.stage, #Campaign) then
		-- Campaign auto replay / auto next stage carries on after an idle rejoin.
		session.auto = true
		session.campaignAuto = farm.chain
		resumeSpeed(session, farm)
		send(session, { type = "campaignAuto", value = farm.chain })
		task.spawn(runCampaign, session, farm.stage)
	elseif farm and farm.wins > 0 and BossChallenge.unlocked(data.stage, data.campaignDone) then
		session.auto = true
		session.replay = true
		resumeSpeed(session, farm)
		task.spawn(runBoss, session, farm.wins)
	elseif PlayerData.duoLockedPartner(data) then -- only a player with a Duo partner can have a fight to go back to
		local arrived: any = player:GetJoinData().TeleportData
		task.spawn(duoReturn.offer, session :: any, typeof(arrived) == "table" and arrived.duoRejoin == true)
	end
end

battleAction.OnServerEvent:Connect(function(player: Player, action: any, value: any)
	local session = sessions[player]
	if not session or typeof(action) ~= "string" then
		return
	end
	if not allowAction(player) then
		return
	end
	if action:sub(1, 3) == "duo" or action == "startDuo" then
		duoAction(session, action, value)
		return
	end
	if action:sub(1, 4) == "echo" then
		Echo.action(session, action)
		return
	end

	if action == "hello" then
		send(session, { type = "menu", auto = session.auto })
	elseif action == "ready" then -- the hub has loaded and can follow a fight
		hubReady(session)
	elseif action == "idle" then
		session.idle = value == true
		if session.idle then
			moveIdleHub(session)
		end
	elseif action == "start" then
		if session.running or typeof(value) ~= "number" then
			return
		end
		local index = math.floor(value)
		local data = PlayerData.get(player)
		-- Written as "not (in range)" so that NaN, which fails every comparison, is refused too.
		if not data or not (index >= 1 and index <= math.min(data.stage, #Campaign)) then
			return
		end
		task.spawn(runCampaign, session, index)
	elseif action == "startTower" then
		-- Always the next floor, so the client has nothing to choose.
		local data = PlayerData.get(player)
		if session.running or not data or not Tower.unlocked(data.stage, data.campaignDone) then
			return
		end
		task.spawn(runClimb, session, "tower", PlayerData.towerSeasonBest(data) + 1)
	elseif action == "startWinter" then
		-- value: "continue" = next floor of this run, "skip" = new run from half the best floor,
		-- anything else = new run from floor 1.
		local data = PlayerData.get(player)
		if session.running or not data or not PlayerData.winterOpen(data) then
			return
		end
		local event = Events.shown(os.time())
		if value ~= "continue" or not session.winterRun or session.winterRun.event ~= event then
			session.winterRun = EventTower.newRun(event, PlayerData.eventSave(data, event).best, value == "skip")
		end
		task.spawn(runClimb, session, "winter", (session.winterRun :: EventTower.Run).floor)
	elseif action == "startWeekly" then
		local data = PlayerData.get(player)
		if session.running or not data or not WeeklyChallenge.unlocked(data.stage, data.campaignDone) then
			return
		end
		task.spawn(runBattle, session, "weekly", WeeklyChallenge.weekOf(os.time()))
	elseif action == "startChallenge" then
		-- value: the team picked from today's pool, { Front = { 2 ids }, Back = { 3 ids } }. Always today's challenge.
		-- Locked once today's reward is claimed. The pick is copied, so the client's table is never kept.
		local data = PlayerData.get(player)
		local today = Dailies.dayNumber(os.time())
		if session.running or not data or PlayerData.needsTutorial(data) or not DailyChallenge.canPlay(DailyRewards.save(player, data), today) then
			return
		end
		local _, daily = DailyChallenge.forDay(today)
		if not DailyChallenge.validPick(daily, value) then
			return
		end
		local team: Rules.Layout = DailyChallenge.normalize(value) -- a copy, with each row in the order the list was checked in
		task.spawn(runBattle, session, "dailyChallenge", today, nil, team)
	elseif action == "weeklyBoard" then
		local friends = {}
		for _, other in Players:GetPlayers() do
			if other ~= player and isFriend(player, other) then
				table.insert(friends, other.UserId)
			end
		end
		table.insert(friends, player.UserId)
		send(session, {
			type = "weeklyBoard",
			week = WeeklyBoard.week(),
			entries = WeeklyBoard.top(),
			friends = WeeklyBoard.friends(friends),
			endsIn = WeeklyChallenge.secondsLeft(os.time()),
		})
	elseif action == "startBoss" then
		local data = PlayerData.get(player)
		if session.running or not data or not BossChallenge.unlocked(data.stage, data.campaignDone) then
			return
		end
		task.spawn(runBoss, session)
	elseif action == "setReplay" then
		if typeof(value) ~= "boolean" then
			return
		end
		session.replay = value
		if value then
			session.auto = true
			clearFocus(session)
			send(session, { type = "auto", auto = true })
			if session.waitingFor then
				session.choiceSignal:Fire(nil)
			end
		end
	elseif action == "setCampaignAuto" then
		-- "replay" (Auto retry), "next" (Auto next), "both" or false. Turning one on turns Auto on too.
		if value ~= "replay" and value ~= "next" and value ~= "both" and value ~= false then
			return
		end
		session.campaignAuto = value or nil
		if value and not session.auto then
			session.auto = true
			clearFocus(session)
			send(session, { type = "auto", auto = true })
			if session.waitingFor then
				session.choiceSignal:Fire(nil)
			end
		end
	elseif action == "focus" then
		if value ~= nil and not session.auto and session.aim and session.aim(value) then
			send(session, { type = "focus", unit = value })
		end
	elseif action == "guideNext" then
		if typeof(value) == "string" and session.waitingFor == "guide:" .. value then
			session.choiceSignal:Fire(nil)
		end
	elseif action == "choose" then
		-- Only accept a choice for the hero we are waiting on; the engine re-checks it is ready.
		if not session.waitingFor or session.waitingFor:sub(1, 6) == "guide:" or typeof(value) ~= "number" then
			return
		end
		local choice = math.floor(value)
		-- Written as "not (in range)" so NaN is refused too.
		if not (choice >= 0 and choice <= MAX_ABILITIES) then
			return
		end
		session.choiceSignal:Fire(choice)
	elseif action == "endBattle" then
		session.replay = false
		if session.campaignAuto then
			session.campaignAuto = nil
			send(session, { type = "campaignAuto", value = false }) -- not every fight's end message reaches the switches
		end
		if session.running and not session.quit then
			session.quit = true
			if session.waitingFor then
				session.choiceSignal:Fire(nil)
			end
			-- In Duo the partner may be the one choosing: don't make the end wait for their timer.
			local partner = if session.inDuo and session.duoPartner then sessions[session.duoPartner] else nil
			if partner and partner.waitingFor then
				partner.choiceSignal:Fire(nil)
			end
		end
	elseif action == "setSpeed" then
		-- 3x is a Rift Pass perk (ShopService sets the attribute). Not in Duo, where the partner shares the speed.
		-- Echo Duels lock speed at 1x: both players watch the same fight.
		if session.inEcho then
			return
		end
		if session.inDuo then
			DuoFight.setSpeed(session, value, send :: any)
		end
		if value == 1 or value == 2 or (value == 3 and player:GetAttribute("RiftPass") == true and not session.inDuo) then
			session.speed = value
		end
	elseif action == "tipHold" then
		-- Only solo fights wait: Duo and Echo Duels are shared with another player.
		if typeof(value) ~= "boolean" or session.inDuo or session.inEcho then
			return
		end
		session.tipHold = if value and session.running then os.clock() + TIP_HOLD_MAX else nil
	elseif action == "setAuto" then
		if typeof(value) ~= "boolean" then
			return
		end
		session.auto = value
		if value then
			clearFocus(session)
		end
		if value and session.waitingFor then
			session.choiceSignal:Fire(nil) -- auto takes this turn
		end
	end
end)

-- Hands out the mystery capsules a player earned in recently finished seasons (top 50).
-- A season counts as checked only once its board could be read.
local function checkCapsules(player: Player)
	local data = PlayerData.wait(player)
	if not data then
		return
	end
	local caps = data.duoCapsules
	local last = DuoTower.season(os.time()) - 1
	for season = math.max(caps.checked + 1, last - DuoTower.CAPSULE_LOOKBACK + 1, 1), last do
		local rank = DuoBoard.capsuleRank(player.UserId, season)
		if rank == nil or not player.Parent then
			return -- try again next time they join
		end
		if rank > 0 and not table.find(caps.seasons, season) then
			table.insert(caps.seasons, season)
			local session = sessions[player]
			if session then
				send(session, { type = "duoNote", text = string.format("You placed #%d in Duo Tower season %d and earned a mystery capsule!", rank, season) })
			end
		end
		caps.checked = season
	end
end

-- Pays the weekly challenge reward for the last finished weeks (looks back 2 weeks at most).
-- A week counts as paid only once its board could be read.
local function checkWeekly(player: Player)
	local data = PlayerData.wait(player)
	if not data then
		return
	end
	local last = WeeklyChallenge.weekOf(os.time()) - 1
	for week = math.max(data.weekly.paid + 1, last - 1, 1), last do
		local rank, total = WeeklyBoard.placement(player.UserId, week)
		if rank == nil or not player.Parent then
			return -- try again next time they join
		end
		local gems = WeeklyChallenge.reward(rank, total)
		if gems > 0 then
			data.gems += gems
			Analytics:earned(player, data, "gems", gems, "Gameplay", "weeklyChallenge")
			local session = sessions[player]
			if session then
				send(session, { type = "duoNote", text = string.format("Weekly Challenge %d: you placed #%d and earned %d gems!", week, rank, gems) })
			end
		end
		data.weekly.paid = week
	end
end

local function onPlayerAdded(player: Player)
	task.spawn(checkCapsules, player)
	task.spawn(function()
		PlayerData.wait(player)
		refreshLock(player)
		DuoQueue.arrived(player) -- matched from another server: their partner's invite is waiting
	end)
	task.spawn(checkWeekly, player)
	sessions[player] = {
		player = player,
		auto = false,
		speed = 1,
		running = false,
		waitingFor = nil,
		quit = false,
		replay = false,
		replayWins = 0,
		campaignAuto = nil,
		idle = false,
		idleMoveAt = os.clock() + IDLE_MOVE_AFTER,
		resume = Rejoin.arrived(player),
		choiceSignal = Instance.new("BindableEvent"),
		closed = false,
		waitToken = nil,
		duoPartner = nil,
		duoHost = false,
		inDuo = false,
		duoInvites = {},
		winterRun = nil,
		inEcho = false,
		echoOpponent = nil,
	}
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	local leaving = PlayerData.get(player)
	if leaving then
		task.spawn(DuoBoard.setSeen, player.UserId, leaving.duoSeason.partnerId or 0)
	end
	local session = sessions[player]
	if session then
		session.closed = true
		clearFocus(session)
		Echo.left(session)
		-- A partner who leaves mid-fight is played by auto; the pair splits up when the fight ends.
		if session.duoPartner and not session.inDuo then
			unpair(session, player.DisplayName .. " left the game.")
		elseif session.duoPartner then
			local partner = sessions[session.duoPartner :: Player]
			if partner then
				task.spawn(duoReturn.left, player.UserId)
				send(partner, { type = "duoNote", text = player.DisplayName .. " left. Auto plays their heroes until they come back." })
			end
		end
		session.choiceSignal:Fire(nil)
		-- Destroy it a moment later: with deferred events, destroying it right away could drop the Fire above,
		-- and a Duo or Echo fight waiting on this player's choice would never wake up for the partner.
		local signal = session.choiceSignal
		task.delay(1, function()
			signal:Destroy()
		end)
		sessions[player] = nil
		for _, other in sessions do
			if other.duoInvites[player] then
				other.duoInvites[player] = nil
				send(other, { type = "duoNote", text = player.DisplayName .. " left the game, so you can't join them." })
				task.spawn(sendDuoState, other) -- takes the Join button away
			end
		end
	end
end)

Echo.start()

-- Duo matchmaking: the host stays, the guest gets an invite from them and confirms with Join.
DuoQueue.setHandlers(function(host: Player, guest: Player)
	local hs, gs = sessions[host], sessions[guest]
	for _ = 1, 20 do -- a player who just arrived may still be loading
		if hs and gs and PlayerData.get(guest) then
			break
		end
		task.wait(0.5)
		hs, gs = sessions[host], sessions[guest]
	end
	if not hs or not gs or hs.duoPartner or gs.duoPartner then
		if hs then
			send(hs, { type = "duoNote", text = "The match fell through. Tap Find a partner to look again." })
		end
		-- The guest travelled here for this match: tell them too, unless they already have a partner.
		if gs and not gs.duoPartner then
			send(gs, { type = "duoNote", text = "The match fell through. Tap Find a partner to look again." })
		end
		return
	end
	gs.duoInvites[host] = true
	send(hs, { type = "duoNote", text = "Matched with " .. guest.DisplayName .. ". Waiting for them to tap Join." })
	send(gs, { type = "duoNote", text = host.DisplayName .. " wants to climb with you. Tap Join to team up for the season." })
	sendDuoState(hs)
	sendDuoState(gs)
end, function(player: Player, text: string)
	local session = sessions[player]
	if session then
		send(session, { type = "duoNote", text = text })
		sendDuoState(session)
	end
end)
DuoQueue.start()
