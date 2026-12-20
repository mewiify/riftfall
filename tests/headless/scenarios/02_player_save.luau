-- A new player joins, gets the starting gems, summons ten heroes, leaves, and finds everything still there when
-- they join a different server.
return {
	name = "new player: join, summon, leave, rejoin elsewhere",
	run = function(t)
		local u = t.universe()
		local first = u:server()
		u:advance(30)
		local alice = first:join(u:account(1001, "Alice"))
		local Config = alice:require("ReplicatedStorage.Shared.Progression.Config")
		local Featured = alice:require("ReplicatedStorage.Shared.Progression.Featured")

		local ok, reply = alice:invoke("HubRequest", "get")
		if not t.check(ok and reply and reply.ok, "HubRequest get failed: " .. tostring(reply)) then
			return
		end
		t.equal(reply.view.gems, Config.StartingGems, "starting gems")

		local ok2, summon = alice:invoke("HubRequest", "summon", { count = 10, featured = Featured.current(math.floor(u:clock())) })
		t.check(ok2 and summon.ok, "10-summon failed: " .. tostring(summon and summon.message))
		local gemsAfter = Config.StartingGems - Config.SummonTenCost
		t.equal(summon.view.gems, gemsAfter, "gems after a 10-summon")
		t.equal(#summon.result, 10, "heroes from a 10-summon")
		local heroCount = #summon.view.heroes

		alice:leave()
		u:advance(10)
		first:shutdown()

		local second = u:server()
		u:advance(30)
		local back = second:join(u:account(1001))
		local ok3, again = back:invoke("HubRequest", "get")
		t.check(ok3 and again.ok, "get after rejoining failed")
		t.equal(again.view.gems, gemsAfter, "gems after rejoining")
		t.equal(#again.view.heroes, heroCount, "heroes after rejoining")
		t.clean(u)
	end,
}
