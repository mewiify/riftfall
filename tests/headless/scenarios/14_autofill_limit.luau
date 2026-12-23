-- Auto-fill tries every team, which takes a while with every hero owned, so a script must not be able to spam it.
return {
	name = "auto-fill requests are limited to one a second",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(30)
		local alice = server:join(u:account(1001, "Alice"))
		alice:invoke("HubRequest", "get")
		local passed = 0
		for _ = 1, 10 do
			local ok, reply = alice:invoke("HubRequest", "autoFill")
			passed += if ok and reply and reply.ok then 1 else 0
		end
		t.check(passed >= 1 and passed <= 2, "10 requests in a row: " .. passed .. " went through")
		u:advance(2)
		local ok, reply = alice:invoke("HubRequest", "autoFill")
		t.check(ok and reply and reply.ok, "works again after a pause")
	end,
}
