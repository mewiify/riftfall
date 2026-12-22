-- Favorites and the three saved teams of Rift Pass owners (Earl, 2026-12-22): only the server decides, and both
-- survive a rejoin on another server.
return {
	name = "favorites and saved teams: pass check, switching, rejoin",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local account = u:account(1501, "Tess")
		local client = server:join(account)
		u:advance(5)
		local function ask(action, arg)
			local ok, reply = client:invoke("HubRequest", action, arg)
			t.check(ok and type(reply) == "table", action .. " got no answer")
			return reply
		end

		local first = ask("get").view
		t.equal(first.teamNumber.team, 1, "team in use at the start")
		t.check(next(first.favorites) == nil, "favorites start empty")

		-- Favorites: owned heroes only, true or false only.
		t.check(ask("favorite", { id = "Guard", on = true }).view.favorites.Guard, "Guard pinned")
		t.equal(ask("favorite", { id = "Pyre", on = true }).ok, false, "pinning a hero the player doesn't own")
		t.equal(ask("favorite", { id = "Guard", on = "yes" }).ok, false, "a pin that is not true or false")
		t.equal(ask("favorite", "Guard").ok, false, "a pin that is not a table")

		-- Without the pass teams 2 and 3 stay shut.
		t.equal(ask("useTeam", { which = "team", n = 2 }).ok, false, "team 2 without the Rift Pass")
		client.player:SetAttribute("RiftPass", true)
		for _, bad in { { which = "heroes", n = 2 }, { which = "team", n = 4 }, { which = "team", n = 1.5 }, { which = "team" }, {} } do
			t.equal(ask("useTeam", bad).ok, false, "a bad request")
		end
		u:advance(2)

		local reply = ask("useTeam", { which = "team", n = 2 })
		t.check(reply.ok, "team 2 with the pass: " .. tostring(reply.message))
		t.equal(reply.view.teamNumber.team, 2, "team in use")
		t.equal(#reply.view.team.Back, #first.team.Back, "team 2 starts as a copy")
		t.check(ask("setTeam", { Front = { "Guard" }, Back = {} }).ok, "saving team 2")
		reply = ask("useTeam", { which = "team", n = 1 })
		t.equal(#reply.view.team.Back, #first.team.Back, "team 1 is untouched")
		t.check(ask("useTeam", { which = "winterTeam", n = 3 }).view.teamNumber.winterTeam == 3, "the event team has its own three")
		ask("useTeam", { which = "team", n = 2 })

		client:leave()
		u:advance(10)
		server = u:server()
		u:advance(5)
		client = server:join(account)
		u:advance(5)
		local again = ask("get").view
		t.check(again.favorites.Guard == true, "Guard is still pinned after rejoining")
		t.equal(again.teamNumber.team, 2, "team in use after rejoining")
		t.equal(#again.team.Back, 0, "team 2 after rejoining")
		-- The pass is gone (the attribute is new here): the team in use stays, and team 1 can still be reached.
		reply = ask("useTeam", { which = "team", n = 1 })
		t.check(reply.ok and #reply.view.team.Back == #first.team.Back, "back to team 1 without the pass")
		t.clean(u)
	end,
}
