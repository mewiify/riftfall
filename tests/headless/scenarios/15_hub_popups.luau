-- One pop-up each time the player is back in the hub, Rift Cores hidden until some are earned, and a pop-up for
-- each new currency (Earl, 2026-12-22, feedback board 7a and 8a).
return {
	name = "one pop-up per return to the hub, and a pop-up for each new currency",
	run = function(t)
		local nextId = 7600
		local u, server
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
			u:advance(10)
			return client, data
		end
		-- The pop-up on screen: "calendar", "welcome", a tip's title, or nil.
		local function popup(client: any): string?
			local tip = client.gui:FindFirstChild("RiftfallTip")
			if tip then
				return tip:FindFirstChild("Title", true).Text
			end
			local rewards, welcome = client.gui:FindFirstChild("RewardsGui"), client.gui:FindFirstChild("WelcomeBackGui")
			return if rewards and rewards.Enabled then "calendar" elseif welcome and welcome.Enabled then "welcome" else nil
		end
		local function press(client: any, names: { string })
			for _, name in names do
				for _, b in client:buttons() do
					if b.Name == name then
						client:tap(b)
						u:advance(1)
						return
					end
				end
			end
			t.check(false, "no button " .. table.concat(names, "/"))
		end
		local function closePopup(client: any)
			u:advance(2) -- Got it takes taps after a moment
			press(client, { "GotIt", "Later", "Close" })
		end
		-- Leaves the home page (by Modes, which has no tip, unless a page is open already) and comes back.
		local function comeBack(client: any, from: string?)
			if not from then
				press(client, { "GoModes" })
			end
			press(client, { "GoCampaign", "Back" })
			u:advance(8)
		end
		local function chip(client: any, name: string): boolean
			local hub = client.gui:FindFirstChild("RiftfallHubView")
			for _, o in if hub then hub:GetDescendants() else {} do
				if o:IsA("TextLabel") and o.Text == name and client.visible(o) then
					return true
				end
			end
			return false
		end

		u = t.universe()
		server = u:server()
		u:advance(5)

		-- A new player: the calendar has the first turn, and nothing follows it until the next return.
		local ann, annData = join("Ann")
		t.equal(popup(ann), "calendar", "first pop-up after joining")
		closePopup(ann)
		u:advance(30)
		t.equal(popup(ann), nil, "a second pop-up in the same visit to the hub")

		-- A page opened in that same visit keeps its tip for the next time it opens after a return.
		press(ann, { "GoUnits" })
		u:advance(2)
		t.equal(popup(ann), nil, "a page tip in a visit that had its pop-up")
		comeBack(ann, "units")
		t.equal(popup(ann), nil, "a pop-up with nothing waiting")
		press(ann, { "GoUnits" })
		t.equal(popup(ann), "Leveling and stars", "the Units tip after a return")
		closePopup(ann)
		comeBack(ann, "units")
		press(ann, { "GoSummon" })
		t.equal(popup(ann), "Summoning", "the Summon tip after a return")
		closePopup(ann)

		-- Two new currencies: no Rift Cores in the bar before, one pop-up per return after.
		comeBack(ann, "summon")
		local _, res = ann:invoke("HubRequest", "get")
		t.equal(res.view.coresKnown, false, "Rift Cores known before any were earned")
		annData.cores, annData.shards = 77, 1
		_, res = ann:invoke("HubRequest", "get")
		t.equal(res.view.coresKnown, true, "Rift Cores known once earned")
		t.check(not chip(ann, "77"), "the bar showed Rift Cores before the hub refreshed")
		comeBack(ann)
		ann:run(function()
			ann.gui.RiftfallHub.DevControl:Invoke("refresh")
		end)
		u:advance(3)
		t.check(chip(ann, "77"), "the bar shows Rift Cores once earned")
		t.equal(popup(ann), "New currency: Rift Cores", "the first new-currency pop-up")
		closePopup(ann)
		u:advance(20)
		t.equal(popup(ann), nil, "the second currency came in the same visit")
		comeBack(ann)
		t.equal(popup(ann), "New currency: hero shards", "the second new-currency pop-up")
		closePopup(ann)
		t.check(annData.tips.cores and annData.tips.shards, "the currency pop-ups were not saved as seen")
		annData.cores = 0
		_, res = ann:invoke("HubRequest", "get")
		t.equal(res.view.coresKnown, true, "Rift Cores known after spending them all")
		comeBack(ann)
		t.equal(popup(ann), nil, "a currency pop-up came twice")
		t.clean(u)

		-- Back after 3 hours: the calendar, then the welcome-back window on the next return, and only once.
		u = t.universe()
		server = u:server()
		u:advance(5)
		local cat = join("Cat", function(data)
			data.stage = 5
			data.lastOfflineClaim -= 3 * 3600
		end)
		t.equal(popup(cat), "calendar", "first pop-up after being away")
		closePopup(cat)
		u:advance(150)
		t.equal(popup(cat), nil, "the welcome-back window came in the calendar's visit")
		comeBack(cat)
		t.equal(popup(cat), "welcome", "the welcome-back window on the next return")
		closePopup(cat)
		comeBack(cat)
		t.equal(popup(cat), nil, "a third pop-up")
		t.clean(u)

		-- Not during a fight, and not while Retry passes through the hub.
		u = t.universe()
		server = u:server()
		u:advance(5)
		local ben, benData = join("Ben")
		closePopup(ben)
		benData.tips.turnOrder, benData.tips.rows, benData.tips.abilities, benData.tips.combo = true, true, true, true
		benData.cores = 5
		ben:fire("BattleAction", "start", 1)
		ben:fire("BattleAction", "setAuto", true)
		ben:run(function()
			ben.gui.RiftfallHub.DevControl:Invoke("refresh")
		end)
		for _ = 1, 300 do
			if ben.gui:FindFirstChild("RiftfallResults") then
				break
			end
			local tip = popup(ben)
			t.check(tip ~= "New currency: Rift Cores", "a currency pop-up came during the fight")
			if tip then
				closePopup(ben)
			end
			u:advance(1)
		end
		t.check(ben.gui:FindFirstChild("RiftfallResults") ~= nil, "the fight never ended")
		u:advance(10)
		t.equal(popup(ben), nil, "a pop-up over the results")
		press(ben, { "Continue" })
		u:advance(30)
		if ben.gui:FindFirstChild("StoryGui") == nil then
			t.equal(popup(ben), "New currency: Rift Cores", "the pop-up after the fight")
		end
		t.clean(u)
	end,
}
