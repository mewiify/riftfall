return {
	name = "probe",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local c = server:join(u:account(5001, "Pat"))
		u:advance(5)
		local data = server:module("ServerScriptService.Server.PlayerData").get(c.player)
		data.tutorialDone = true
		c:loadScreens()
		u:advance(10)
		c:fire("BattleAction", "ready")
		u:advance(5)
		c:fire("BattleAction", "setAuto", true)
		c:fire("BattleAction", "start", 1)
		for i = 1, 40 do u:advance(3) end
		local types = {}
		for _, a in c:received("BattleEvent") do table.insert(types, tostring(type(a[1]) == "table" and a[1].type)) end
		print(table.concat(types, ","))
		t.clean(u)
	end,
}
