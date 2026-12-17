--!strict
-- Runs campaign, Tower and boss battles on the server (D-069). The client only animates and sends choices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleEngine = require(Shared:WaitForChild("Combat"):WaitForChild("BattleEngine"))
local BattleStats = require(Shared:WaitForChild("Combat"):WaitForChild("BattleStats"))
local Progression = Shared:WaitForChild("Progression")
local Afk = require(Progression:WaitForChild("Afk"))
local Campaign = require(Progression:WaitForChild("Campaign"))
local Config = require(Progression:WaitForChild("Config"))
local Tower = require(Progression:WaitForChild("Tower"))
local BossChallenge = require(Progression:WaitForChild("BossChallenge"))
local Rules = require(Progression:WaitForChild("Rules"))
local Tutorial = require(Progression:WaitForChild("Tutorial"))
local PlayerData = require(script.Parent.PlayerData)
local Rejoin = require(script.Parent.Rejoin)

local BATTLE_START_DELAY = 0.8
local TURN_START_DELAY = 0.45
local ACTION_DELAY = 0.9
local REPLAY_DELAY = 1.5 -- pause between two boss fights on auto replay

local rng = Random.new()

local remotes = Instance.new("Folder")
remotes.Name = "RiftfallRemotes"
local battleEvent = Instance.new("RemoteEvent")
battleEvent.Name = "BattleEvent" -- server -> client
battleEvent.Parent = remotes
local battleAction = Instance.new("RemoteEvent")
battleAction.Name = "BattleAction" -- client -> server
battleAction.Parent = remotes
remotes.Parent = ReplicatedStorage

type Session = {
	player: Player,
	auto: boolean,
	speed: number,
	running: boolean,
	waitingFor: string?,
	quit: boolean, -- the player pressed End Battle
	replay: boolean, -- fight the boss again after every win
	replayWins: number, -- wins in a row on auto replay
	idle: boolean, -- no input for a long time, so rejoin after this fight
	resume: Rejoin.Farm?, -- farming to pick up again after a rejoin
	choiceSignal: BindableEvent,
	closed: boolean,
}

local sessions: { [Player]: Session } = {}

local function send(session: Session, message: { [string]: any })
	if not session.closed then
		battleEvent:FireClient(session.player, message)
	end
end

-- Pays one boss win. Returns the rewards, with the shard roll.
local function payBoss(data: PlayerData.Data): { [string]: any }
	local pay = if data.bossWins == 0 then BossChallenge.FIRST_WIN else BossChallenge.REWARDS
	data.bossWins += 1
	data.gold += pay.gold
	data.xp += pay.xp
	data.cores += pay.cores
	data.gems += pay.gems
	local rewards: { [string]: any } = table.clone(pay) :: any
	if rng:NextNumber(0, 100) < BossChallenge.SHARD_CHANCE then
		rewards.shard = true
		data.shards += 1
		if data.shards >= BossChallenge.SHARDS_NEEDED then
			data.shards -= BossChallenge.SHARDS_NEEDED
			local id = BossChallenge.SHARD_HERO
			local owned = data.heroes[id]
			rewards.unlocked = if owned then "copy" else "new"
			if owned then
				owned.dupes += 1
			else
				data.heroes[id] = { level = 1, stars = 1, dupes = 0, goldSpent = 0, coresSpent = 0 }
			end
		end
	end
	return rewards
end

-- mode is "campaign", "tower" or "boss"; index is the stage or floor.
-- Returns the result, or nil if the player left the game.
local function runBattle(session: Session, mode: string, index: number, again: boolean?): string?
	local data = PlayerData.get(session.player)
	if not data then
		return nil
	end
	local tower = mode == "tower"
	local boss = mode == "boss"
	local floor = if tower then Tower.floor(index) else nil
	local stage: any = if boss then { name = BossChallenge.NAME, enemies = BossChallenge.ENEMIES } else floor or Campaign[index]
	local slots = Config.teamSlots(Rules.playerLevel(data.xp))
	if not Rules.validTeam(data.team, data.heroes, slots) then
		data.team = Rules.autoFill(data.heroes, slots)
	end
	local team = if boss then PlayerData.modeTeam(data, "bossTeam") elseif tower then PlayerData.modeTeam(data, "towerTeam") else data.team
	if not Rules.validTeam(team, data.heroes, slots) then
		team = data.team
	end
	if floor and Tower.teamProblem(floor, team) then
		return nil -- the Tower screen explains why
	end
	local heroMult = {}
	for id, hero in data.heroes do
		heroMult[id] = Rules.multiplier(hero)
	end
	local ruleIds, ruleNames = {}, {}
	for _, rule in if floor then floor.rules else {} do
		table.insert(ruleIds, rule.id)
		table.insert(ruleNames, rule.name)
	end
	local battle = BattleEngine.new(team, stage.enemies, {
		heroMult = heroMult,
		enemyScale = stage.scale,
		enemyHpScale = stage.hpScale,
		rules = ruleIds,
	})
	local stats = BattleStats.new(battle)
	-- Seconds this fight takes at normal speed, without the time a player spends choosing.
	local length = BATTLE_START_DELAY

	session.running = true
	PlayerData.setFighting(session.player, true)
	session.quit = false
	-- There is room for one rule in full. Two rules show their names.
	local info = if floor and #floor.rules == 1 then floor.rules[1].text else table.concat(ruleNames, " + ")
	if boss then
		info = string.format("Shards %d/%d", data.shards, BossChallenge.SHARDS_NEEDED)
		if session.replayWins > 0 then
			info ..= string.format("   Replay wins %d", session.replayWins)
		end
	end
	send(session, {
		type = "start",
		mode = mode,
		fight = index,
		name = if boss then stage.name elseif tower then "Tower " .. stage.name else "Stage " .. stage.name,
		info = info,
		replay = session.replay,
		again = again, -- auto replay started this one
		state = battle:snapshot(),
		auto = session.auto,
	})
	task.wait(BATTLE_START_DELAY)

	local final: string? = nil
	while not session.closed do
		local events, canAct = battle:startTurn()
		stats:record(events)
		send(session, { type = "turn", events = events, state = battle:snapshot() })
		length += TURN_START_DELAY
		task.wait(TURN_START_DELAY / session.speed)

		if canAct and not session.quit then
			local choice: number? = nil
			if battle:needsChoice(session.auto) then
				local unit = battle.current :: BattleEngine.Unit
				session.waitingFor = unit.id
				send(session, { type = "await", unit = unit.id, ready = battle:readyAbilities(unit) })
				choice = session.choiceSignal.Event:Wait()
				session.waitingFor = nil
				if session.closed then
					break
				end
			end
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
			-- Placeholder reward rule: gold, XP and cores on every win; gems only on the first clear.
			-- A Tower floor can only be won once, so it always pays in full.
			local rewards = nil
			local firstClear = false
			local current = PlayerData.get(session.player)
			if result == "win" and current and boss then
				firstClear = current.bossWins == 0
				rewards = payBoss(current)
			elseif result == "win" and current then
				firstClear = if tower then index == current.towerBest + 1 else index == current.stage and not current.campaignDone
				local r = stage.rewards
				rewards = { gold = r.gold, xp = r.xp, cores = r.cores, gems = if firstClear then r.gems else 0 }
				current.gold += rewards.gold
				current.xp += rewards.xp
				current.cores += rewards.cores
				current.gems += rewards.gems
				if firstClear and tower then
					current.towerBest = index
				elseif firstClear then
					if current.stage < #Campaign then
						current.stage += 1
					else
						current.campaignDone = true
					end
				end
				if not tower then
					Afk.record(current.afk, PlayerData.highestCleared(current), index, length)
				end
			end
			final = result
			if boss then
				if result ~= "win" then
					session.replay = false -- the same team would only lose again
				end
				session.replayWins = if session.replay then session.replayWins + 1 else 0
			end
			send(session, {
				type = "end",
				replay = boss and session.replay,
				replayWins = session.replayWins,
				result = result,
				mode = mode,
				fight = index,
				rewards = rewards,
				firstClear = firstClear,
				turns = battle.round,
				hitLimit = result == "lose" and battle.round > battle.roundLimit,
				stats = stats:summary(), -- no screen shows these yet
			})
			break
		end
	end
	session.running = false
	PlayerData.setFighting(session.player, false)
	return final
end

-- Fights the boss, again and again while auto replay is on and the team keeps winning.
local function runBoss(session: Session, wins: number?)
	session.replayWins = wins or 0
	local again = false
	while runBattle(session, "boss", 1, again) == "win" and session.replay do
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

-- The guided first battle. It stops at each lesson until the player taps on.
local function runTutorial(session: Session)
	local battle = BattleEngine.new(Tutorial.TEAM, Tutorial.ENEMIES, {
		enemyScale = Tutorial.ENEMY_SCALE,
		enemyHpScale = Tutorial.ENEMY_HP_SCALE,
	})
	session.running = true
	PlayerData.setFighting(session.player, true)
	session.quit = false
	send(session, { type = "start", mode = "tutorial", name = Tutorial.NAME, info = "", state = battle:snapshot() })
	task.wait(0.8)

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
	lesson("hello")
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
						ready = if only > 0 then { only } else {}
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

battleAction.OnServerEvent:Connect(function(player: Player, action: any, value: any)
	local session = sessions[player]
	if not session or typeof(action) ~= "string" then
		return
	end

	if action == "hello" then
		send(session, { type = "menu", auto = session.auto })
	elseif action == "ready" then -- the hub has loaded and can follow a fight
		local farm = session.resume
		session.resume = nil
		local data = PlayerData.get(player)
		if not data or session.running then
			return
		end
		if PlayerData.needsTutorial(data) then
			task.spawn(runTutorial, session)
		elseif farm and BossChallenge.unlocked(data.stage, data.campaignDone) then
			session.auto = true
			session.replay = true
			session.speed = farm.speed
			send(session, { type = "auto", auto = true, speed = farm.speed })
			task.spawn(runBoss, session, farm.wins)
		end
	elseif action == "idle" then
		session.idle = value == true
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
		task.spawn(runBattle, session, "campaign", index)
	elseif action == "startTower" then
		-- Always the next floor, so the client has nothing to choose.
		local data = PlayerData.get(player)
		if session.running or not data or not Tower.unlocked(data.stage, data.campaignDone) then
			return
		end
		task.spawn(runBattle, session, "tower", data.towerBest + 1)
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
			send(session, { type = "auto", auto = true })
			if session.waitingFor then
				session.choiceSignal:Fire(nil)
			end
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
		if choice < 0 or choice > 3 then
			return
		end
		session.choiceSignal:Fire(choice)
	elseif action == "endBattle" then
		session.replay = false
		if session.running and not session.quit then
			session.quit = true
			if session.waitingFor then
				session.choiceSignal:Fire(nil)
			end
		end
	elseif action == "setSpeed" then
		if value == 1 or value == 2 then
			session.speed = value
		end
	elseif action == "setAuto" then
		if typeof(value) ~= "boolean" then
			return
		end
		session.auto = value
		if value and session.waitingFor then
			session.choiceSignal:Fire(nil) -- auto takes this turn
		end
	end
end)

local function onPlayerAdded(player: Player)
	sessions[player] = {
		player = player,
		auto = false,
		speed = 1,
		running = false,
		waitingFor = nil,
		quit = false,
		replay = false,
		replayWins = 0,
		idle = false,
		resume = Rejoin.arrived(player),
		choiceSignal = Instance.new("BindableEvent"),
		closed = false,
	}
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	if session then
		session.closed = true
		session.choiceSignal:Fire(nil)
		session.choiceSignal:Destroy()
		sessions[player] = nil
	end
end)

