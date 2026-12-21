local Fake = require("../lib/Instance")
local roblox = require("@lune/roblox")

-- Menus open from every screen, a fight included, and the fight keeps going behind them (anywhere-nav).
-- Also: the Modes grid, the gear opening the full settings, and the sidebar dividers.
local HEROES = { "Guard", "Herbalist", "Stoker", "Pyre", "Brawler" }

local function ends(client: any): { any }
	local out = {}
	for _, args in client:received("BattleEvent") do
		local m = args[1]
		if typeof(m) == "table" and m.type == "end" then
			table.insert(out, m)
		end
	end
	return out
end

local function starts(client: any): number
	local n = 0
	for _, args in client:received("BattleEvent") do
		if typeof(args[1]) == "table" and args[1].type == "start" then
			n += 1
		end
	end
	return n
end

local function shown(client: any, name: string): any
	for _, b in client:buttons() do
		if b.Name == name then
			return b
		end
	end
	return nil
end

local function center(client: any): any
	return client.gui:FindFirstChild("RiftfallGui"):GetAttribute("Center")
end

return {
	name = "menus open from anywhere, a fight keeps running behind them and pays once",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local nextId = 7000
		local function join(name: string, setup: ((any) -> ())?): (any, any)
			nextId += 1
			local client = server:join(u:account(nextId, name))
			u:advance(5)
			local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
			data.tutorialDone = true
			if setup then
				setup(data)
			end
			client:loadScreens()
			u:advance(10)
			client:fire("BattleAction", "ready")
			u:advance(5)
			client:invoke("SettingsRequest", "set", { auto = true })
			client:fire("BattleAction", "setAuto", true)
			return client, data
		end
		local function fightUntilEnd(client: any, before: number, limit: number?)
			for _ = 1, limit or 120 do
				if #ends(client) > before then
					return
				end
				u:advance(2)
			end
		end
		local function press(client: any, name: string)
			local b = shown(client, name)
			if t.check(b ~= nil, "no " .. name .. " button to press") then
				client:tap(b)
			end
		end
		local function closeWindows(client: any)
			for _ = 1, 10 do
				u:advance(0.5) -- tips come one after another
				local close = shown(client, "GotIt") or shown(client, "Close")
				if not close then
					return
				end
				client:tap(close)
			end
		end

		-- 1. The battle screen has the hub's frame: the same 10 sidebar buttons, gear and chat, Auto and Speed.
		local pat, patData = join("Pat")
		closeWindows(pat)
		local goldBefore, gemsBefore = patData.gold, patData.gems
		pat:fire("BattleAction", "start", 1)
		u:advance(3)
		closeWindows(pat) -- first-time tips over the fight hold it until closed, as for a player
		t.equal(center(pat), "battle", "the fight did not take the middle of the screen")
		for _, name in { "GoModes", "GoUnits", "GoShop", "GoTrack", "GoNews", "GoEvents", "GoCampaign", "GoSummon", "GoRewards", "GoCodex", "Settings", "GoSocial", "Auto", "Speed", "Surrender" } do
			t.check(shown(pat, name) ~= nil, "battle screen: no " .. name .. " button")
		end
		for _, old in { "NavModes", "NavUnits", "NavEvents", "TopShop", "TopSocial", "OpenCodex" } do
			t.check(shown(pat, old) == nil, "battle screen: the old " .. old .. " button still shows")
		end

		-- 2. A page opened mid-fight: the fight keeps going, Back to battle shows and returns to it.
		press(pat, "GoCampaign")
		u:advance(1)
		t.equal(center(pat), "panel", "Campaign did not open during the fight")
		t.equal(#ends(pat), 0, "opening a page ended the fight")
		local back = shown(pat, "BackToBattle")
		if t.check(back ~= nil, "no Back to battle button on a page opened mid-fight") then
			pat:tap(back)
			u:advance(1)
			t.equal(center(pat), "battle", "Back to battle did not go back to the fight")
		end

		-- 3. Windows (Rewards, Codex, Shop, settings, chat) open mid-fight too, and the fight goes on.
		for _, name in { "GoRewards", "GoCodex", "GoShop", "Settings", "GoSocial" } do
			local b = shown(pat, name)
			if t.check(b ~= nil, name .. " is missing mid-fight") then
				pat:tap(b)
				u:advance(1)
				closeWindows(pat)
			end
		end
		t.equal(#ends(pat), 0, "opening windows ended the fight")
		t.equal(starts(pat), 1, "a second fight started")

		-- 4. The fight ends while a page is open: one end, paid once, and the player stays on the page.
		press(pat, "GoModes")
		u:advance(1)
		pat:fire("BattleAction", "start", 1) -- a second start while one runs is refused
		fightUntilEnd(pat, 0)
		u:advance(10)
		local done = ends(pat)
		t.equal(#done, 1, "end messages for one fight")
		t.equal(starts(pat), 1, "fights started")
		local paid = done[1] and done[1].rewards or {}
		t.equal(patData.gold - goldBefore, paid.gold or 0, "gold paid for one fight")
		t.equal(patData.gems - gemsBefore, paid.gems or 0, "gems paid for one fight")
		t.equal(center(pat), "panel", "the player was pulled off the page they opened")
		local goldAfter = patData.gold
		press(pat, "GoCampaign")
		u:advance(30)
		t.equal(patData.gold, goldAfter, "gold changed again after the fight was paid")

		-- 5. Surrender works as before: one tap asks, the second ends the fight with no pay.
		pat:fire("BattleAction", "start", 1)
		u:advance(3)
		closeWindows(pat)
		local surrender = shown(pat, "Surrender")
		if t.check(surrender ~= nil, "no Surrender button") then
			local gold = patData.gold
			pat:tap(surrender)
			u:advance(0.5)
			t.equal(#ends(pat), 1, "one tap on Surrender ended the fight")
			press(pat, "Surrender")
			fightUntilEnd(pat, 1, 20)
			local last = ends(pat)[2]
			t.equal(last and last.result, "quit", "the second tap did not surrender")
			t.equal(patData.gold, gold, "a surrendered fight paid gold")
		end

		-- 6. A full team at max level and stars: a fight that ends behind the Units page pays once.
		local max, maxData = join("Max", function(data)
			for _, id in HEROES do
				data.heroes[id] = { level = 30, stars = 5, dupes = 0, goldSpent = 0, coresSpent = 0 }
			end
			data.team = { Front = { HEROES[1], HEROES[4] }, Back = { HEROES[2], HEROES[3], HEROES[5] } }
		end)
		closeWindows(max)
		local maxGold = maxData.gold
		max:fire("BattleAction", "start", 1)
		u:advance(3)
		closeWindows(max) -- first-time tips over the fight hold it until closed, as for a player
		local units = shown(max, "GoUnits")
		if t.check(units ~= nil, "no Units button mid-fight") then
			max:tap(units)
		end
		fightUntilEnd(max, 0)
		u:advance(10)
		t.equal(#ends(max), 1, "end messages (full max team)")
		t.equal(maxData.gold - maxGold, (ends(max)[1] and ends(max)[1].rewards or {}).gold or 0, "gold (full max team)")
		for _, id in HEROES do
			t.equal(maxData.heroes[id].level, 30, id .. " level after the fight")
			t.equal(maxData.heroes[id].stars, 5, id .. " stars after the fight")
		end

		-- 7. An empty team starts nothing, from the hub or with junk from the client.
		local ed, edData = join("Ed", function(data)
			data.team = { Front = {}, Back = {} }
		end)
		local edGold = edData.gold
		for _, junk in { 1, 0 / 0, -1, 1e9, "1", {} } do
			ed:fire("BattleAction", "start", junk)
		end
		u:advance(5)
		t.equal(starts(ed), 0, "fights started with an empty team or junk input")
		t.equal(edData.gold, edGold, "gold changed with no fight")

		-- 8. Leaving mid-fight, with a page open, saves without paying, and rejoining works.
		local lea, leaData = join("Lea")
		closeWindows(lea)
		local leaGold = leaData.gold
		lea:fire("BattleAction", "start", 1)
		u:advance(3)
		press(lea, "GoSummon")
		u:advance(1)
		local leaId = lea.player.UserId
		lea:leave()
		u:advance(15)
		local back2 = server:join(u:account(leaId, "Lea"))
		u:advance(5)
		local again = server:module("ServerScriptService.Server.PlayerData").get(back2.player)
		t.equal(again and again.gold, leaGold, "gold after leaving mid-fight")
		back2:fire("BattleAction", "ready")
		back2:fire("BattleAction", "start", 1)
		u:advance(3)
		t.equal(starts(back2), 1, "fights after rejoining")

		t.clean(u)

		-- 9. Hub screens: the gear opens the full settings, the Modes grid, the dividers.
		u = t.universe()
		server = u:server()
		u:advance(5)
		nextId = 7100
		local sam = join("Sam", function(data)
			data.stage = 25
		end)
		closeWindows(sam)
		press(sam, "Settings")
		u:advance(1)
		local settings = sam.gui:FindFirstChild("RiftfallSettings")
		t.check(settings and settings.Enabled, "the gear did not open the full settings")
		t.check(shown(sam, "Accept") == nil, "the gear still opens the small Settings popup")
		local words = {}
		for _, o in settings:GetDescendants() do
			if o:IsA("TextLabel") then
				words[o.Text] = true
			end
		end
		t.check(words["Auto retry"] and words["Auto next"], "full settings lack Auto retry or Auto next")
		local explained = false
		for text in words do
			explained = explained or (text:find("win moves on") ~= nil and text:find("loss tries again") ~= nil)
		end
		t.check(explained, "full settings lack the line that explains Auto retry with Auto next")
		closeWindows(sam)

		press(sam, "GoModes")
		u:advance(1)
		local order = { "DailyChallenge", "WeeklyChallenge", "Tower", "DuoTower", "BossChallenge", "Expeditions" }
		local cards = {}
		for i, key in order do
			local card = shown(sam, "Mode" .. key)
			if t.check(card ~= nil, "Modes has no " .. key .. " card") then
				cards[i] = card
			end
		end
		local soon = 0
		for _, o in sam.gui:GetDescendants() do
			if o.Name == "ModeComingSoon" then
				soon += 1
			end
		end
		t.equal(soon, 2, "Coming soon! cards filling the second row")
		if #cards == #order then
			local function at(o: any): (number, number)
				return o.Position.Y.Offset, o.Position.X.Offset
			end
			for i = 2, #order do
				local y1, x1 = at(cards[i - 1])
				local y2, x2 = at(cards[i])
				t.check(y2 > y1 or (y2 == y1 and x2 > x1), order[i] .. " is not after " .. order[i - 1])
			end
			local y1 = at(cards[1])
			local y5 = at(cards[5])
			t.check(y5 > y1, "Boss Challenge should start the second row (4 cards a row)")
			t.check(cards[1].Parent:IsA("ScrollingFrame"), "the Modes grid does not scroll")
		end
		if cards[1] then
			sam:tap(cards[1])
		end
		u:advance(1)
		local rewards = sam.gui:FindFirstChild("RewardsGui")
		t.check(rewards and rewards.Enabled, "the Daily Challenge card did not open the challenge")
		t.check(sam:button("Challenge") == nil or not sam.visible(sam:button("Challenge")), "Rewards still has a Challenge tab")
		closeWindows(sam)
		press(sam, "GoRewards")
		u:advance(1)
		t.check(sam:button("Challenge") == nil or not sam.visible(sam:button("Challenge")), "Rewards still has a Challenge tab")
		closeWindows(sam)
		press(sam, "GoEvents")
		u:advance(1)
		for _, b in sam:buttons() do
			for _, o in b:GetDescendants() do
				if o:IsA("TextLabel") and o.Text == "Weekly Challenge" then
					t.check(false, "Events still has a Weekly Challenge card")
				end
			end
		end

		-- Dividers: a whole screen pixel or more at any canvas scale, so none can round away.
		local UIKit = sam:require("StarterPlayer.StarterPlayerScripts.Client.UIKit")
		local hairline = UIKit and UIKit.hairline
		if t.check(hairline ~= nil, "UIKit has no hairline size for dividers") then
			for _, k in { 0.3, 0.45, 0.584, 0.9, 1, 1.37, 2 } do
				local real = hairline(k) * k
				t.check(real >= 1 and math.abs(real - math.floor(real + 0.5)) < 1e-6, string.format("divider at scale %.3f is %.2f px", k, real))
			end
		end
		local dividers = 0
		for _, o in sam.gui:GetDescendants() do
			if o.Name == "Divider" and o:FindFirstAncestor("RiftfallHubView") then
				dividers += 1
				local size = o.Size
				local thin = if size.X.Scale == 0 then size.X.Offset else size.Y.Offset
				t.check(thin ~= 1.5, "a sidebar divider still has the fixed 1.5 thickness")
			end
		end
		t.equal(dividers, 8, "dividers between the hub's 10 sidebar buttons")

		-- 10. A hero's darkening move: the dark covers the whole screen above the hub's frame, the hero stays lit.
		local ok, err = sam:run(function()
			local Spotlight = sam:require("StarterPlayer.StarterPlayerScripts.Client.Spotlight")
			local battle = sam.gui:FindFirstChild("RiftfallGui")
			battle:SetAttribute("Center", "battle")
			local field = Fake.new(sam.world, "Frame")
			field.Name = "TestField"
			field.Parent = battle
			local card = Fake.new(sam.world, "TextButton")
			card.Parent = field
			local body = Fake.new(sam.world, "Frame")
			body.Parent = card
			local layer = Fake.new(sam.world, "Frame")
			layer.Parent = field
			t.check(Spotlight.usable(field), "the battle field can't take the full-screen wash")
			local hidden = Fake.new(sam.world, "Frame")
			hidden.Name = "HiddenEffects"
			hidden.Parent = battle
			t.check(not Spotlight.usable(hidden), "reduced effects still darken the screen")
			local practice = Fake.new(sam.world, "Frame")
			practice.Parent = sam.gui
			t.check(not Spotlight.usable(practice), "a field outside the battle screen darkens it")

			local one = Spotlight.begin(field, body, { layer })
			local two = Spotlight.begin(field, body, {})
			one.wash(roblox.Color3.new(0, 0, 0), 0.3)
			local spot = sam.gui:FindFirstChild("RiftfallSpotlight")
			local hub = sam.gui:FindFirstChild("RiftfallHubView")
			if t.check(spot ~= nil and spot.Enabled, "no full-screen dark during the move") then
				t.check(spot.DisplayOrder > hub.DisplayOrder, "the dark is under the hub's frame and buttons")
				t.check(spot.IgnoreGuiInset and not spot.ClipToDeviceSafeArea, "the dark stops at the screen's safe area")
				local dark = spot:FindFirstChild("Dark")
				t.check(dark.Parent == spot and dark.Size.X.Scale == 1 and dark.Size.Y.Scale == 1 and dark.Size.X.Offset > 0 and dark.Position.X.Offset < 0, "the dark does not reach every edge")
				t.equal(dark.BackgroundTransparency, 0.3, "the wash's darkness")
				local lit = spot:FindFirstChild("Lit")
				t.check(card.Parent == lit and layer.Parent == lit, "the hero and the move are not lifted above the dark")
				t.check(lit.ZIndex > dark.ZIndex, "the lit layer is under the dark")
				t.check(lit:FindFirstChild("Halo").Visible, "no halo behind the hero")
				battle:SetAttribute("Center", "panel")
				one.wash(roblox.Color3.new(0, 0, 0), 0.3)
				t.check(not spot.Enabled, "the dark covers a menu opened mid-move")
				battle:SetAttribute("Center", "battle")
				battle:SetAttribute("Window", true)
				one.wash(roblox.Color3.new(0, 0, 0), 0.3)
				t.check(not spot.Enabled, "the dark covers a window (Shop, Codex, News, Rewards) opened mid-fight")
				battle:SetAttribute("Window", false)
				one.wash(roblox.Color3.new(0, 0, 0), 0.3)
				t.check(spot.Enabled, "the dark stayed off after the window closed")
			end
			one.finish()
			one.finish()
			t.check(card.Parent ~= field, "the hero went back while another move still holds them")
			two.finish()
			t.check(card.Parent == field, "the hero did not go back to the field")
			t.check(spot and not spot.Enabled, "the dark stayed after the move")
			-- The field is cleared (fight over) during a move: nothing breaks and the hero is not put back.
			local three = Spotlight.begin(field, body, {})
			three.wash(roblox.Color3.new(0, 0, 0), 0.5)
			field.Parent = nil
			three.finish()
			t.check(card.Parent ~= spot:FindFirstChild("Lit"), "a hero from a finished fight stays on screen")
		end)
		t.check(ok, "spotlight checks crashed: " .. tostring(err))
		t.clean(u)
	end,
}
