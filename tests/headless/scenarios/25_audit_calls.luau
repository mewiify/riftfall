-- Two of the Dec 26 audit's design calls: a Duo partner plays on after the other one surrenders, and friend gifts
-- from different days stack until they are opened or too old.
return {
	name = "audit calls: Duo surrender is for one player, friend gifts stack",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local alice, bob = server:join(u:account(1801, "Alice")), server:join(u:account(1802, "Bob"))
		u:advance(5)
		local PlayerData = server:module("ServerScriptService.Server.PlayerData")
		local Rules = server:module("ReplicatedStorage.Shared.Progression.Rules")
		local Duo = server:module("ReplicatedStorage.Shared.Progression.DuoTower")
		for _, client in { alice, bob } do
			local data = PlayerData.get(client.player)
			data.tutorialDone, data.stage = true, 31
			for id in server:module("ReplicatedStorage.Shared.Combat.HeroData") do
				data.heroes[id] = data.heroes[id] or Rules.newHero()
				data.heroes[id].level, data.heroes[id].stars = 100, 5
			end
			data.duoTeam = { Front = { "Guard", "Duelist" }, Back = { "Riftwalker", "Puppeteer", "Falconer" } }
		end
		local function got(client: any, kind: string): { any }
			local out = {}
			for _, args in client:received("BattleEvent") do
				if typeof(args[1]) == "table" and args[1].type == kind then
					table.insert(out, args[1])
				end
			end
			return out
		end

		Duo.TURN_SECONDS = 3000 -- only a choice, or giving up, ends a turn
		alice:fire("BattleAction", "duoInvite", 1802)
		u:advance(1)
		bob:fire("BattleAction", "duoAnswer", { userId = 1801, accept = true })
		u:advance(1)
		alice:fire("BattleAction", "setAuto", false)
		bob:fire("BattleAction", "setAuto", true)
		alice:fire("BattleAction", "startDuo")
		for _ = 1, 60 do
			u:advance(1)
			if #got(alice, "await") > 0 then
				break
			end
		end
		t.check(#got(alice, "await") > 0, "Alice never got a turn")
		alice:fire("BattleAction", "endBattle")
		u:advance(1)
		local mine = got(alice, "end")
		t.check(#mine == 1 and mine[1].result == "quit" and mine[1].rewards == nil, "Alice's fight didn't end for her")
		t.equal(#got(bob, "end"), 0, "Bob's fight ended with Alice's")
		local turnsForAlice, turnsForBob = #got(alice, "turn"), #got(bob, "turn")
		-- Alice is free: she can start her own fight while Bob's goes on.
		alice:fire("BattleAction", "start", 1)
		u:advance(3)
		t.equal(got(alice, "start")[#got(alice, "start")].mode, "campaign", "Alice's next fight")
		for _ = 1, 600 do
			u:advance(1)
			if #got(bob, "end") > 0 then
				break
			end
		end
		t.check(#got(bob, "turn") > turnsForBob, "Bob's fight stood still")
		local his = got(bob, "end")[1]
		t.check(his ~= nil and his.result == "win" and his.rewards ~= nil, "Bob wasn't paid for the win")
		t.check(turnsForAlice > 0 and #got(alice, "end") <= 2, "Alice heard about the end of a fight she left")
		alice:fire("BattleAction", "endBattle")
		u:advance(10)

		-- Both giving up ends the fight at once.
		local before = #got(bob, "start")
		alice:fire("BattleAction", "startDuo")
		u:advance(2)
		if t.check(#got(bob, "start") > before, "the pair couldn't fight again after one gave up") then
			alice:fire("BattleAction", "endBattle")
			bob:fire("BattleAction", "endBattle")
			u:advance(5)
			local ends = got(bob, "end")
			t.equal(ends[#ends].result, "quit", "the result after both gave up")
		end

		-- Friends: a gift a day, opened together on day 3.
		local function ask(client: any, action: string, arg: any?): any
			u:advance(2)
			local _, reply = client:invoke("SocialRequest", action, arg)
			return reply
		end
		ask(alice, "addFriend", 1802)
		ask(bob, "accept", 1801)
		for day = 1, 3 do
			if day > 1 then
				u:skip(86400)
				u:advance(5)
			end
			t.check(ask(alice, "gift", 1802).ok, "gift on day " .. day)
			t.check(not ask(alice, "gift", 1802).ok, "a second gift on day " .. day)
		end
		t.equal(ask(bob, "state").result.gifts, 3, "gifts waiting after three days")
		local gold = PlayerData.get(bob.player).gold
		t.check(ask(bob, "claimGifts").ok, "opening the gifts")
		t.equal(PlayerData.get(bob.player).gold - gold, 300, "gold from three gifts")
		t.check(not ask(bob, "claimGifts").ok, "opened twice")
		t.check(ask(alice, "gift", 1802).ok == false, "opening doesn't allow a second gift today")
		t.clean(u)
	end,
}
