-- Auto-fill on every team screen (Earl, 2026-12-23): each mode's team on the Units page, within the Tower floor's
-- rules, plus Expeditions and the Daily Challenge.
return {
	name = "auto-fill fills the team of every mode",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local client = server:join(u:account(1901, "Ada"))
		u:advance(5)
		local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
		local Shared = "ReplicatedStorage.Shared."
		local Rules = server:module(Shared .. "Progression.Rules")
		local Tower = server:module(Shared .. "Progression.Tower")
		local HeroData = server:module(Shared .. "Combat.HeroData")
		data.tutorialDone, data.stage, data.campaignDone, data.xp = true, 50, true, Rules.xpForLevel(30)
		for id in HeroData do
			data.heroes[id] = data.heroes[id] or Rules.newHero()
			data.heroes[id].level = if HeroData[id].rarity == "Common" then 1 else 20 -- a plain pick would break Humble
		end
		-- The next Tower floor is the first Humble one: only Commons and Rares may fight.
		local humble = 1
		while not (Tower.floor(humble).rules[1] and Tower.floor(humble).rules[1].id == "Humble") do
			humble += 1
		end
		data.towerBest = humble - 1
		server:module("ServerScriptService.Server.PlayerData").towerSeasonBest(data) -- sets the season
		data.towerSeason.best = humble - 1
		client:loadScreens()
		u:advance(10)
		client:fire("BattleAction", "ready")
		u:advance(5)

		local function find(name: string): any
			for _, b in client:buttons() do
				if b.Name == name or (b:IsA("TextButton") and b.Text == name) then
					return b
				end
				for _, o in b:GetDescendants() do
					if o:IsA("TextLabel") and o.Text == name then
						return b
					end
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
		local function closePopups()
			u:advance(3)
			for _, name in { "GotIt", "Later" } do
				if find(name) then
					press(name)
				end
			end
			local rewards = client.gui:FindFirstChild("RewardsGui")
			if rewards and rewards.Enabled then
				press("Close")
			end
		end
		closePopups()

		for i, key in { "towerTeam", "bossTeam", "duoTeam" } do
			press("GoUnits")
			closePopups()
			for _ = 1, i do
				press("NextTeam")
			end
			press("ClearParty")
			press("AutoFill")
			press("SaveParty")
			local team = data[key]
			t.equal(#team.Front + #team.Back, 5, key .. " after Auto-fill and Save party")
			if key == "towerTeam" then
				t.equal(Tower.teamProblem(Tower.floor(humble), team), nil, "the Tower team on a Humble floor")
			end
			press("GoCampaign")
			closePopups()
		end

		press("GoModes")
		press("Weekly Challenge")
		press("Edit team")
		closePopups()
		press("AutoFill")
		press("SaveParty")
		t.equal(#data.weeklyTeam.Front + #data.weeklyTeam.Back, 5, "weekly team after Auto-fill and Save party")

		press("GoModes")
		press("Expeditions")
		press("ExpeditionFill")
		press("Send")
		t.equal(#data.expeditions.away, 1, "expeditions out after Auto-fill and Send")

		local rewards = client.gui:FindFirstChild("RewardsGui")
		client:run(function()
			rewards.OpenRewards:Invoke("challenge")
		end)
		u:advance(3)
		press("ChallengeFill")
		press("ChallengeFight")
		u:advance(3)
		local started = client:last("BattleEvent")
		t.check(started ~= nil and not rewards.Enabled, "the Daily Challenge starts with the filled team")
		t.clean(u)
	end,
}
