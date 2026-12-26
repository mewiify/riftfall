-- Preset signals between Duo partners: only our own lines get through, only to the partner, only during the fight.
return {
	name = "Duo signals: presets only, limited, partner only, living enemies only",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local alice, bob, carol = server:join(u:account(1001, "Alice")), server:join(u:account(1002, "Bob")), server:join(u:account(1003, "Carol"))
		u:advance(5)
		local PlayerData = server:module("ServerScriptService.Server.PlayerData")
		server:module("ReplicatedStorage.Shared.Progression.DuoTower").TURN_SECONDS = 3000 -- the fight stands still while we test
		for _, client in { alice, bob, carol } do
			local data = PlayerData.get(client.player)
			data.tutorialDone = true
			data.stage = 10
		end

		local function signals(client: any): { any }
			local out = {}
			for _, args in client:received("BattleEvent") do
				if typeof(args[1]) == "table" and args[1].type == "duoSignal" then
					table.insert(out, args[1])
				end
			end
			return out
		end
		local function latest(kind: string): any
			local found = nil
			for _, args in bob:received("BattleEvent") do
				if typeof(args[1]) == "table" and args[1].type == kind then
					found = args[1]
				end
			end
			return found
		end
		local function units(): { any }
			return (latest("action") or latest("turn") or latest("start")).state.units
		end
		-- How many signals reached Bob from this one send. Waits out the limit first.
		local function sent(value: any): number
			u:advance(21)
			local before = #signals(bob)
			alice:fire("BattleAction", "duoSignal", value)
			return #signals(bob) - before
		end

		alice:fire("BattleAction", "duoInvite", 1002)
		u:advance(1)
		bob:fire("BattleAction", "duoAnswer", { userId = 1001, accept = true })
		u:advance(1)
		t.equal(sent({ id = "go" }), 0, "no signals in the lobby")

		bob:loadScreens()
		alice:fire("BattleAction", "startDuo")
		u:advance(1)
		local start = latest("start")
		if not t.check(start ~= nil and start.mode == "duo", "the Duo fight never started") then
			return
		end

		for _, id in { "wait", "go", "heal", "save", "nice" } do
			t.equal(sent({ id = id }), 1, id .. " reaches the partner")
			t.equal(signals(bob)[#signals(bob)].id, id, "with its own id")
		end
		for _, bad in { "go", 5, true, {}, { id = "hello there" }, { id = "gg" }, { id = 1 }, { id = {} }, { text = "typed" } } :: { any } do
			t.equal(sent(bad), 0, "refused: " .. (if type(bad) == "table" then "table " .. tostring(bad.id or bad.text) else tostring(bad)))
		end
		t.equal(sent({ id = "go", text = "typed by a cheater", target = "E1" }), 1, "extra fields are dropped")
		local last = signals(bob)[#signals(bob)]
		t.check(last.text == nil and last.target == nil, "typed text or a target rode along with a preset")

		-- Focus this one: a living enemy in this fight, nothing else.
		local enemy, hero
		for _, unit in units() do
			if unit.side == "E" and unit.hp > 0 then
				enemy = unit
			elseif unit.side == "P" then
				hero = unit
			end
		end
		if t.check(enemy ~= nil and hero ~= nil, "no living enemy to mark") then
			for _, target in { hero.id, "nobody", 1, {}, false } :: { any } do
				t.equal(sent({ id = "focus", target = target }), 0, "focus refused on " .. tostring(target))
			end
			t.equal(sent({ id = "focus" }), 0, "focus needs a target")
			enemy = nil
			for _, unit in units() do
				if unit.side == "E" and unit.hp > 0 then
					enemy = unit
				end
			end
			if t.check(enemy ~= nil, "every enemy fell before the focus test") then
				u:advance(3)
				alice:fire("BattleAction", "duoSignal", { id = "focus", target = enemy.id })
				t.equal(signals(bob)[#signals(bob)].target, enemy.id, "the partner gets the marked enemy")
				t.check(bob:button("SignalFocusMark") ~= nil or bob.gui:FindFirstChild("SignalFocusMark", true) ~= nil, "the enemy isn't marked on the partner's screen")
			end
		end

		-- One every 2 seconds, 5 every 20.
		u:advance(21)
		local before = #signals(bob)
		for _ = 1, 10 do
			alice:fire("BattleAction", "duoSignal", { id = "go" })
		end
		t.equal(#signals(bob) - before, 1, "ten at once: one gets through")
		for _ = 1, 7 do
			u:advance(2.1)
			alice:fire("BattleAction", "duoSignal", { id = "go" })
		end
		t.equal(#signals(bob) - before, 5, "five in 20 seconds")

		t.equal(#signals(alice), 0, "the sender gets no copy from the server")
		t.equal(#signals(carol), 0, "nobody else sees them")
		carol:fire("BattleAction", "duoSignal", { id = "go" })
		t.equal(#signals(bob) - before, 5, "a player outside the fight can't signal into it")

		-- Bob's own bar: Focus, then an enemy, sends one signal with that enemy.
		local bar = bob.gui:FindFirstChild("DuoSignals", true)
		if t.check(bar ~= nil and bar.Visible, "no signal buttons in a Duo fight") then
			local living
			for _, unit in units() do
				if unit.side == "E" and unit.hp > 0 then
					living = unit.id
				end
			end
			bob:tap(bob:button("Signal_focus"))
			t.equal(#signals(alice), 0, "Focus waits for an enemy")
			bob:tap(bob:button(living))
			local got = signals(alice)
			t.check(#got == 1 and got[1].id == "focus" and got[1].target == living, "Focus then an enemy didn't reach the partner")
		end

		-- A fallen enemy can't be marked, then the fight ends and signals stop.
		alice:fire("BattleAction", "setAuto", true)
		bob:fire("BattleAction", "setAuto", true)
		local fallen
		for _ = 1, 600 do
			u:advance(0.5)
			for _, unit in units() do
				if unit.side == "E" and unit.hp <= 0 then
					fallen = unit.id
				end
			end
			if fallen or latest("end") then
				break
			end
		end
		if t.check(fallen ~= nil and latest("end") == nil, "no enemy fell while the fight was running") then
			before = #signals(bob)
			alice:fire("BattleAction", "duoSignal", { id = "focus", target = fallen })
			t.equal(#signals(bob) - before, 0, "a fallen enemy can't be marked")
			alice:fire("BattleAction", "duoSignal", { id = "nice" })
			t.equal(#signals(bob) - before, 1, "and a refused signal doesn't use up the limit")
		end
		-- Alice surrenders: Bob plays on, and Alice can't signal into the fight any more. Then Bob gives up too.
		alice:fire("BattleAction", "endBattle")
		u:advance(1)
		if t.check(latest("end") == nil, "Alice's surrender ended the fight for Bob") then
			t.equal(sent({ id = "go" }), 0, "no signals from a player who surrendered")
		end
		bob:fire("BattleAction", "endBattle")
		u:advance(15)
		t.check(latest("end") ~= nil, "the fight never ended")
		t.equal(sent({ id = "go" }), 0, "no signals after the fight")
		t.check(bar == nil or not bar.Visible, "the signal buttons stay up after the fight")
		t.clean(u)
	end,
}
