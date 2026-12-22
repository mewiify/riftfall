-- The Units page on a player's screen: the next stage's enemies, the heart on a hero's card, and the saved team
-- buttons with and without the Rift Pass (Earl, 2026-12-22).
return {
	name = "units page: next enemies, favorites and saved team buttons",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local client = server:join(u:account(1601, "Uma"))
		u:advance(5)
		local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
		data.tutorialDone, data.stage = true, 6
		client:loadScreens()
		u:advance(10)
		client:fire("BattleAction", "ready")
		u:advance(5)

		local function find(name: string): any
			for _, b in client:buttons() do
				if b.Name == name then
					return b
				end
			end
			return nil
		end
		local function press(name: string)
			local b = find(name)
			if t.check(b ~= nil, name .. " is not on the screen") then
				client:tap(b)
				u:advance(2)
			end
		end

		press("GoUnits")
		t.check(find("Enemy5") ~= nil, "stage 1-6's five enemies on the Units page")
		press("SavedTeam2")
		t.equal(data.savedTeams.team, nil, "saved teams after tapping team 2 without the pass")
		press("Close")

		press("TileGuard")
		press("Favorite")
		t.equal(data.favorites.Guard, true, "Guard after tapping the heart")
		press("Favorite")
		t.equal(data.favorites.Guard, nil, "Guard after tapping the heart again")
		press("Back")

		client.player:SetAttribute("RiftPass", true)
		u:advance(2)
		press("SavedTeam2")
		t.equal(data.savedTeams.team and data.savedTeams.team.on, 2, "team in use after tapping team 2 with the pass")

		-- Unsaved changes go to the team they were made on.
		press("ClearParty")
		press("SavedTeam1")
		t.equal(data.savedTeams.team.on, 2, "team in use while the page asks about unsaved changes")
		press("Accept")
		t.equal(data.savedTeams.team.on, 1, "team in use after saving and switching")
		t.equal(#data.savedTeams.team.away["2"].Front, 0, "team 2 was saved empty")
		t.check(#data.team.Front > 0, "team 1 still has its heroes")
		t.clean(u)
	end,
}
