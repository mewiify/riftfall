-- Screen fixes from the Dec 26 audit: story before a Next stage fight, windows closing for a Duo fight, unsent guild
-- text kept through updates, Auto shown right in the Daily Challenge, snow globes shown, evolved numbers in Preview,
-- and the event page's text before, during and after the event.
return {
	name = "audit screens: story, Duo windows, guild form, Daily Challenge Auto, snow globe, Preview, event text",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local alice, bob = server:join(u:account(1701, "Alice")), server:join(u:account(1702, "Bob"))
		u:advance(5)
		local PlayerData = server:module("ServerScriptService.Server.PlayerData")
		local Rules = server:module("ReplicatedStorage.Shared.Progression.Rules")
		local Heroes = server:module("ReplicatedStorage.Shared.Combat.HeroData")
		local Story = server:module("ReplicatedStorage.Shared.Progression.Story")
		local Events = server:module("ReplicatedStorage.Shared.Events")
		local event = Events.shown(u:clock())
		event.start, event.finish = u:clock() + 2 * 86400, u:clock() + 9 * 86400

		-- A stage whose next stage opens with a story scene.
		local stage = 31
		while not Story.scene(stage + 1, "before", { Front = {}, Back = {} }) or Story.scene(stage, "after", { Front = {}, Back = {} }) do
			stage += 1
		end
		for _, client in { alice, bob } do
			local data = PlayerData.get(client.player)
			data.tutorialDone, data.stage, data.xp = true, stage, 1e6
			for id in Heroes do
				data.heroes[id] = data.heroes[id] or Rules.newHero()
				data.heroes[id].level, data.heroes[id].stars = 100, 5
			end
			for _, key in { "team", "duoTeam" } do
				data[key] = { Front = { "Guard", "Duelist" }, Back = { "Riftwalker", "Puppeteer", "Falconer" } }
			end
		end
		PlayerData.get(alice.player).heroes.Guard.evo = "Health"
		alice:loadScreens()
		u:advance(10)
		alice:fire("BattleAction", "ready")
		bob:fire("BattleAction", "ready")
		u:advance(5)
		local gui = alice.gui
		local battle = gui:FindFirstChild("RiftfallGui")

		local function find(name: string, root: string?): any
			local list = alice:buttons()
			for i = #list, 1, -1 do
				local b = list[i]
				if (b.Name == name or (b:IsA("TextButton") and b.Text == name)) and (not root or b:FindFirstAncestor(root)) then
					return b
				end
			end
			return nil
		end
		local function closeTips()
			for _ = 1, 6 do
				local tip = find("GotIt")
				if tip then
					u:advance(2)
					alice:tap(tip)
					u:advance(2)
				end
			end
		end
		local function press(name: string, root: string?)
			local b = find(name, root)
			if t.check(b ~= nil, name .. " is not on the screen") then
				alice:tap(b)
				u:advance(2)
				closeTips()
			end
		end
		local function latest(kind: string): any
			local found = nil
			for _, args in alice:received("BattleEvent") do
				if typeof(args[1]) == "table" and args[1].type == kind then
					found = args[1]
				end
			end
			return found
		end
		local function shows(root: any, part: string): boolean
			for _, o in root:GetDescendants() do
				if (o:IsA("TextLabel") or o:IsA("TextButton")) and alice.visible(o) and string.find(o.Text, part, 1, true) then
					return true
				end
			end
			return false
		end
		gui.RewardsGui.Enabled = false
		closeTips()

		-- The event cards count down to an event that is on its way.
		press("GoEvents")
		t.check(shows(gui, "Opens in 1d") or shows(gui, "Opens in 2d"), "no countdown on the Events page")
		event.start, event.finish = u:clock() - 9 * 86400, u:clock() - 60
		alice:run(function()
			gui.RiftfallHub.DevControl:Invoke("refresh")
		end)
		u:advance(3)
		t.check(shows(gui, "This event is over"), "an event that ended isn't called over")

		-- The guild form survives an update from the server.
		gui.OpenSocial:Fire()
		u:advance(3)
		press("Guild", "SocialGui")
		local function field(hint: string): any
			for _, o in gui.SocialGui:GetDescendants() do
				if o:IsA("TextBox") and string.find(o.PlaceholderText, hint, 1, true) then
					return o
				end
			end
			return nil
		end
		field("letters").Text = "Rift Crew"
		press("Anyone can join", "SocialGui")
		bob:invoke("SocialRequest", "addFriend", 1701)
		u:advance(5)
		t.check(#alice:received("SocialEvent") > 0, "no update reached Alice")
		t.equal(field("letters").Text, "Rift Crew", "the guild name after an update")
		t.check(find("Ask to join", "SocialGui") ~= nil, "the Ask to join choice was lost")

		-- A Duo fight the partner starts closes what covers it.
		gui.RewardsGui.Enabled = true
		bob:fire("BattleAction", "duoInvite", 1701)
		u:advance(1)
		alice:fire("BattleAction", "duoAnswer", { userId = 1702, accept = true })
		u:advance(1)
		bob:fire("BattleAction", "startDuo")
		u:advance(2)
		if t.check(latest("start") ~= nil and latest("start").mode == "duo", "the Duo fight never started") then
			t.check(not gui.SocialGui.Enabled and not gui.RewardsGui.Enabled, "Social or Rewards covers the Duo fight")

			-- A unit inside a snow globe says so.
			local state = latest("start").state
			local unit = state.units[1]
			unit.trapped = 1
			server:remotes().BattleEvent:FireClient(alice.player, { type = "action", state = state, events = { { type = "trapped", target = unit.id, source = unit.id, turns = 1 } } })
			u:advance(0.5)
			t.check(shows(battle, "Trapped"), "no Trapped badge")
		end
		alice:fire("BattleAction", "endBattle")
		bob:fire("BattleAction", "endBattle")
		u:advance(20)

		-- The Daily Challenge always plays itself, so its Auto button is on, and pressing it changes no setting.
		alice:run(function()
			gui.RewardsGui.OpenRewards:Invoke("challenge")
		end)
		u:advance(3)
		local DailyChallenge = server:module("ServerScriptService.Server.DailyChallenge")
		local Dailies = server:module("ReplicatedStorage.Shared.Progression.Dailies")
		local _, daily = DailyChallenge.forDay(Dailies.dayNumber(u:clock()))
		local pick = { Front = { daily.pool[1], daily.pool[2] }, Back = { daily.pool[3], daily.pool[4], daily.pool[5] } }
		alice:fire("BattleAction", "startChallenge", pick)
		u:advance(1)
		if t.check(latest("start").mode == "dailyChallenge", "the Daily Challenge never started") then
			t.equal(battle:GetAttribute("BattleAuto"), true, "Auto in the Daily Challenge")
			battle.HubControls:Fire("Auto")
			t.equal(battle:GetAttribute("BattleAuto"), true, "Auto after pressing it in the Daily Challenge")
		end
		alice:fire("BattleAction", "endBattle")
		u:advance(20)
		gui.RewardsGui.Enabled = false

		-- Preview shows the evolved hero's own health.
		press("GoUnits")
		press("TileGuard")
		press("Showcase")
		local mult = Rules.multiplier(PlayerData.get(alice.player).heroes.Guard)
		local hp = math.floor(server:module("ReplicatedStorage.Shared.Combat.Evolutions").def(Heroes.Guard, "Guard.Health").hp * mult)
		t.check(shows(gui, hp .. " HP"), "Preview doesn't show the evolved health, " .. hp)

		-- Next stage tells the story of the stage it goes to.
		local preview = gui:FindFirstChild("PyreShowcase", true)
		if preview then
			preview:Destroy()
		end
		press("GoCampaign")
		alice:fire("BattleAction", "start", stage)
		alice:fire("BattleAction", "setAuto", true)
		for _ = 1, 400 do
			u:advance(1)
			closeTips()
			if find("Next") then
				break
			end
		end
		press("Next")
		t.check(gui:FindFirstChild("StoryGui") ~= nil, "Next stage skipped the story of stage " .. stage + 1)
		t.clean(u)
	end,
}
