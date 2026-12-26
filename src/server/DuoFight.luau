--!strict
-- Runs one Duo Tower fight on the server, and gives a player who dropped out their heroes back.
-- Two players fight one battle together (D-070): each picks moves for their own heroes only (D-063), with a
-- 10 second timer before auto picks (approved 2026-12-17). Auto also plays for a player who has left.
-- A seat belongs to a UserId and is free only while that player is gone, so nobody else can take it.
-- BattleService sets the fight up, owns the sessions and pays the rewards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleEngine = require(Shared:WaitForChild("Combat"):WaitForChild("BattleEngine"))
local BattleStats = require(Shared:WaitForChild("Combat"):WaitForChild("BattleStats"))
local DuoTower = require(Shared:WaitForChild("Progression"):WaitForChild("DuoTower"))
local Social = require(Shared:WaitForChild("Social"):WaitForChild("Social"))
local CodexCredit = require(script.Parent:WaitForChild("CodexCredit"))

local DuoFight = {}

-- The parts of BattleService's player session a Duo fight uses.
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
	duoHost: boolean,
	inDuo: boolean,
	aim: ((any) -> boolean)?,
	codexUnits: { [string]: boolean }?, -- this player's own heroes, so only their combos pay them
}

export type Deps = {
	send: (Session, { [string]: any }) -> (),
	setFighting: (Player, boolean) -> (),
	-- Called once for each player who is here when the fight ends. Pays a win; returns the rewards and first clear.
	-- summary: this player's own hero rows (for combo goals); flawless: none of their heroes fell.
	finish: (Session, partnerName: string, result: string, rounds: number, summary: { any }, flawless: boolean) -> ({ [string]: any }?, boolean),
	delays: { start: number, turn: number, action: number },
}

type Fight = { players: { Session }, seat: (number) -> (), battle: any, speed: number }
local live: { [number]: Fight } = {} -- running fights by UserId

-- info: the floor number, its name and its rule text. Returns the sessions that held the seats at the end.
function DuoFight.run(host: Session, guest: Session, battle: any, info: { index: number, name: string, rules: string }, deps: Deps): { Session }
	local send, delays = deps.send, deps.delays
	local stats = BattleStats.new(battle)
	local players = { host, guest } -- index = the owner number of their heroes. A rejoin swaps in the new session.
	local fight: Fight
	-- Starts at the host's speed, and either player can change it (DuoFight.setSpeed). Never 3x: that is a Rift Pass
	-- perk and the partner shares the fight.
	local function duoSpeed(): number
		return fight.speed
	end
	local function both(message: { [string]: any })
		for _, s in players do
			send(s, message)
		end
	end
	local function gone(s: Session): boolean
		return s.closed or s.duoPartner == nil
	end
	local function quit(): boolean
		return players[1].quit or players[2].quit
	end

	-- Puts a player into the fight as it stands now.
	local function seat(i: number)
		local s = players[i]
		s.running = true
		s.inDuo = true
		s.quit = false
		s.aim = function(id)
			return battle:setFocus(i, id)
		end
		s.codexUnits = CodexCredit.unitsOf(battle, "P", i)
		deps.setFighting(s.player, true)
		send(s, {
			type = "start",
			mode = "duo",
			fight = info.index,
			name = info.name,
			info = info.rules,
			you = i,
			partner = players[3 - i].player.DisplayName,
			state = battle:snapshot(),
			auto = s.auto,
		})
		send(s, { type = "auto", auto = s.auto, speed = fight.speed }) -- their speed button shows the shared speed
	end
	fight = { players = players, seat = seat, battle = battle, speed = math.clamp(host.speed, 1, 2) }
	for i, s in players do
		live[s.player.UserId] = fight
		seat(i)
	end
	task.wait(delays.start)

	local result: string? = nil
	while not (players[1].closed and players[2].closed) do
		local events, canAct = battle:startTurn()
		stats:record(events)
		both({ type = "turn", events = events, state = battle:snapshot() })
		task.wait(delays.turn / duoSpeed())

		if canAct and not quit() then
			local choice: number? = nil
			local unit = battle.current :: BattleEngine.Unit
			local owner = if unit.side == "P" then players[unit.owner] else nil
			-- A player who left the fight has their heroes played by auto.
			if owner and not gone(owner) and battle:needsChoice(owner.auto) then
				local watcher = players[3 - unit.owner]
				local token = {}
				owner.waitToken = token
				owner.waitingFor = unit.id
				send(owner, { type = "await", unit = unit.id, ready = battle:readyAbilities(unit), seconds = DuoTower.TURN_SECONDS })
				send(watcher, { type = "partnerTurn", unit = unit.id, seconds = DuoTower.TURN_SECONDS })
				task.delay(DuoTower.TURN_SECONDS, function()
					if owner.waitToken == token then
						owner.choiceSignal:Fire(nil) -- time is up: auto picks
					end
				end)
				choice = owner.choiceSignal.Event:Wait()
				owner.waitToken = nil
				owner.waitingFor = nil
			end
			if not quit() then
				local actionEvents = battle:resolveAction(choice)
				stats:record(actionEvents)
				both({ type = "action", events = actionEvents, state = battle:snapshot() })
				task.wait(delays.action / duoSpeed())
			end
		end

		result = battle:endTurn()
		if not result and quit() then
			result = "quit"
		end
		if result then
			break
		end
	end

	-- The seats close before anyone is paid, so a late rejoin can't join the payout.
	for id, f in live do
		if f == fight then
			live[id] = nil
		end
	end
	local final = result or "quit"
	for i, s in players do
		if s.closed then
			continue -- not here at the end: no rewards
		end
		local mine = {}
		for _, row in stats:summary() do
			if row.side == "P" and row.owner == i then
				table.insert(mine, row)
			end
		end
		local flawless = true
		for _, u in battle.units do
			if u.side == "P" and u.owner == i and not u.alive then
				flawless = false
			end
		end
		local rewards, firstClear = deps.finish(s, players[3 - i].player.Name, final, battle.round, mine, flawless)
		send(s, {
			type = "end",
			result = final,
			mode = "duo",
			fight = info.index,
			rewards = rewards,
			firstClear = firstClear,
			turns = battle.round,
			hitLimit = result == "lose" and battle.round > battle.roundLimit,
			stats = stats:summary(),
			you = i,
		})
		send(s, { type = "auto", auto = s.auto, speed = s.speed }) -- back to their own speed
		s.running = false
		s.inDuo = false
		s.aim = nil
		s.codexUnits = nil
		deps.setFighting(s.player, false)
	end
	-- If one of them is gone at the end, the pair splits up now.
	if players[1].closed or players[2].closed then
		for _, s in players do
			s.duoPartner = nil
			s.duoHost = false
		end
	end
	return players
end

-- The running fight and seat this user left, if any.
local function leftSeat(userId: number): (Fight?, number)
	local fight = live[userId]
	if fight then
		for i, s in fight.players do
			if s.player.UserId == userId and s.closed then
				return fight, i
			end
		end
	end
	return nil, 0
end

function DuoFight.hasSeat(userId: number): boolean
	return leftSeat(userId) ~= nil
end

-- Gives a returning player their seat back. False if they have no running fight, or are already in it.
function DuoFight.rejoin(session: Session, send: (Session, { [string]: any }) -> ()): boolean
	local fight, i = leftSeat(session.player.UserId)
	if not fight or session.running or session.duoPartner then
		return false
	end
	local partner = fight.players[3 - i]
	fight.players[i] = session
	session.duoPartner, session.duoHost = partner.player, i == 1
	partner.duoPartner = session.player
	fight.seat(i)
	send(partner, { type = "duoNote", text = session.player.DisplayName .. " is back." })
	return true
end

-- One player changed the speed: both see the fight at the new one. value comes from the client, so anything.
-- A Rift Pass owner's button also offers 3x, which wraps back to 1x here.
function DuoFight.setSpeed(session: Session, value: any, send: (Session, { [string]: any }) -> ())
	local fight = live[session.player.UserId]
	if not fight or not table.find(fight.players, session) or not (value == 1 or value == 2 or value == 3) then
		return
	end
	fight.speed = if value == 2 then 2 else 1
	for _, s in fight.players do
		if not s.closed then
			send(s, { type = "auto", auto = s.auto, speed = fight.speed })
		end
	end
end

local signalTimes: { [Player]: { number } } = setmetatable({}, { __mode = "k" }) :: any

-- Passes a preset signal to the partner in the running fight. value: { id, target } from the client, so anything.
function DuoFight.signal(session: Session, value: any, send: (Session, { [string]: any }) -> ())
	local fight = live[session.player.UserId]
	if not fight or typeof(value) ~= "table" or not Social.signal(value.id) then
		return
	end
	local seat = table.find(fight.players, session)
	local partner = if seat then fight.players[3 - seat] else nil
	if not partner or partner.closed then
		return
	end
	local target: string? = nil
	if value.id == "focus" then
		for _, unit in fight.battle.units do
			if unit.id == value.target and unit.side == "E" and unit.alive then
				target = unit.id
			end
		end
		if not target then
			return
		end
	end
	local times = signalTimes[session.player] or {}
	signalTimes[session.player] = times
	local now = os.clock()
	if Social.signalReady(times, now) then
		table.insert(times, now)
		send(partner, { type = "duoSignal", id = value.id, target = target })
	end
end

return DuoFight
