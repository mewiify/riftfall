-- An exploiter can send anything through a remote. Every remote gets wrong types, missing values, huge strings,
-- NaN and deep tables, and the server must answer or ignore them without a script error.
local JUNK = {
	{},
	{ 0 },
	{ -1 },
	{ 0 / 0 },
	{ math.huge },
	{ "" },
	{ string.rep("x", 100000) },
	{ true },
	{ {} },
	{ { 1, 2, 3 } },
	{ { a = { b = { c = { d = {} } } } } },
}

return {
	name = "remotes survive junk from an exploiter",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(30)
		local eve = server:join(u:account(7007, "Eve"))
		eve:invoke("HubRequest", "get")
		-- the first argument is usually an action name: try every real-looking one with junk after it
		local actions = { "get", "summon", "levelUp", "starUp", "evolve", "reset", "claimChest", "buy", "equip", "claim", "send", "join", "duoQueue", "startDuo", "echoQueue", "redeem" }
		local count = 0
		for name, remote in server:remotes() do
			local isFunction = remote.ClassName == "RemoteFunction"
			if remote.ClassName ~= "RemoteEvent" and not isFunction then
				continue
			end
			local calls = {}
			for _, junk in JUNK do
				table.insert(calls, junk)
				for _, action in actions do
					table.insert(calls, { action, table.unpack(junk) })
				end
			end
			for _, args in calls do
				count += 1
				if isFunction then
					eve:invoke(name, table.unpack(args))
				else
					pcall(eve.fire, eve, name, table.unpack(args))
				end
				u:advance(0.2) -- stay under the rate limits so the handlers really run
				if not eve.connected then
					eve = server:join(u:account(7007))
					u:advance(10)
				end
			end
		end
		t.note(`{count} junk calls sent`)
		t.clean(u, { ignoreWarnings = { "about 100 KB" } }) -- the junk itself is the big message
	end,
}
