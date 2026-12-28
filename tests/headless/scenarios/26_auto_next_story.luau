-- Auto next skips the campaign's story scenes, before and after a fight (Earl, 2026-12-27). With it off they
-- still play, and a skipped scene plays later if the player turns Auto next off.
return {
	name = "Auto next skips the campaign story",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local alice = server:join(u:account(1801, "Alice"))
		u:advance(5)
		local PlayerData = server:module("ServerScriptService.Server.PlayerData")
		local Rules = server:module("ReplicatedStorage.Shared.Progression.Rules")
		local Story = server:module("ReplicatedStorage.Shared.Progression.Story")

		-- The first stage with a scene both before and after it.
		local empty = { Front = {}, Back = {} }
		local stage = 2
		while not (Story.scene(stage, "before", empty) and Story.scene(stage, "after", empty)) do
			stage += 1
		end
		local data = PlayerData.get(alice.player)
		data.tutorialDone, data.stage, data.xp = true, stage, 1e6
		for _, id in { "Guard", "Duelist", "Riftwalker", "Puppeteer", "Falconer" } do
			data.heroes[id] = data.heroes[id] or Rules.newHero()
			data.heroes[id].level = 500
		end
		data.team = { Front = { "Guard", "Duelist" }, Back = { "Riftwalker", "Puppeteer", "Falconer" } }
		alice:loadScreens()
		u:advance(10)
		alice:fire("BattleAction", "ready")
		u:advance(5)
		local gui = alice.gui
		gui.RewardsGui.Enabled = false

		local function find(name: string): any
			local list = alice:buttons()
			for i = #list, 1, -1 do
				if list[i].Name == name then
					return list[i]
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
		local function press(name: string)
			closeTips()
			local b = find(name)
			if t.check(b ~= nil, name .. " is not on the screen") then
				alice:tap(b)
				u:advance(2)
			end
		end
		local function count(kind: string): number
			local n = 0
			for _, args in alice:received("BattleEvent") do
				if typeof(args[1]) == "table" and args[1].type == kind then
					n += 1
				end
			end
			return n
		end
		local function story(): any
			return gui:FindFirstChild("StoryGui")
		end
		local function skipStory()
			for _ = 1, 20 do -- a scene in parts skips one part at a time
				if story() == nil then
					return
				end
				press("Skip")
				press("Confirm")
			end
		end
		local function autoNext(on: boolean)
			alice:run(function()
				alice.player:SetAttribute("AutoNext", on)
			end)
			u:advance(1)
		end
		-- Wins the running fight and closes its results. True if a story scene opened after them.
		local function finish(): boolean
			alice:fire("BattleAction", "setAuto", true)
			local before = count("end")
			for _ = 1, 400 do
				u:advance(1)
				closeTips()
				if count("end") > before and find("Continue") then
					break
				end
			end
			press("Continue")
			u:advance(2)
			return story() ~= nil
		end

		-- On: the Fight button goes straight to the fight, and nothing plays after the win.
		autoNext(true)
		press("Fight")
		t.check(story() == nil, "a story scene opened before the fight with Auto next on")
		t.equal(count("start"), 1, "fights started with Auto next on")
		-- Surrender: a win would go on to the next stage by itself. The last stage (below) checks the scene after a win.
		alice:fire("BattleAction", "endBattle")
		u:advance(20)
		t.equal(alice.player:GetAttribute("AutoNext"), false, "Auto next after surrendering")

		-- Off: the scene that was skipped plays now, then the one after the win.
		press("Fight")
		t.check(story() ~= nil, "the skipped scene didn't play once Auto next was off")
		skipStory()
		t.check(story() == nil, "the scene never ended")
		t.equal(count("start"), 2, "fights started after the scene")
		t.check(finish(), "no story scene after the win with Auto next off")
		t.clean(u)

		-- The last stage has nothing to go on to, so its results screen shows even with Auto next on.
		local last = #server:module("ReplicatedStorage.Shared.Progression.Campaign")
		t.check(Story.scene(last, "after", empty) ~= nil, "the last stage has no ending scene to skip")
		skipStory()
		data.stage = last
		autoNext(true)
		alice:fire("BattleAction", "start", last)
		u:advance(2)
		t.check(not finish(), "the ending played with Auto next on")
		t.equal(count("start"), 3, "fights after the last stage")
		local ends = {}
		for _, args in alice:received("BattleEvent") do
			if typeof(args[1]) == "table" and args[1].type == "end" then
				table.insert(ends, args[1])
			end
		end
		t.check(#ends > 0 and ends[#ends].result == "win" and ends[#ends].firstClear == true, "the last stage wasn't won for the first time")
		t.clean(u)
	end,
}
