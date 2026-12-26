-- The rest of the screens on a phone held sideways: Robux Shop, Settings, News, Daily Challenge, Expeditions,
-- Weekly Challenge, Boss Challenge, Duo Tower, and the results of a fight. Same limits as 21_phone_sizes.
local Layout = require("../lib/Layout")

local TEXT, SHORT_SIDE = 8, 23

return {
	name = "phone: Shop, Settings, News, Daily Challenge, Expeditions, Duo and results can be read and tapped",
	run = function(t)
		local u = t.universe({
			device = "phone",
			screen = { width = 852, height = 393, notch = 59, home = 21, topbar = 58, menus = 160 },
		})
		local server = u:server()
		u:advance(5)
		local client = server:join(u:account(1601, "Uma"))
		local friend = server:join(u:account(1602, "Bob"))
		u:advance(5)
		local Rules = server:module("ReplicatedStorage.Shared.Progression.Rules")
		for _, c in { client, friend } do
			local data = server:module("ServerScriptService.Server.PlayerData").get(c.player)
			data.tutorialDone, data.stage, data.xp = true, 31, 1e6
			data.gold, data.gems, data.cores = 84320, 123456, 412
			for id in server:module("ReplicatedStorage.Shared.Combat.HeroData") do
				data.heroes[id] = data.heroes[id] or Rules.newHero()
			end
			for _, key in { "team", "duoTeam" } do
				data[key] = { Front = { "Guard", "Duelist" }, Back = { "Riftwalker", "Puppeteer", "Falconer" } }
			end
			data.duoSeason.best = 59 -- a late floor: ten enemies, rival heroes among them, with long numbers
		end
		client:loadScreens()
		u:advance(10)
		client:fire("BattleAction", "ready")
		u:advance(5)

		local function find(name: string, root: string?): any
			local list = client:buttons()
			for i = #list, 1, -1 do -- the newest window last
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
				if not tip then
					return
				end
				u:advance(2)
				client:tap(tip)
				u:advance(2)
			end
		end
		local function press(name: string, root: string?)
			local b = find(name, root)
			if t.check(b ~= nil, name .. " is not on the screen") then
				client:tap(b)
				u:advance(2)
				closeTips()
			end
		end
		-- The daily login window opens by itself.
		local function closeRewards()
			local rewards = client.gui:FindFirstChild("RewardsGui")
			if rewards then
				rewards.Enabled = false
			end
		end

		-- Reads what is on the screen inside one ScreenGui, or a path in it.
		local function measure(screen: string, root: string)
			local seen = 0
			for _, e in Layout.read(client.gui) do
				local clip = e.clip
				local shown = e.x + e.w > clip[1] and e.x < clip[3] and e.y + e.h > clip[2] and e.y < clip[4]
				if not shown or e.path:sub(1, #root + 1) ~= root .. "." then
					continue
				end
				seen += 1
				-- A Token is the letter drawn in place of a picture that isn't made yet.
				if e.text and e.content ~= "X" and not e.path:find(".Token.", 1, true) and e.text < TEXT then
					t.check(false, string.format("%s: \"%s\" is only %.1f points tall (%s)", screen, e.content, e.text, e.path))
				end
				if e.o:IsA("GuiButton") and math.min(e.w, e.h) < SHORT_SIDE then
					t.check(false, string.format("%s: button %s is only %.0f x %.0f points (%s)", screen, e.name, e.w, e.h, e.path))
				end
			end
			t.check(seen > 10, screen .. " drew almost nothing")
		end

		closeRewards()
		closeTips()
		press("GoShop")
		for _, tab in { "Gems", "Looks", "Track", "Pass" } do
			press(tab, "RiftfallShop")
			measure("Shop " .. tab, "RiftfallShop")
		end
		press("Close", "RiftfallShop")

		press("Settings")
		for _, tab in { "Sound", "Display", "Controls", "Battle" } do
			press(tab, "RiftfallSettings")
			measure("Settings " .. tab, "RiftfallSettings")
		end
		press("Close", "RiftfallSettings")

		press("GoNews")
		for _, tab in { "UpdatesTab", "CodesTab", "NowTab" } do
			press(tab)
			measure("News " .. tab, "NewsGui")
		end
		press("Close", "NewsGui")

		press("GoModes")
		press("ModeDailyChallenge")
		measure("Daily Challenge", "RewardsGui")
		press("ChallengeFill")
		measure("Daily Challenge with a team", "RewardsGui")
		closeRewards()

		local PAGE = "RiftfallHubView.Content"
		for _, mode in { "Expeditions", "WeeklyChallenge", "BossChallenge", "DuoTower" } do
			press("GoModes")
			press("Mode" .. mode)
			u:advance(1)
			measure(mode, PAGE)
		end
		friend:fire("BattleAction", "duoInvite", client.player.UserId)
		u:advance(2)
		measure("Duo invite", PAGE)
		press("Join")
		measure("Duo pair", PAGE)
		friend:fire("BattleAction", "duoLeave")
		u:advance(2)

		press("GoCampaign")
		closeRewards()
		press("Fight")
		u:advance(4)
		press("Skip") -- the story scene before the fight
		press("Confirm")
		closeRewards()
		press("Auto")
		for _ = 1, 60 do
			u:advance(4)
			closeRewards()
			closeTips()
			if client.gui:FindFirstChild("RiftfallResults") then
				break
			end
		end
		u:advance(3)
		measure("Results", "RiftfallResults")
		press("Details")
		measure("Battle log", "RiftfallBattleLog")
		t.clean(u)
	end,
}
