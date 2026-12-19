-- Leaving and rejoining a Duo fight (src/server/DuoFight.luau and DuoReturn.luau), with the real fight code and stand-in players.
-- Run with `lune run tests/lune/rules`.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local DuoTower = require(Shared.Progression.DuoTower)
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local DuoFight = require(Server:WaitForChild("DuoFight"))
local DuoReturn = require(Server:WaitForChild("DuoReturn"))

DuoTower.TURN_SECONDS = 0.2 -- nobody here should have to wait for the timer

-- One BindableEvent: Fire wakes whoever waits on it.
local function signal()
	local waiting = {}
	return {
		Event = { Wait = function()
			table.insert(waiting, coroutine.running())
			return coroutine.yield()
		end },
		Fire = function(_, value)
			local now = waiting
			waiting = {}
			for _, thread in now do
				task.spawn(thread, value)
			end
		end,
	}
end

local function join(userId: number): any -- a new visit: a new Player object and a new session
	return {
		player = { UserId = userId, Name = "P" .. userId, DisplayName = "P" .. userId },
		auto = false, speed = 1, running = false, quit = false, closed = false, duoHost = false, inDuo = false,
		choiceSignal = signal(), got = {},
	}
end

local function leave(s: any) -- what BattleService does when a player leaves
	s.closed = true
	s.choiceSignal:Fire(nil)
end

local HERO = 1000 -- strong enough to always win
local TEAM = { Front = { "Warden" }, Back = { "Pyre" } }

-- Plays one fight. `on(type, count, host, guest)` runs on every message to the host or the guest.
local function play(on, opts: any?)
	opts = opts or {}
	local paid, battle = {}, nil
	local strong = { Warden = HERO, Pyre = HERO }
	battle = BattleEngine.new(TEAM, { Front = { "Brute" }, Back = {} }, {
		heroMult = strong, partnerTeam = TEAM, partnerMult = strong,
		enemyScale = 1, enemyHpScale = opts.hp or 2000,
	})
	local host, guest = join(1), join(2)
	host.duoPartner, host.duoHost, guest.duoPartner = guest.player, true, host.player
	local counts = {}
	local function send(s, message)
		if s.closed then
			return
		end
		table.insert(s.got, message)
		local key = s.player.UserId .. message.type
		counts[key] = (counts[key] or 0) + 1
		on(key, counts[key], host, guest, send, s)
	end
	local seats
	local done = false
	task.spawn(function()
		seats = DuoFight.run(host, guest, battle, { index = 1, name = "Floor 1", rules = "" }, {
			send = send,
			setFighting = function() end,
			finish = function(s, partner, result)
				table.insert(paid, { s = s, partner = partner, result = result })
				if opts.onFinish then
					opts.onFinish(s, send)
				end
				return if result == "win" then { gold = 1 } else nil, false
			end,
			delays = { start = 0, turn = 0, action = 0 },
		})
		done = true
	end)
	local from = os.clock()
	while not done do
		assert(os.clock() - from < 20, "the Duo fight never ended")
		task.wait()
	end
	return { paid = paid, host = host, guest = guest, seats = seats, battle = battle, send = send, counts = counts }
end

local function last(s, kind: string)
	for i = #s.got, 1, -1 do
		if s.got[i].type == kind then
			return s.got[i]
		end
	end
	return nil
end

local function choose(key, _, _, _, _, s) -- a player who answers every prompt with a basic attack
	if string.find(key, "await") then
		task.defer(function()
			s.choiceSignal:Fire(0)
		end)
	end
end

do -- nobody leaves: both are paid once and stay a pair
	local r = play(choose)
	assert(#r.paid == 2 and r.paid[1].s == r.host and r.paid[2].s == r.guest)
	assert(r.paid[1].result == "win" and last(r.host, "end").result == "win" and last(r.guest, "end").you == 2)
	assert(r.host.duoPartner == r.guest.player and not r.host.running and not r.guest.inDuo)
end

do -- the guest leaves while the fight waits for them: auto plays on, only the host is paid, the pair splits up
	local awaits = 0
	local r = play(function(key, n, host, guest, send, s)
		if key == "2await" and n == 1 then
			task.defer(leave, guest)
		elseif key == "2await" then
			awaits += 1
		else
			choose(key, n, host, guest, send, s)
		end
	end)
	assert(awaits == 0, "nobody is asked to choose for a player who left")
	assert(#r.paid == 1 and r.paid[1].s == r.host and r.paid[1].partner == "P2" and r.paid[1].result == "win")
	local acted = false
	for _, message in r.host.got do
		acted = acted or message.type == "action"
	end
	assert(acted and r.host.duoPartner == nil and not r.host.duoHost)
end

for _, seat in { 1, 2 } do -- either player leaves and comes back: their own heroes, the fight as it stands, one payout
	local back, hpThen
	local r = play(function(key, n, host, guest, send, s)
		local leaver, stayer = if seat == 1 then host else guest, if seat == 1 then guest else host
		if key == seat .. "await" and not leaver.closed then
			task.defer(leave, leaver)
		elseif key == stayer.player.UserId .. "turn" and leaver.closed and not back and s.got[#s.got].state then
			back = join(seat)
			assert(not DuoFight.rejoin(join(3), send), "a stranger can't take the seat")
			assert(not DuoFight.rejoin(join(stayer.player.UserId), send), "a seat that is in use can't be taken")
			hpThen = s.got[#s.got].state
			assert(DuoFight.rejoin(back, send))
			assert(not DuoFight.rejoin(back, send), "can't rejoin twice")
			assert(not DuoFight.rejoin(join(seat), send), "a second copy can't push the first out")
		else
			choose(key, n, host, guest, send, s)
		end
	end)
	local leaver, stayer = if seat == 1 then r.host else r.guest, if seat == 1 then r.guest else r.host
	local start = last(back, "start")
	assert(start.you == seat and start.mode == "duo" and start.partner == stayer.player.DisplayName)
	assert(start.state.round == hpThen.round and #start.state.units == #hpThen.units)
	for i, u in start.state.units do
		assert(u.id == hpThen.units[i].id and u.hp == hpThen.units[i].hp, "the fight state changed on rejoin")
	end
	local asked = 0
	for _, message in back.got do
		if message.type == "await" then
			asked += 1
			local owner
			for _, u in r.battle.units do
				owner = if u.id == message.unit then u.owner else owner
			end
			assert(owner == seat, "a returning player only picks for their own heroes")
		end
	end
	assert(asked > 0, "a returning player picks moves again")
	assert(back.duoHost == (seat == 1))
	assert(back.duoPartner == stayer.player and stayer.duoPartner == back.player, "they are a pair again")
	assert(#r.paid == 2 and r.seats[seat] == back)
	for _, pay in r.paid do
		assert(pay.s ~= leaver, "the old visit is never paid")
	end
	assert(last(back, "end").rewards and not back.running)
end

do -- too late: no seat once the fight is over, or while it is being paid out
	local tried = 0
	local r = play(function(key, n, host, guest, send, s)
		if key == "2await" then
			task.defer(leave, guest)
		else
			choose(key, n, host, guest, send, s)
		end
	end, { onFinish = function(_, send)
		tried += 1
		assert(not DuoFight.rejoin(join(2), send), "no seat during the payout")
	end })
	local late = join(2)
	assert(tried == 1 and not DuoFight.rejoin(late, r.send) and #late.got == 0 and not late.running)
	assert(#r.paid == 1 and r.paid[1].s == r.host)
end

do -- both leave: the fight ends, nobody is paid, and nobody can come back to it
	local r = play(function(key, _, host, guest)
		if key == "1await" or key == "2await" then
			task.defer(function()
				leave(host)
				leave(guest)
			end)
		end
	end)
	assert(#r.paid == 0)
	assert(not DuoFight.rejoin(join(1), r.send) and not DuoFight.rejoin(join(2), r.send))
end

do -- both leave one after the other, but one is back in time: the fight goes on and only they are paid
	local back
	local r = play(function(key, n, host, guest, send, s)
		if (key == "1await" or key == "2await") and not back then
			back = join(1)
			task.defer(function()
				leave(guest)
				host.closed = true
				assert(DuoFight.rejoin(back, send))
				host.choiceSignal:Fire(nil)
			end)
		else
			choose(key, n, host, guest, send, s)
		end
	end)
	assert(#r.paid == 1 and r.paid[1].s == back)
end

-- Asking first, and the note that tells other servers where the fight runs -------------------------------

local function server(job: string, notes: any) -- one server's DuoReturn; notes are shared between servers
	local moved = {}
	local map = {
		GetAsync = function(_, key) return notes[key] end,
		SetAsync = function(_, key, value) notes[key] = value end,
		RemoveAsync = function(_, key) notes[key] = nil end,
	}
	local function send(s, message)
		if not s.closed then
			table.insert(s.got, message)
		end
	end
	local api = DuoReturn.new({ map = map, here = { job = job }, send = send, teleport = function(player, note)
		table.insert(moved, { id = player.UserId, job = note.job })
		return player.UserId ~= 9 -- player 9 can't be moved
	end })
	return { api = api, moved = moved, map = map }
end

do -- same server: nobody is put back before they say yes, "No thanks" leaves the seat free, and the note goes at the end
	local notes = {}
	local A = server("A", notes)
	local back
	local r = play(function(key, n, host, guest, send, s)
		if key == "2await" and not guest.closed then
			task.defer(function()
				leave(guest)
				A.api.left(2)
			end)
		elseif key == "1turn" and guest.closed and not back then
			assert(notes["2"].job == "A" and not notes["1"], "only the one who left has a note")
			local stranger = join(3)
			A.api.offer(stranger, false)
			A.api.answer(stranger, true)
			A.api.offer(stranger, true)
			assert(#stranger.got == 0 and not stranger.running, "a stranger is not asked and gets nothing")
			local liar = join(3)
			A.api.offer(liar, true) -- claims they already said yes
			assert(not last(liar, "start") and last(liar, "duoNote"), "a faked yes gives a stranger nothing")
			local no = join(2)
			A.api.answer(no, true)
			assert(not no.running, "an answer nobody asked for does nothing")
			A.api.offer(no, false)
			assert(last(no, "duoRejoin") and not no.running, "asked, not moved")
			A.api.answer(no, false)
			A.api.answer(no, true)
			assert(not no.running and DuoFight.hasSeat(2), "No thanks is final for this visit, but the seat stays free")
			back = join(2)
			A.api.offer(back, false)
			A.api.offer(back, false)
			assert(#back.got == 1, "asked once")
			A.api.answer(back, true)
			assert(last(back, "start").you == 2 and back.running)
		else
			choose(key, n, host, guest, send, s)
		end
	end)
	assert(#A.moved == 0 and #r.paid == 2 and r.seats[2] == back)
	A.api.over({ 1, 2 })
	assert(next(notes) == nil, "no notes left after the fight")
end

do -- another server: asked, then moved to the fight's server only after a yes
	local notes = { ["1"] = { job = "A" }, ["9"] = { job = "A" } }
	local B = server("B", notes)
	local no, yes, gone, busy, stuck = join(1), join(1), join(1), join(1), join(9)
	for _, s in { no, yes, gone, busy, stuck } do
		B.api.offer(s, false)
		assert(last(s, "duoRejoin"))
	end
	B.api.answer(no, false)
	busy.running = true
	B.api.answer(busy, true)
	assert(#B.moved == 0)
	B.api.answer(yes, true)
	assert(#B.moved == 1 and B.moved[1].id == 1 and B.moved[1].job == "A")
	B.api.answer(stuck, true)
	assert(#B.moved == 2 and not stuck.running and last(stuck, "duoNote"), "a failed move lets them play on")
	B.api.over({ 1 }) -- the fight ends while the pop-up is open
	B.api.answer(gone, true)
	assert(#B.moved == 2 and not gone.running and last(gone, "duoNote"))
	local late = join(1)
	B.api.offer(late, false)
	assert(#late.got == 0, "nobody is asked about a fight that is over")
	local arrived = join(1)
	B.api.offer(arrived, true)
	assert(last(arrived, "duoNote") and not arrived.running, "arrived too late")
end

do -- arriving in the fight's server after a yes there: straight into the seat, without a second question
	local A = server("A", {})
	local back
	play(function(key, n, host, guest, send, s)
		if key == "2await" and not guest.closed then
			task.defer(leave, guest)
		elseif key == "1turn" and guest.closed and not back then
			back = join(2)
			A.api.offer(back, true)
		else
			choose(key, n, host, guest, send, s)
		end
	end)
	assert(last(back, "start").you == 2 and not last(back, "duoRejoin"))
end

do -- the fight ends while the note is still being written: the note must not stay behind
	local notes = {}
	local A = server("A", notes)
	A.api.left(1) -- no running fight any more by the time SetAsync returns
	assert(next(notes) == nil)
	A.map.GetAsync = function() error("MemoryStore is down") end
	local s = join(1)
	A.api.offer(s, false)
	assert(#s.got == 0)
end

DuoTower.TURN_SECONDS = 10
print("Duo rejoin checks passed")
