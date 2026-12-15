--!strict
-- Runs campaign and Tower battles on the server (D-069). The client only animates and sends choices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleEngine = require(Shared:WaitForChild("Combat"):WaitForChild("BattleEngine"))
local Progression = Shared:WaitForChild("Progression")
local Campaign = require(Progression:WaitForChild("Campaign"))
local Config = require(Progression:WaitForChild("Config"))
local Tower = require(Progression:WaitForChild("Tower"))
local Rules = require(Progression:WaitForChild("Rules"))
local PlayerData = require(script.Parent.PlayerData)

local TURN_START_DELAY = 0.45
local ACTION_DELAY = 0.9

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
	choiceSignal: BindableEvent,
	closed: boolean,
}

local sessions: { [Player]: Session } = {}

local function send(session: Session, message: { [string]: any })
	if not session.closed then
		battleEvent:FireClient(session.player, message)
	end
end

-- mode is "campaign" or "tower"; index is the stage or floor.
local function runBattle(session: Session, mode: string, index: number)
	local data = PlayerData.get(session.player)
	if not data then
		return
	end
	local tower = mode == "tower"
	local floor = if tower then Tower.floor(index) else nil
	local stage: any = floor or Campaign[index]
	local slots = Config.teamSlots(Rules.playerLevel(data.xp))
	if not Rules.validTeam(data.team, data.heroes, slots) then
		data.team = Rules.autoFill(data.heroes, slots)
	end
	local team = if tower then PlayerData.towerTeam(data) else data.team
	if not Rules.validTeam(team, data.heroes, slots) then
		team = data.team
	end
	local heroMult = {}
	for id, hero in data.heroes do
		heroMult[id] = Rules.multiplier(hero)
	end
	local battle = BattleEngine.new(team, stage.enemies, {
		heroMult = heroMult,
		enemyScale = stage.scale,
		enemyHpScale = stage.hpScale,
		rule = if floor and floor.rule then floor.rule.id else nil,
	})

	session.running = true
	session.quit = false
	send(session, {
		type = "start",
		mode = mode,
		fight = index,
		name = if tower then "Tower " .. stage.name else "Stage " .. stage.name,
		info = if floor and floor.rule then floor.rule.text else "",
		state = battle:snapshot(),
		auto = session.auto,
	})
	task.wait(0.8)

	while not session.closed do
		local events, canAct = battle:startTurn()
		send(session, { type = "turn", events = events, state = battle:snapshot() })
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
				send(session, { type = "action", events = actionEvents, state = battle:snapshot() })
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
			if result == "win" and current then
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
			end
			send(session, {
				type = "end",
				result = result,
				mode = mode,
				fight = index,
				rewards = rewards,
				firstClear = firstClear,
				turns = battle.round,
				hitLimit = result == "lose" and battle.round > BattleEngine.Tuning.SAFETY_ROUND_LIMIT,
			})
			break
		end
	end
	session.running = false
end

battleAction.OnServerEvent:Connect(function(player: Player, action: any, value: any)
	local session = sessions[player]
	if not session or typeof(action) ~= "string" then
		return
	end

	if action == "hello" then
		send(session, { type = "menu", auto = session.auto })
	elseif action == "start" then
		if session.running or typeof(value) ~= "number" then
			return
		end
		local index = math.floor(value)
		local data = PlayerData.get(player)
		if not data or index < 1 or index > math.min(data.stage, #Campaign) then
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
	elseif action == "choose" then
		-- Only accept a choice for the hero we are waiting on; the engine re-checks it is ready.
		if not session.waitingFor or typeof(value) ~= "number" then
			return
		end
		local choice = math.floor(value)
		if choice < 0 or choice > 3 then
			return
		end
		session.choiceSignal:Fire(choice)
	elseif action == "endBattle" then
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

