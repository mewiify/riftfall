-- The Studio dev panel (DevService) must reach fights that use a mode's own saved team (Weekly, events), and
-- must keep every saved team legal when it takes heroes away.
return {
	name = "dev panel cheats work with every saved team",
	run = function(t)
		local u = t.universe({ studio = true })
		local server = u:server()
		u:advance(30)
		local dev = server:join(u:account(5005, "Dev"))
		u:advance(10)
		local PlayerData = server:module("ServerScriptService.Server.PlayerData")
		local data = PlayerData.get(dev.player)
		if not t.check(data ~= nil, "no save data") then
			return
		end
		local function ask(action, arg)
			local ok, reply = dev:invoke("DevRequest", action, arg)
			return ok and reply and reply.ok, reply and reply.message
		end
		t.check(ask("maxAccount"), "maxAccount failed")
		dev:invoke("SettingsRequest", "set", { auto = false })
		dev:fire("BattleAction", "ready")
		u:advance(2)

		-- A Weekly team of its own (not the campaign team).
		local ok, reply = dev:invoke("HubRequest", "setWeeklyTeam", { Front = { "Guard" }, Back = {} })
		t.check(ok and reply and reply.ok, "couldn't save a weekly team: " .. tostring(reply and reply.message))
		dev:fire("BattleAction", "startWeekly")
		u:advance(2)
		local ended, why = ask("endFight", "lose")
		t.check(ended, "endFight couldn't find the weekly fight: " .. tostring(why))
		u:advance(30)
		local result = nil
		for _, e in dev:received("BattleEvent") do
			local m = e[1]
			if type(m) == "table" and m.type == "end" and m.mode == "weekly" then
				result = m.result
			end
		end
		t.equal(result, "lose", "weekly fight result after endFight lose")
		dev:fire("BattleAction", "leave")
		u:advance(5)

		-- Taking away a hero that is in the weekly and event teams clears those teams.
		dev:invoke("HubRequest", "setWinterTeam", { Front = { "Guard" }, Back = {} })
		t.check(ask("removeHero", "Guard"), "removeHero failed")
		data = PlayerData.get(dev.player) :: any
		for _, key in { "weeklyTeam", "winterTeam" } do
			for _, side in { "Front", "Back" } do
				for _, id in data[key][side] do
					t.check(data.heroes[id] ~= nil, key .. " still holds " .. id .. " after it was removed")
				end
			end
		end
		t.clean(u, { allowErrors = { "403" } })
	end,
}
