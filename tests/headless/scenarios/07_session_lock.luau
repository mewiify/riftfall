-- A player's save is open on one server and they show up on another (a fast server hop): the new server gets the
-- save only after the old one lets go, and progress made on the old server is not overwritten.
return {
	name = "saves: one server at a time (session lock)",
	run = function(t)
		local u = t.universe()
		local a, b = u:server({ name = "server A" }), u:server({ name = "server B" })
		u:advance(30)
		local onA = a:join(u:account(6006, "Dana"))
		local Featured = onA:require("ReplicatedStorage.Shared.Progression.Featured")
		local _, summon = onA:invoke("HubRequest", "summon", { count = 1, featured = Featured.current(os.time()) })
		local gems = summon.view.gems
		-- Server A never hears that Dana left (a crashed connection), and she joins server B
		local onB = b:join(u:account(6006))
		u:advance(90)
		local ok, reply = onB:invoke("HubRequest", "get")
		t.check(ok and reply.ok, "server B never loaded Dana's save: " .. tostring(reply and reply.message))
		if ok and reply.ok then
			t.equal(reply.view.gems, gems, "gems on server B (made on server A before the hop)")
		end
		t.check(not onA.connected, "server A still has Dana after server B took her save")
		t.clean(u)
	end,
}
