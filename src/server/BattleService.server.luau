--!strict
-- Runs combat-test battles on the server (D-069). The client only animates and sends choices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat")
local BattleEngine = require(Combat:WaitForChild("BattleEngine"))
local FightData = require(Combat:WaitForChild("FightData"))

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
	unlocked: number,
	running: boolean,
	waitingFor: string?,
	choiceSignal: BindableEvent,
	closed: boolean,
}

local sessions: { [Player]: Session } = {}

local function send(session: Session, message: { [string]: any })
	if not session.closed then
		battleEvent:FireClient(session.player, message)
	end
end

local function runBattle(session: Session, fightIndex: number)
	local fight = FightData[fightIndex]
	local battle = BattleEngine.new(fight.team, fight.enemies)
	session.running = true
	send(session, {
		type = "start",
		fight = fightIndex,
		name = fight.name,
		info = fight.info,
		state = battle:snapshot(),
		auto = session.auto,
	})
	task.wait(0.8)

	while not session.closed do
		local events, canAct = battle:startTurn()
		send(session, { type = "turn", events = events, state = battle:snapshot() })
		task.wait(TURN_START_DELAY / session.speed)

		if canAct then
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
			local actionEvents = battle:resolveAction(choice)
			send(session, { type = "action", events = actionEvents, state = battle:snapshot() })
			task.wait(ACTION_DELAY / session.speed)
		end

		local result = battle:endTurn()
		if result then
			if result == "win" and fightIndex == session.unlocked and fightIndex < #FightData then
				session.unlocked += 1
			end
			send(session, {
				type = "end",
				result = result,
				fight = fightIndex,
				unlocked = session.unlocked,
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
		send(session, { type = "menu", unlocked = session.unlocked, fights = #FightData, auto = session.auto })
	elseif action == "start" then
		if session.running or typeof(value) ~= "number" then
			return
		end
		local index = math.floor(value)
		if index < 1 or index > session.unlocked then
			return
		end
		task.spawn(runBattle, session, index)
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
		unlocked = 1,
		running = false,
		waitingFor = nil,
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
