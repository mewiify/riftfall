--!strict
-- Echo Duels (live PvP, planned for update 1). Runs a duel between two players on the server (D-069).
-- Two players fight with their own heroes at equal stats (D-052). Each picks for their own heroes
-- with a 10 second timer, then auto picks. Player A's heroes are side P in the engine; player B
-- sees everything mirrored, so their own heroes are always on the left.
-- OFF by default: EchoDuels.ENABLED (Studio test switch: EchoDuels.STUDIO_ENABLED).
-- Matchmaking: EchoQueue.luau. BattleService owns the player sessions and hands them in.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleEngine = require(Shared:WaitForChild("Combat"):WaitForChild("BattleEngine"))
local Progression = Shared:WaitForChild("Progression")
local Config = require(Progression:WaitForChild("Config"))
local Rules = require(Progression:WaitForChild("Rules"))
local Evolution = require(Progression:WaitForChild("Evolution"))
local Tower = require(Progression:WaitForChild("Tower"))
local EchoDuels = require(Progression:WaitForChild("EchoDuels"))
local PlayerData = require(script.Parent.PlayerData)
local EchoQueue = require(script.Parent.EchoQueue)
local CodexCredit = require(script.Parent.CodexCredit)

local EchoDuel = {}

-- The parts of BattleService's player session a duel uses.
export type Session = {
	player: Player,
	auto: boolean,
	speed: number,
	running: boolean,
	waitingFor: string?,
	quit: boolean,
	choiceSignal: BindableEvent,
	closed: boolean,
	waitToken: {}?,
	duoPartner: Player?,
	inEcho: boolean,
	echoOpponent: Player?,
	codexUnits: { [string]: boolean }?, -- this player's own heroes, so only their combos pay them
}

export type Deps = {
	sessions: { [Player]: Session },
	send: (Session, { [string]: any }) -> (),
	delays: { start: number, turn: number, action: number },
}

local echoOn = EchoDuels.isOn(RunService:IsStudio())

function EchoDuel.new(deps: Deps)
	local sessions, send = deps.sessions, deps.send
	local BATTLE_START_DELAY, TURN_START_DELAY, ACTION_DELAY = deps.delays.start, deps.delays.turn, deps.delays.action


	local function echoTeam(data: PlayerData.Data): Rules.Layout?
		local slots = Config.teamSlots(Rules.playerLevel(data.xp))
		if Rules.validTeam(data.team, data.heroes, slots) then
			return data.team
		end
		return nil
	end

	local function echoUnlocked(data: PlayerData.Data): boolean
		return Tower.unlocked(data.stage, data.campaignDone)
	end

	-- Player B's view: sides swapped, so the client draws their heroes on the left.
	local function mirrored(state: { [string]: any }): { [string]: any }
		local copy = table.clone(state)
		copy.units = {}
		for _, u in state.units do
			local v = table.clone(u)
			v.side = if u.side == "P" then "E" else "P"
			table.insert(copy.units, v)
		end
		return copy
	end

	local FLIP_RESULT = { win = "lose", lose = "win", draw = "draw" } :: { [string]: string }

	local function sendEchoState(session: Session, note: string?)
		send(session, { type = "echoState", on = echoOn, queued = EchoQueue.isQueued(session.player), note = note })
	end

	-- The duel can't start. In a duel server (reserved for this one match) there is nothing else to do,
	-- so the players are sent back to a normal server instead of being left there.
	local function fallThrough(list: { Session }, note: string)
		for _, s in list do
			if not s.closed and not s.running then
				sendEchoState(s, note)
				if EchoQueue.isDuelServer() then
					EchoQueue.sendHome(s.player)
				end
			end
		end
	end

	local function runEcho(a: Session, b: Session)
		if a.running or b.running or a.closed or b.closed then
			fallThrough({ a, b }, "The match fell through. Queue again.")
			return
		end
		local dataA, dataB = PlayerData.wait(a.player), PlayerData.wait(b.player)
		if not dataA or not dataB then
			fallThrough({ a, b }, "The match fell through. Queue again.")
			return
		end
		local teamA, teamB = echoTeam(dataA), echoTeam(dataB)
		if not teamA or not teamB then
			fallThrough({ a, b }, "A team wasn't ready. Queue again.")
			return
		end
		local battle = BattleEngine.new(teamA :: Rules.Layout, teamB :: Rules.Layout, {
			pvp = {
				roundLimit = EchoDuels.ROUND_LIMIT,
				limitRule = EchoDuels.LIMIT_RULE,
				suddenDeathRound = EchoDuels.SUDDEN_DEATH_ROUND,
				suddenDeathStep = EchoDuels.SUDDEN_DEATH_STEP,
			},
			heroMult = EchoDuels.mults(teamA :: Rules.Layout),
			enemyMult = EchoDuels.mults(teamB :: Rules.Layout),
			-- Evolutions work in PvP too (Earl, 2026-12-17): each player's chosen paths.
			heroEvo = Evolution.choices(dataA.heroes),
			enemyEvo = Evolution.choices(dataB.heroes),
		})
		local players = { a, b } -- index 1 plays side P, index 2 side E
		local function view(i: number, state: { [string]: any }): { [string]: any }
			return if i == 1 then state else mirrored(state)
		end
		local function both(kind: string, events: { any }?)
			local state = battle:snapshot()
			for i, s in players do
				send(s, { type = kind, events = events, state = view(i, state) })
			end
		end
		local timeouts = { 0, 0 }

		for i, s in players do
			s.running = true
			s.inEcho = true
			s.quit = false
			s.speed = 1 -- both players watch the same fight at the same pace
			s.echoOpponent = players[3 - i].player
			-- Player 1's heroes are side P, player 2's side E (the view is mirrored for them only).
			s.codexUnits = CodexCredit.unitsOf(battle, if i == 1 then "P" else "E", 1)
			PlayerData.setFighting(s.player, true)
			send(s, {
				type = "start",
				mode = "echo",
				fight = 0,
				name = "Echo Duel",
				info = "vs " .. players[3 - i].player.DisplayName,
				partner = players[3 - i].player.DisplayName,
				state = view(i, battle:snapshot()),
				auto = s.auto,
			})
		end
		task.wait(BATTLE_START_DELAY)

		local result: string? = nil
		local quitter: number? = nil
		while true do
			local events, canAct = battle:startTurn()
			both("turn", events)
			task.wait(TURN_START_DELAY)

			if a.quit or b.quit then
				quitter = if a.quit then 1 else 2
				break
			end
			if canAct then
				local choice: number? = nil
				local unit = battle.current :: BattleEngine.Unit
				local side = if unit.side == "P" then 1 else 2
				local owner, watcher = players[side], players[3 - side]
				-- A player who left, or let the timer run out too often, is played by auto.
				local away = owner.closed or timeouts[side] >= EchoDuels.MAX_TIMEOUTS
				if not away and battle:needsChoice(owner.auto) then
					local token = {}
					local timedOut = false
					owner.waitToken = token
					owner.waitingFor = unit.id
					send(owner, { type = "await", unit = unit.id, ready = battle:readyAbilities(unit), seconds = EchoDuels.TURN_SECONDS })
					send(watcher, { type = "partnerTurn", unit = unit.id, seconds = EchoDuels.TURN_SECONDS })
					task.delay(EchoDuels.TURN_SECONDS, function()
						if owner.waitToken == token then
							timedOut = true
							owner.choiceSignal:Fire(nil) -- time is up: auto picks
						end
					end)
					choice = owner.choiceSignal.Event:Wait()
					owner.waitToken = nil
					owner.waitingFor = nil
					timeouts[side] = if timedOut then timeouts[side] + 1 else 0
				end
				if a.quit or b.quit then
					quitter = if a.quit then 1 else 2
					break
				end
				both("action", battle:resolveAction(choice))
				task.wait(ACTION_DELAY)
			end

			result = battle:endTurn()
			if result then
				break
			end
		end

		for i, s in players do
			local mine: string
			if quitter then
				mine = if quitter == i then "lose" else "win" -- End Battle in a duel = forfeit
			else
				mine = if i == 1 then result or "draw" else FLIP_RESULT[result or "draw"]
			end
			send(s, {
				type = "end",
				result = mine,
				mode = "echo",
				fight = 0,
				turns = battle.round,
				forfeit = quitter ~= nil,
				hitLimit = battle.round > battle.roundLimit,
			})
			s.running = false
			s.inEcho = false
			s.echoOpponent = nil
			s.codexUnits = nil
			PlayerData.setFighting(s.player, false)
		end
		if EchoQueue.isDuelServer() then
			task.wait(4) -- let them see the result
			for _, s in players do
				if not s.closed then
					EchoQueue.sendHome(s.player)
				end
			end
		else
			for _, s in players do
				sendEchoState(s)
			end
		end
	end

	local function echoAction(session: Session, action: string)
		local player = session.player
		if not echoOn then
			send(session, { type = "echoState", on = false })
			return
		end
		if action == "echoState" then
			sendEchoState(session)
		elseif action == "echoJoin" then
			local data = PlayerData.get(player)
			if session.running or session.duoPartner or not data then
				sendEchoState(session, "Finish what you're doing first.")
			elseif not echoUnlocked(data) then
				sendEchoState(session, "Echo Duels opens with the Tower.")
			elseif not echoTeam(data) then
				sendEchoState(session, "Set up your team first.")
			else
				EchoQueue.join(player)
				sendEchoState(session)
			end
		elseif action == "echoLeave" then
			EchoQueue.leave(player)
			sendEchoState(session)
		end
	end

	EchoQueue.setHandlers(function(pa: Player, pb: Player)
		local sa, sb = sessions[pa], sessions[pb]
		if sa and sb then
			runEcho(sa, sb)
		else
			-- One of them left before the duel began.
			local here = sa or sb
			if here then
				fallThrough({ here }, "Your opponent left. Queue again.")
			end
		end
	end, function(p: Player, text: string)
		local s = sessions[p]
		if s then
			sendEchoState(s, text)
		end
	end)

	local api = {}

	function api.isQueued(player: Player): boolean
		return EchoQueue.isQueued(player)
	end

	function api.action(session: Session, action: string)
		echoAction(session, action)
	end

	-- A player left the game: tell their opponent; auto plays their heroes until the duel ends.
	function api.left(session: Session)
		EchoQueue.leave(session.player)
		if session.inEcho and session.echoOpponent then
			local opponent = sessions[session.echoOpponent :: Player]
			if opponent then
				send(opponent, { type = "echoState", on = echoOn, note = session.player.DisplayName .. " left. Auto plays their heroes." })
			end
		end
	end

	function api.start()
		EchoQueue.start()
	end

	return api
end

return EchoDuel
