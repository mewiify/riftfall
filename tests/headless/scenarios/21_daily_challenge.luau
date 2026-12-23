-- The Daily Challenge on the Units page (Gabr, 2026-12-22): only today's 10 heroes, owned or not, a full team
-- starts the fight, the player's saved teams never change, and a beaten challenge is locked.
return {
	name = "daily challenge: picks its team on the Units page",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local client = server:join(u:account(2101, "Dana"))
		u:advance(5)
		local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
		local DailyChallenge = server:module("ServerScriptService.Server.DailyChallenge")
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
		local function tiles(): { string }
			local ids = {}
			for _, b in client:buttons() do
				if b.Name:sub(1, 4) == "Tile" then
					table.insert(ids, b.Name:sub(5))
				end
			end
			table.sort(ids)
			return ids
		end
		local function teamKey(): string
			return table.concat(data.team.Front, ",") .. "|" .. table.concat(data.team.Back, ",")
		end
		local function reads(text: string): boolean
			for _, o in client.gui:GetDescendants() do
				if o:IsA("TextLabel") and o.Text:find(text, 1, true) then
					return true
				end
			end
			return false
		end

		local before = teamKey()
		press("GoUnits")
		local unitsBefore = table.concat(tiles(), ",")
		press("GoModes")
		press("ModeDailyChallenge")
		u:advance(2)

		local _, answer = client:invoke("DailyRequest", "get")
		local entry
		for _, e in DailyChallenge.LIST do
			if e.name == answer.daily.challenge.name then
				entry = e
			end
		end
		local pool = table.clone(entry.pool)
		table.sort(pool)
		t.equal(table.concat(tiles(), ","), table.concat(pool, ","), "heroes on the Daily Challenge page")
		t.check(reads(entry.name), "the challenge's name")
		t.check(find("Enemy1") ~= nil, "enemies as picture cards")
		for _, name in { "StarUpAll", "SavedTeam1", "SaveParty", "Index" } do
			t.equal(find(name), nil, name .. " on the Daily Challenge page")
		end

		local unowned = 0
		for _, row in { "Front", "Back" } do
			for _, id in entry.answer[row] do
				unowned += if data.heroes[id] then 0 else 1
				press("Tile" .. id)
				for _, name in { "LevelUp", "StarUp", "BuyCopy", "Reset", "Favorite" } do
					t.equal(find(name), nil, name .. " on a challenge hero's card")
				end
				for _, b in client:buttons() do -- the card's own "Back" button has the same name as its Back row button
					local caption = b.Name == row and b:FindFirstChild("Caption")
					if caption and caption.Text == row .. " row" then
						client:tap(b)
						break
					end
				end
				u:advance(1)
			end
		end
		t.check(unowned > 0, "the team has a hero the player does not own")
		t.equal(teamKey(), before, "the saved team after picking")

		-- The picks stay out of the Units page, and are still here on the way back.
		press("GoUnits")
		t.equal(table.concat(tiles(), ","), unitsBefore, "heroes on the Units page after picking")
		press("GoModes")
		press("ModeDailyChallenge")
		u:advance(2)
		press("ChallengeFight")
		u:advance(3)
		local function sent(kind: string): any
			for _, args in client:received("BattleEvent") do
				if type(args[1]) == "table" and args[1].type == kind and args[1].mode == "dailyChallenge" then
					return args[1]
				end
			end
			return nil
		end
		t.check(sent("start") ~= nil, "a full team starts the fight")
		for _ = 1, 60 do
			if not sent("end") then
				u:advance(10)
			end
		end
		u:advance(5)
		t.equal(sent("end") and sent("end").result, "win", "the answer's result")
		t.equal(teamKey(), before, "the saved team after the fight")

		-- Beaten: the page is locked until tomorrow.
		press("GoModes")
		press("ModeDailyChallenge")
		u:advance(2)
		t.check(reads("Done for today") and reads("New day in"), "the done message and reset time")
		t.equal(find("ChallengeFight"), nil, "Fight on a beaten challenge")
		t.equal(#tiles(), 0, "heroes to pick on a beaten challenge")
		t.clean(u)
	end,
}
