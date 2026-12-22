-- Tapping an enemy focuses it: checked by the server, manual play only, and separate from the Duo signal.
return {
	name = "focus target: tap to aim, Auto clears it, Duo partners don't share it",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local alice, bob = server:join(u:account(1001, "Alice")), server:join(u:account(1002, "Bob"))
		u:advance(5)
		local PlayerData = server:module("ServerScriptService.Server.PlayerData")
		server:module("ReplicatedStorage.Shared.Progression.DuoTower").TURN_SECONDS = 3000
		for _, client in { alice, bob } do
			local data = PlayerData.get(client.player)
			data.tutorialDone = true
			data.stage = 10
		end

		local function all(client: any, kind: string): { any }
			local out = {}
			for _, args in client:received("BattleEvent") do
				if typeof(args[1]) == "table" and args[1].type == kind then
					table.insert(out, args[1])
				end
			end
			return out
		end
		local function focus(client: any, value: any): (boolean, any) -- did the server answer, and with what
			local before = #all(client, "focus")
			client:fire("BattleAction", "focus", value)
			local got = all(client, "focus")
			return #got > before, if #got > before then got[#got].unit else nil
		end
		local function enemies(client: any, row: string): { any }
			local starts, out = all(client, "start"), {}
			for _, unit in starts[#starts].state.units do
				if unit.side == "E" and unit.row == row then
					table.insert(out, unit)
				end
			end
			return out
		end

		-- Solo: the first stage with two enemies in front.
		local stage
		for i, s in server:module("ReplicatedStorage.Shared.Progression.Campaign") do
			if not stage and #s.enemies.Front >= 2 then
				stage = i
			end
		end
		PlayerData.get(alice.player).stage = math.max(10, stage)
		t.check(not focus(alice, "E1"), "nothing to focus outside a fight")
		alice:loadScreens()
		alice:fire("BattleAction", "setAuto", false)
		alice:fire("BattleAction", "start", stage)
		u:advance(1)
		local second = enemies(alice, "Front")[2]
		for _, bad in { "P1", "nobody", 1, true, {}, 0 / 0 } :: { any } do
			t.check(not focus(alice, bad), "refused: " .. tostring(bad))
		end

		local gui = alice.gui:FindFirstChild("RiftfallGui", true)
		local enemyButton = alice:button(second.id)
		alice:tap(enemyButton)
		local got = all(alice, "focus")
		t.check(#got == 1 and got[1].unit == second.id, "the first tap focuses the enemy")
		t.check(gui:GetAttribute("Center") ~= "card", "the first tap opened the card")
		local shown = 0
		for _, inst in alice.gui:GetDescendants() do
			if inst.Name == "TargetLabel" and inst.Visible then
				shown += 1
			end
		end
		t.equal(shown, 1, "one enemy wears the TARGET label")
		alice:tap(enemyButton)
		t.equal(gui:GetAttribute("Center"), "card", "the second tap opens its card")
		t.equal(#all(alice, "focus"), 1, "and sends nothing more")
		gui:SetAttribute("Center", "battle")

		-- Auto clears it: on, then off again, and the enemy is no longer focused on either side.
		alice:fire("BattleAction", "setAuto", true)
		got = all(alice, "focus")
		t.check(#got == 2 and got[2].unit == nil, "Auto clears the focus")
		t.check(not focus(alice, second.id), "no focus while Auto is on")
		alice:fire("BattleAction", "setAuto", false)
		t.check(focus(alice, second.id), "manual play can focus again")
		alice:fire("BattleAction", "setCampaignAuto", "next")
		got = all(alice, "focus")
		t.check(got[#got].unit == nil, "Auto next turns Auto on, so it clears the focus too")
		alice:fire("BattleAction", "setCampaignAuto", false)
		alice:fire("BattleAction", "endBattle")
		u:advance(20)
		t.check(not focus(alice, second.id), "nothing to focus after the fight")

		-- Duo: each player has their own focus, and the partner signal is a separate tap.
		alice:run(function()
			gui:FindFirstChild("HubControls"):Fire("Auto") -- Auto next left her Auto button on
		end)
		bob:fire("BattleAction", "setAuto", false)
		alice:fire("BattleAction", "duoInvite", 1002)
		u:advance(1)
		bob:fire("BattleAction", "duoAnswer", { userId = 1001, accept = true })
		u:advance(1)
		alice:fire("BattleAction", "startDuo")
		u:advance(1)
		local front = enemies(alice, "Front")
		if not t.check(#all(bob, "start") == 1 and #front >= 1, "the Duo fight never started") then
			return
		end
		local target = front[#front].id
		local answers = #all(alice, "focus")
		alice:tap(alice:button("Signal_focus"))
		alice:tap(alice:button(target))
		t.equal(#all(alice, "focus"), answers, "answering the signal doesn't move your own focus")
		t.equal(#all(bob, "duoSignal"), 1, "the partner gets the signal")
		alice:tap(alice:button(target))
		t.equal(#all(alice, "focus"), answers + 1, "the next tap is a normal focus")
		t.equal(#all(bob, "duoSignal"), 1, "which sends no signal")
		t.equal(#all(bob, "focus"), 0, "and the partner hears nothing of it")
		t.check(focus(bob, target), "the partner can focus too")
		bob:fire("BattleAction", "setAuto", true)
		got = all(alice, "focus")
		t.check(got[#got].unit == target, "the partner's Auto leaves your focus alone")
		alice:fire("BattleAction", "endBattle")
		u:advance(15)
		t.clean(u)
	end,
}
