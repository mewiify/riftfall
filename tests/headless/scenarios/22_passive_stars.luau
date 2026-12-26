-- The Passive window: a hero's passive at 1 to 5 stars, opened from the hero card on the Units page.
return {
	name = "passive window: the numbers at every star",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local client = server:join(u:account(1601, "Uma"))
		u:advance(5)
		local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
		local Rules = server:module("ReplicatedStorage.Shared.Progression.Rules")
		local Heroes = server:module("ReplicatedStorage.Shared.Combat.HeroData")
		data.tutorialDone, data.stage = true, 6
		for id in Heroes do
			data.heroes[id] = data.heroes[id] or Rules.newHero()
			data.heroes[id].stars = 3
		end
		data.heroes.Guard.stars, data.heroes.Guard.evo = 5, "Tough"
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
				u:advance(1)
			end
		end
		local function plain(): string
			local text = client.gui:FindFirstChild("PassiveText", true)
			return if text then (string.gsub(text.Text, "<[^>]+>", "")) else ""
		end
		local function has(name: string, want: string): boolean
			for _, o in find(name):GetDescendants() do
				if o:IsA("TextLabel") and o.Text == want then
					return true
				end
			end
			return false
		end

		press("GoUnits")
		press("TileGuard")
		press("Skill1")
		t.check(has("Star5", "Yours") and has("Star5", "17%") and has("Star1", "9%"), "Guard's numbers at 1 and 5 stars")
		t.check(plain():find("17%", 1, true) and plain():find("Evolved, Tough", 1, true), "Guard's own text: " .. plain())
		press("Star1")
		t.check(plain():find("9%", 1, true) and not plain():find("Evolved", 1, true), "Guard's text at 1 star: " .. plain())
		press("Cancel")

		-- A hero with two growing numbers, short of max stars.
		press("Back")
		press("TileLancer")
		press("Skill1")
		t.check(has("Star3", "Yours") and has("Star3", "33%") and has("Star3", "18%"), "Lancer's numbers at 3 stars")
		t.check(has("Star5", "49%") and has("Star5", "26%") and not has("Star5", "Yours"), "Lancer's numbers at 5 stars")
		t.check(plain():find("for 33% of my attack", 1, true), "Lancer's text at 3 stars: " .. plain())
		press("Star5")
		t.check(plain():find("for 49% of my attack", 1, true), "Lancer's text at 5 stars: " .. plain())
		t.clean(u)
	end,
}
