-- Roblox's save servers go down while a player is joining and playing: nothing they earn is lost and no script
-- breaks; once saves work again their progress is written.
return {
	name = "saves: an outage while playing loses nothing",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(30)
		local cara = server:join(u:account(4004, "Cara"))
		cara:invoke("HubRequest", "get")
		local Featured = cara:require("ReplicatedStorage.Shared.Progression.Featured")

		u:failStores({ service = "DataStore", times = 10000, message = "503: DataStore request failed (service unavailable)" })
		local ok, summon = cara:invoke("HubRequest", "summon", { count = 1, featured = Featured.current(os.time()) })
		t.check(ok and summon.ok, "summoning during a save outage failed: " .. tostring(summon and summon.message))
		u:advance(120)
		u:clearFailures()
		u:advance(120) -- autosave catches up
		cara:leave()
		u:advance(30)
		server:shutdown()

		local again = u:server()
		u:advance(30)
		local back = again:join(u:account(4004))
		local _, now = back:invoke("HubRequest", "get")
		t.equal(now.view.gems, summon.view.gems, "gems after the outage")
		t.equal(#now.view.heroes, #summon.view.heroes, "heroes after the outage")
		t.clean(u, { allowErrors = { "503: DataStore" } })
	end,
}
