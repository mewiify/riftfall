-- Every main screen on a phone held sideways (an iPhone 16): text must be big enough to read and buttons big enough
-- to tap (Earl, 2026-12-23). Sizes are in points; text sizes are estimates (lib/Layout.luau).
local Layout = require("../lib/Layout")

local TEXT, SHORT_SIDE = 8, 23 -- the smallest text and the smallest side of a button. Most are well above.
-- Checked by eye instead: long single words in a narrow box, and marks inside pictures.
local SKIP_TEXT = { Shieldbearer = true, X = true }

return {
	name = "phone: text can be read and buttons can be tapped on every main screen",
	run = function(t)
		local u = t.universe({
			device = "phone",
			-- As the default phone, but Roblox shows more of its own buttons, which push the hub's top row right.
			screen = { width = 852, height = 393, notch = 59, home = 21, topbar = 58, menus = 160 },
		})
		local server = u:server()
		u:advance(5)
		local client = server:join(u:account(1601, "Uma"))
		server:join(u:account(1602, "Bob"))
		u:advance(5)
		local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
		local Rules = server:module("ReplicatedStorage.Shared.Progression.Rules")
		data.tutorialDone, data.stage = true, 16
		data.gold, data.gems, data.cores = 84320, 123456, 412
		for id in server:module("ReplicatedStorage.Shared.Combat.HeroData") do
			if not data.heroes[id] then
				data.heroes[id] = Rules.newHero()
			end
		end
		-- A full team, with an evolved hero.
		data.xp = 1e6
		data.heroes.Riftwalker.stars, data.heroes.Riftwalker.evo = 5, "Dot"
		-- Heroes ready to evolve: a Support has three options, and Guard paid for one of the old paths.
		data.heroes.Conductor.stars, data.heroes.Conductor.dupes = 5, 3
		data.heroes.Guard.stars, data.heroes.Guard.evo = 5, "A"
		data.team.Front, data.team.Back = { "Guard", "Duelist" }, { "Riftwalker", "Puppeteer", "Falconer" }
		client:loadScreens()
		u:advance(10)
		client:fire("BattleAction", "ready")
		u:advance(5)

		local function find(name: string): any
			local list = client:buttons()
			for i = #list, 1, -1 do -- the newest window last, so its Close comes first
				if list[i].Name == name or (list[i]:IsA("TextButton") and list[i].Text == name) then
					return list[i]
				end
			end
			return nil
		end
		local function press(name: string)
			local b = find(name)
			if not t.check(b ~= nil, name .. " is not on the screen") then
				return
			end
			client:tap(b)
			u:advance(2)
			for _ = 1, 6 do -- first-time tips
				local tip = find("GotIt")
				if not tip then
					break
				end
				u:advance(2)
				client:tap(tip)
				u:advance(2)
			end
		end
		-- The daily login window opens by itself.
		local rewards = client.gui:FindFirstChild("RewardsGui")

		-- Reads what is on the screen inside `roots` (ScreenGui names, or paths in them).
		local function measure(screen: string, roots: { string })
			local seen = 0
			for _, e in Layout.read(client.gui) do
				local inside = false
				for _, root in roots do
					if e.path:sub(1, #root + 1) == root .. "." then
						inside = true
					end
				end
				local clip = e.clip
				local shown = e.x + e.w > clip[1] and e.x < clip[3] and e.y + e.h > clip[2] and e.y < clip[4]
				if not inside or not shown then
					continue
				end
				seen += 1
				if e.text and not SKIP_TEXT[e.content] and e.text < TEXT then
					t.check(false, string.format("%s: \"%s\" is only %.1f points tall (%s)", screen, e.content, e.text, e.path))
				end
				if e.o:IsA("GuiButton") and math.min(e.w, e.h) < SHORT_SIDE then
					t.check(false, string.format("%s: button %s is only %.0f x %.0f points (%s)", screen, e.name, e.w, e.h, e.path))
				end
			end
			t.check(seen > 10, screen .. " drew almost nothing")
		end

		local HUB = { "RiftfallHubView.Content" }
		if rewards then
			rewards.Enabled = false
		end
		press("GoCampaign")
		measure("Campaign", HUB)
		press("HeroGuard")
		measure("Hero details", HUB)
		press("Skill1")
		measure("Passive at every star", HUB)
		press("Star2")
		measure("Passive at 2 stars", HUB)
		press("Cancel")
		press("StarUp")
		measure("Evolution choice", HUB)
		press("PickTough") -- free, he already paid
		u:advance(2)
		t.check(data.heroes.Guard.evo == "Tough" and data.cores == 412, "Guard did not get his free new evolution")
		press("Back")
		press("GoUnits")
		measure("Units", { "RiftfallHubView" })
		press("TileGuard")
		measure("Unit card", { "RiftfallHubView" })
		press("Skill1")
		measure("Passive from the unit card", { "RiftfallHubView" })
		press("Cancel")
		press("Back")
		press("GoModes")
		measure("Modes", HUB)
		press("ModeTower")
		measure("Tower", HUB)
		press("GoSummon")
		measure("Summon", HUB)
		press("Back")
		press("GoCampaign")
		press("GoSocial")
		u:advance(3)
		for _, tab in { "Friends", "Guild", "Chat", "Shop" } do
			for _, b in client:buttons() do
				if b:IsA("TextButton") and b.Text == tab and b:FindFirstAncestor("SocialGui") then
					client:tap(b)
					break
				end
			end
			u:advance(3)
			measure("Social " .. tab, { "SocialGui" })
		end
		client.gui:FindFirstChild("SocialGui").Enabled = false
		press("GoCodex")
		u:advance(3)
		measure("Codex", { "CodexGui" })
		press("Close")
		press("GoRewards")
		press("Daily")
		measure("Rewards", { "RewardsGui" })
		press(if find("Calendar !") then "Calendar !" else "Calendar")
		measure("Login calendar", { "RewardsGui" })
		if rewards then
			rewards.Enabled = false
		end

		press("Fight")
		u:advance(4)
		press("Skip") -- the story scene before the fight
		press("Confirm")
		u:advance(8)
		if rewards then
			rewards.Enabled = false
		end
		measure("Fight", { "RiftfallGui", "RiftfallHubView.Content" })
		-- The turn order starts after Social and ends before the gold.
		local social, strip = nil, nil
		for _, e in Layout.read(client.gui) do
			if e.path == "RiftfallHubView.Content.GoSocial" then
				social = e
			elseif e.name == "Turn1" then
				strip = e
			end
		end
		t.check(social and strip and strip.x >= social.x + social.w, "Social covers the start of the turn order")
		t.clean(u)
	end,
}
