-- A player waiting in the hub is moved to a fresh server before Roblox's 20 minute kick, and lands in the hub again.
local Instance = require("../lib/Instance")
local roblox = require("@lune/roblox")

local IDLE = 13 * 60

local function started(client: any): { any }
	local out = {}
	for _, args in client:received("BattleEvent") do
		if typeof(args[1]) == "table" and args[1].type == "start" then
			table.insert(out, args[1])
		end
	end
	return out
end

-- The hub loads once the save has, and only then says it is ready.
local function arrive(u: any, client: any)
	local PlayerData = client.world:module("ServerScriptService.Server.PlayerData")
	for _ = 1, 30 do
		u:advance(1)
		if PlayerData.get(client.player) then
			break
		end
	end
	client:fire("BattleAction", "ready")
end

return {
	name = "idle in the hub moves to a fresh server, and back to the hub",
	run = function(t)
		local nextId = 3000
		local function join(u: any, server: any, name: string, tutorial: boolean?): (any, any)
			nextId += 1
			local client = server:join(u:account(nextId, name))
			u:advance(5)
			local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
			if not tutorial then
				data.tutorialDone = true
				data.stage = 25 -- past the Duo and boss unlocks, so landing in farming by mistake would show
			end
			client:fire("BattleAction", "ready")
			return client, data
		end
		local function boot(opts: any?, serverOpts: any?): (any, any)
			local u = t.universe(opts)
			local server = u:server(serverOpts)
			u:advance(5)
			return u, server
		end

		-- Waiting in the hub: moved, lands in the hub with the save, and nothing starts by itself.
		local u, server = boot()
		local alice, aliceData = join(u, server, "Alice")
		aliceData.gold = 4321
		u:advance(IDLE)
		alice:fire("BattleAction", "idle", true)
		u:advance(10)
		local moved = alice.movedTo
		if t.check(moved ~= nil, "a player idle in the hub was not moved") then
			arrive(u, moved)
			u:advance(10)
			t.equal(#started(moved), 0, "fights started after landing in the hub")
			local data = moved.world:module("ServerScriptService.Server.PlayerData").get(moved.player)
			t.equal(data and data.gold, 4321, "gold after the move")
			moved:fire("BattleAction", "start", 1)
			u:advance(2)
			t.equal(#started(moved), 1, "fights the player could start after the move")
		end
		t.clean(u)

		-- The real screens send the notice, and nothing before the 13 minute mark.
		u, server = boot()
		local sam = join(u, server, "Sam")
		sam:loadScreens()
		u:advance(IDLE)
		sam:run(function()
			Instance.fire(sam.player, "Idled", IDLE - 1)
		end)
		u:advance(5)
		t.check(sam.movedTo == nil, "moved before the 13 minute mark")
		sam:run(function()
			Instance.fire(sam.player, "Idled", IDLE)
		end)
		u:advance(5)
		t.check(sam.movedTo ~= nil, "the client did not report an idle hub")
		t.clean(u)

		-- A move that fails leaves a working session, and a later notice tries again. Two ways to fail:
		-- TeleportAsync errors, and TeleportInitFailed fires.
		for _, how in { "error", "signal" } do
			u, server = boot()
			local bob = join(u, server, "Bob")
			u:advance(IDLE)
			local tries = 0
			u.teleport = function()
				tries += 1
				if how == "error" then
					error("Teleport failed: test", 0)
				end
				Instance.fire(server:service("TeleportService"), "TeleportInitFailed", bob.player, roblox.Enum.TeleportResult.Failure, "test")
				return nil
			end
			bob:fire("BattleAction", "idle", true)
			for _ = 1, 10 do
				bob:fire("BattleAction", "idle", true)
			end
			u:advance(2)
			t.equal(tries, 1, "moves tried by 11 notices at once (" .. how .. ")")
			bob:fire("BattleAction", "start", 1)
			u:advance(2)
			t.equal(#started(bob), 1, "fights started after a failed move (" .. how .. ")")
			bob:fire("BattleAction", "endBattle")
			bob:fire("BattleAction", "choose", 0)
			u:advance(60)
			u.teleport = nil
			bob:fire("BattleAction", "idle", true)
			u:advance(5)
			t.check(bob.movedTo ~= nil, "the move was not tried again after failing (" .. how .. ")")
			t.clean(u)
		end

		-- Unpublished place: stays, and can play.
		u, server = boot({ placeId = 0 })
		local uma = join(u, server, "Uma")
		u:advance(IDLE)
		uma:fire("BattleAction", "idle", true)
		uma:fire("BattleAction", "start", 1)
		u:advance(2)
		t.equal(#started(uma), 1, "fights started in an unpublished place")
		t.clean(u)

		-- A manual fight is not interrupted, and input during it calls the move off.
		u, server = boot()
		local carol = join(u, server, "Carol")
		carol:fire("BattleAction", "start", 1)
		u:advance(IDLE)
		carol:fire("BattleAction", "idle", true)
		u:advance(30)
		t.check(carol.movedTo == nil, "moved in the middle of a manual fight")
		carol:fire("BattleAction", "idle", false)
		carol:fire("BattleAction", "endBattle")
		u:advance(30)
		t.check(carol.movedTo == nil, "moved after input called it off")
		carol:fire("BattleAction", "idle", true)
		u:advance(5)
		t.check(carol.movedTo ~= nil, "not moved once the fight was over")
		t.clean(u)

		-- The tutorial is not interrupted.
		u, server = boot()
		local tess = join(u, server, "Tess", true)
		u:advance(IDLE)
		tess:fire("BattleAction", "idle", true)
		u:advance(10)
		t.check(tess.movedTo == nil, "moved during the tutorial")
		t.clean(u)

		-- Duo: the queue, the trip right after a match, and a pair's lobby are left alone.
		u, server = boot()
		local dan, dia = join(u, server, "Dan"), join(u, server, "Dia")
		dan:fire("BattleAction", "duoQueue")
		u:advance(IDLE)
		dan:fire("BattleAction", "idle", true)
		u:advance(5)
		t.check(dan.movedTo == nil, "moved out of the Duo queue")
		dan:fire("BattleAction", "duoQueue") -- leaves the queue, as a match does
		dan:fire("BattleAction", "idle", true)
		u:advance(5)
		t.check(dan.movedTo == nil, "moved right after leaving the Duo queue")
		dan:fire("BattleAction", "duoInvite", dia.player.UserId)
		u:advance(1)
		dia:fire("BattleAction", "duoAnswer", { userId = dan.player.UserId, accept = true })
		u:advance(90)
		dan:fire("BattleAction", "idle", true)
		dia:fire("BattleAction", "idle", true)
		u:advance(5)
		t.check(dan.movedTo == nil and dia.movedTo == nil, "moved out of a Duo lobby")
		dia:fire("BattleAction", "duoLeave")
		u:advance(90)
		dan:fire("BattleAction", "idle", true)
		u:advance(5)
		t.check(dan.movedTo ~= nil, "not moved after the Duo lobby ended")
		t.clean(u)

		-- Faked notices: junk does nothing, and nobody is moved before they could really have been idle.
		u, server = boot()
		local eve = join(u, server, "Eve")
		for _, junk in { true, 1, "true", {}, 0 / 0 } :: { any } do
			eve:fire("BattleAction", "idle", junk)
		end
		u:advance(5)
		t.check(eve.movedTo == nil, "moved right after joining")
		u:advance(IDLE)
		for _, junk in { 1, "true", {}, 0 / 0 } :: { any } do
			eve:fire("BattleAction", "idle", junk)
		end
		u:advance(5)
		t.check(eve.movedTo == nil, "moved by a junk notice")
		eve:fire("BattleAction", "idle", true)
		u:advance(5)
		local again = eve.movedTo
		if t.check(again ~= nil, "a real notice after junk did not move the player") then
			for _ = 1, 50 do
				again:fire("BattleAction", "idle", true)
				u:advance(1)
			end
			t.check(again.movedTo == nil, "moved again right after arriving")
		end
		t.clean(u)

		-- A private server keeps its players.
		u, server = boot(nil, { privateServerId = "vip-1", privateServerOwnerId = 99 })
		local vera = join(u, server, "Vera")
		u:advance(IDLE)
		vera:fire("BattleAction", "idle", true)
		u:advance(5)
		if t.check(vera.movedTo ~= nil, "not moved in a private server") then
			t.equal(vera.movedTo.world.privateServerId, "vip-1", "private server after the move")
		end
		t.clean(u)

		-- An older server sends a hub player on too, and they still land in the hub.
		u = t.universe({ placeVersion = 5 })
		local newer = u:server()
		u:advance(5)
		local finn = join(u, newer, "Finn")
		local old = u:server({ placeVersion = 4 })
		u:advance(IDLE)
		finn:fire("BattleAction", "idle", true)
		u:advance(5)
		local onOld = finn.movedTo
		if t.check(onOld ~= nil and onOld.world == old, "the test did not land on the older server") then
			arrive(u, onOld)
			u:advance(5)
			local home = onOld.movedTo
			if t.check(home ~= nil and home.world.placeVersion == 5, "left on an older version") then
				arrive(u, home)
				u:advance(5)
				t.equal(#started(home), 0, "fights started after the hop")
			end
		end
		t.clean(u)

		-- Farming is unchanged: moved between two fights only, and the farming goes on.
		for _, farm in { "campaign", "boss" } do
			u, server = boot()
			local gus, gusData = join(u, server, "Gus")
			gusData.stage = 25
			for _, hero in gusData.heroes do
				hero.level = 500
			end
			if farm == "boss" then
				gus:fire("BattleAction", "setReplay", true)
				gus:fire("BattleAction", "startBoss")
			else
				gus:fire("BattleAction", "setCampaignAuto", "replay")
				gus:fire("BattleAction", "start", 1)
			end
			u:advance(2)
			gus:fire("BattleAction", "idle", true)
			t.check(gus.movedTo == nil, farm .. ": moved during the fight")
			for _ = 1, 300 do
				if gus.movedTo then
					break
				end
				u:advance(1)
			end
			local onward = gus.movedTo
			if t.check(onward ~= nil, farm .. ": a farming player was not moved") then
				arrive(u, onward)
				u:advance(5)
				local first = started(onward)[1]
				t.equal(first and first.mode, farm, "mode after a farming move")
			end
			t.clean(u)
		end
	end,
}
