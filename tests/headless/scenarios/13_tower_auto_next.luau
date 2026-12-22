-- Auto next in the Tower and the Winter Tower: after a floor win the next floor starts by itself, and the
-- server checks every floor. Campaign Auto next is unchanged.
local function starts(client: any, mode: string): { number }
	local out = {}
	for _, args in client:received("BattleEvent") do
		local m = args[1]
		if typeof(m) == "table" and m.type == "start" and m.mode == mode then
			table.insert(out, m.fight)
		end
	end
	return out
end

local function messages(client: any, kind: string): { any }
	local out = {}
	for _, args in client:received("BattleEvent") do
		if typeof(args[1]) == "table" and args[1].type == kind then
			table.insert(out, args[1])
		end
	end
	return out
end

local function list(xs: { number }): string
	local parts = {}
	for _, x in xs do
		table.insert(parts, tostring(x))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function strength(data: any, level: number)
	for _, hero in data.heroes do
		hero.level = level
	end
end

-- Waits until the player has had `n` fights of a mode, or `seconds` pass.
local function waitFor(u: any, client: any, mode: string, n: number, seconds: number)
	for _ = 1, seconds do
		if #starts(client, mode) >= n then
			return
		end
		u:advance(1)
	end
end

return {
	name = "Auto next climbs the Tower and the Winter Tower",
	run = function(t)
		local nextId = 4000
		local function setup(auto: any): (any, any, any, any)
			local u = t.universe()
			local server = u:server()
			u:advance(5)
			nextId += 1
			local client = server:join(u:account(nextId, "Climber"))
			u:advance(5)
			local PlayerData = server:module("ServerScriptService.Server.PlayerData")
			local data = PlayerData.get(client.player)
			data.tutorialDone = true
			data.stage = 25
			strength(data, 500)
			client:fire("BattleAction", "ready")
			if auto ~= nil then
				client:fire("BattleAction", "setCampaignAuto", auto)
			end
			return u, client, data, PlayerData
		end

		-- Tower: floor after floor, then a loss stops it, and the floors won are saved.
		local u, c, data, PlayerData = setup("next")
		c:fire("BattleAction", "startTower")
		waitFor(u, c, "tower", 3, 600)
		t.equal(list(starts(c, "tower")):sub(1, 6), "{1,2,3", "Tower floors with Auto next")
		strength(data, 1)
		local before = #starts(c, "tower")
		u:advance(600)
		local after = #starts(c, "tower")
		t.check(after <= before + 1, "the Tower kept going after a loss: " .. list(starts(c, "tower")))
		t.equal(PlayerData.towerSeasonBest(data), after - 1, "Tower floors saved")
		u:advance(120)
		t.equal(#starts(c, "tower"), after, "a fight started after the climb stopped")
		t.clean(u)

		-- A campaign loss with only Auto next on stops that chain but keeps the switch, so the Tower still climbs
		-- afterwards (feedback board, 2026-12-21: the loss quietly turned Auto next off).
		u, c, data = setup("next")
		strength(data, 1)
		data.stage = 50
		c:fire("BattleAction", "start", 50)
		for _ = 1, 1200 do
			if #messages(c, "end") > 0 then
				break
			end
			u:advance(0.25)
		end
		local lost = messages(c, "end")[1]
		t.equal(lost and lost.result, "lose", "the campaign fight was lost")
		t.equal(lost and lost.campaignAuto, "next", "Auto next kept after a campaign loss")
		u:advance(60)
		t.equal(#starts(c, "campaign"), 1, "no campaign chain after the loss")
		strength(data, 500)
		c:fire("BattleAction", "startTower")
		waitFor(u, c, "tower", 2, 600)
		t.equal(list(starts(c, "tower")):sub(1, 4), "{1,2", "the Tower climbs after a campaign loss")
		t.clean(u)

		-- Tower with Auto next off, and with only Auto retry: one floor.
		for _, auto in { false, "replay" } :: { any } do
			u, c = setup(auto)
			c:fire("BattleAction", "startTower")
			u:advance(300)
			t.equal(list(starts(c, "tower")), "{1}", "Tower floors with Auto next off (" .. tostring(auto) .. ")")
			t.clean(u)
		end

		-- Tower: the season ends during the pause between floors, so the climb stops.
		u, c, data = setup("both")
		c:fire("BattleAction", "startTower")
		for _ = 1, 300 do
			if data.towerSeason.best >= 1 then
				break
			end
			u:advance(0.25)
		end
		data.towerSeason.best, data.towerBest = 0, 0 -- a new season: floor 1 is next again
		u:advance(300)
		t.equal(list(starts(c, "tower")), "{1}", "Tower floors after the season ended")
		t.clean(u)

		-- Tower: End Battle stops the climb and Auto next turns off on the client too.
		u, c = setup("next")
		c:fire("BattleAction", "startTower")
		u:advance(1)
		c:fire("BattleAction", "endBattle")
		u:advance(120)
		t.equal(list(starts(c, "tower")), "{1}", "Tower floors after End Battle")
		t.equal(c.player:GetAttribute("AutoNext"), nil, "attribute untouched without screens") -- server tells the client in the end message
		local ends = {}
		for _, args in c:received("BattleEvent") do
			if typeof(args[1]) == "table" and args[1].type == "end" then
				table.insert(ends, args[1])
			end
		end
		t.equal(ends[1] and ends[1].campaignAuto, false, "Auto next in the Tower's end message after End Battle")
		t.clean(u)

		-- The next floor's rules refuse the team: the win keeps its results screen and no chain starts.
		for _, mode in { "tower", "winter" } do
			u, c, data, PlayerData = setup("next")
			PlayerData.winterOpen = function()
				return true
			end
			local Rule = c.world:module("ReplicatedStorage.Shared.Progression.Tower")
			c:fire("BattleAction", if mode == "tower" then "startTower" else "startWinter")
			waitFor(u, c, mode, 1, 60)
			local real = Rule.teamProblem
			Rule.teamProblem = function()
				return "Too many heroes for this floor."
			end
			u:advance(300)
			t.equal(list(starts(c, mode)), "{1}", mode .. " floors after the next floor refused the team")
			t.equal(messages(c, "end")[1].replay, false, mode .. " replay flag when the next floor refuses the team")
			Rule.teamProblem = real
			t.clean(u)
		end

		-- Tower: the team becomes refused during the pause, so the hub is told the climb stopped.
		u, c = setup("next")
		local Tower = c.world:module("ReplicatedStorage.Shared.Progression.Tower")
		c:fire("BattleAction", "startTower")
		for _ = 1, 600 do
			if #messages(c, "end") > 0 then
				break
			end
			u:advance(0.25)
		end
		local realProblem = Tower.teamProblem
		Tower.teamProblem = function()
			return "Too many heroes for this floor."
		end
		u:advance(300)
		t.equal(messages(c, "end")[1].replay, true, "replay flag before the pause")
		t.equal(list(starts(c, "tower")), "{1}", "Tower floors after the team was refused in the pause")
		t.equal(messages(c, "replayStopped")[1] and messages(c, "replayStopped")[1].mode, "tower", "the hub was not told")
		Tower.teamProblem = realProblem
		t.clean(u)

		-- Surrendering a boss or weekly fight turns Auto next off on screen too.
		for _, action in { "startBoss", "startWeekly" } do
			u, c = setup(nil)
			c:loadScreens()
			u:advance(5)
			c:run(function()
				c.player:SetAttribute("AutoNext", true)
			end)
			u:advance(1)
			c:fire("BattleAction", action)
			u:advance(1)
			c:fire("BattleAction", "endBattle")
			u:advance(60)
			t.equal(#messages(c, "start"), 1, action .. " fights")
			t.equal(c.player:GetAttribute("AutoNext"), false, "Auto next switch after surrendering " .. action)
			t.clean(u)
		end

		-- End Battle in the pause between two floors turns the switch off on screen too.
		u, c = setup(nil)
		c:loadScreens()
		u:advance(5)
		c:run(function()
			c.player:SetAttribute("AutoNext", true)
		end)
		u:advance(1)
		c:fire("BattleAction", "startTower")
		for _ = 1, 600 do
			if #messages(c, "end") > 0 then
				break
			end
			u:advance(0.25)
		end
		c:fire("BattleAction", "endBattle")
		u:advance(60)
		t.equal(#messages(c, "start"), 1, "Tower fights after End Battle in the pause")
		t.equal(c.player:GetAttribute("AutoNext"), false, "Auto next switch after End Battle in the pause")
		t.clean(u)

		-- Bad input: junk settings don't chain, and a start can't pick its floor.
		u, c = setup(nil)
		for _, junk in { "floor", 5, {}, true, "next " } :: { any } do
			c:fire("BattleAction", "setCampaignAuto", junk)
		end
		c:fire("BattleAction", "startTower", 40)
		u:advance(300)
		t.equal(list(starts(c, "tower")), "{1}", "Tower floors after junk settings and a picked floor")
		t.clean(u)

		-- Winter Tower: floor after floor, then the event ends and the climb stops.
		u, c, data, PlayerData = setup("next")
		local open = true
		PlayerData.winterOpen = function()
			return open
		end
		c:fire("BattleAction", "startWinter")
		waitFor(u, c, "winter", 3, 600)
		t.equal(list(starts(c, "winter")):sub(1, 6), "{1,2,3", "Winter floors with Auto next")
		open = false
		u:advance(600)
		local winterAfter = #starts(c, "winter")
		u:advance(300)
		t.equal(#starts(c, "winter"), winterAfter, "Winter floors after the event ended")
		t.clean(u)

		-- Winter Tower: a loss ends the run and the climb.
		u, c, data, PlayerData = setup("next")
		PlayerData.winterOpen = function()
			return true
		end
		strength(data, 1)
		c:fire("BattleAction", "startWinter", "continue")
		u:advance(600)
		t.equal(list(starts(c, "winter")), "{1}", "Winter floors after a loss")
		t.clean(u)

		-- Campaign Auto next is unchanged: on to the next unlocked stage.
		u, c, data = setup("next")
		data.stage = 3
		c:fire("BattleAction", "start", 1)
		waitFor(u, c, "campaign", 3, 900)
		t.equal(list(starts(c, "campaign")):sub(1, 6), "{1,2,3", "campaign stages with Auto next")
		t.clean(u)
	end,
}
