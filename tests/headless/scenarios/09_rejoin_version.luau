-- A farming player moved by the idle rejoin lands on a server still running an older published version.
-- That server must send them on, so they don't end up on an old game (old UI and all).
return {
	name = "idle rejoin never leaves a player on an older version",
	run = function(t)
		local u = t.universe({ placeVersion = 5 })
		local old = u:server({ placeVersion = 4, name = "old server" })
		u:advance(30)
		local farm = { speed = 2, wins = 0, stage = 1, chain = "replay", version = 5, hops = 0 }
		local alice = old:join(u:account(1001, "Alice"), { TeleportData = { farm = farm } })
		u:advance(5)
		local PlayerData = old:module("ServerScriptService.Server.PlayerData")
		local data = PlayerData.get(alice.player)
		if not t.check(data ~= nil, "no save data on the old server") then
			return
		end
		data.tutorialDone = true
		alice:fire("BattleAction", "ready")
		u:advance(10)
		local moved = alice.movedTo
		if t.check(moved ~= nil, "the player stayed on the older server") then
			t.equal(moved.world.placeVersion, 5, "version of the server they were sent to")
			local arrived = moved.teleportData
			t.equal(arrived and arrived.farm and arrived.farm.hops, 1, "hops after one move")
		end

		-- Same version: no move, farming starts here.
		local bob = old:join(u:account(1002, "Bob"), { TeleportData = { farm = { speed = 1, wins = 0, stage = 1, chain = "replay", version = 4 } } })
		u:advance(5)
		local bobData = PlayerData.get(bob.player)
		if bobData then
			bobData.tutorialDone = true
		end
		bob:fire("BattleAction", "ready")
		u:advance(10)
		t.check(bob.movedTo == nil, "a player on an up-to-date server was moved")
		t.clean(u)
	end,
}
