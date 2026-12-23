-- "Find a partner from any server" (src/server/DuoQueue.luau): two players in different servers get matched,
-- the one with the higher UserId travels to the other's server and gets their invite. If the partner who
-- stayed leaves before they arrive, the traveller is told so instead of being left on "Travelling...".
local function notes(client: any): { string }
	local out = {}
	for _, args in client:received("BattleEvent") do
		local m = args[1]
		if typeof(m) == "table" and m.type == "duoNote" then
			table.insert(out, m.text)
		end
	end
	return out
end

local function saw(client: any, pattern: string): boolean
	for _, text in notes(client) do
		if string.find(text, pattern) then
			return true
		end
	end
	return false
end

local function ready(t: any, server: any, client: any): boolean
	local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
	if not t.check(data ~= nil, "no save data for " .. tostring(client)) then
		return false
	end
	data.tutorialDone = true
	data.stage = 10 -- past the Duo Tower unlock
	return true
end

-- Queues both, then waits until the host's server claims the match. Returns the host client.
local function matchUp(t: any, u: any, a: any, b: any, alice: any, bob: any): boolean
	if not (ready(t, a, alice) and ready(t, b, bob)) then
		return false
	end
	alice:fire("BattleAction", "duoQueue")
	bob:fire("BattleAction", "duoQueue")
	for _ = 1, 20 do
		u:advance(0.5)
		if saw(alice, "on their way") then
			return true
		end
	end
	return t.check(false, "the two queued players were never matched")
end

return {
	name = "Duo queue across servers, and a partner who leaves before the other arrives",
	run = function(t)
		-- Both arrive: the traveller gets the stayer's invite.
		local u = t.universe()
		local a, b = u:server({ name = "server A" }), u:server({ name = "server B" })
		u:advance(5)
		local alice, bob = a:join(u:account(1001, "Alice")), b:join(u:account(1002, "Bob"))
		u:advance(5)
		if matchUp(t, u, a, b, alice, bob) then
			u:advance(15)
			local moved = bob.movedTo
			if t.check(moved ~= nil, "Bob never travelled to Alice's server") then
				t.check(saw(moved, "wants to climb with you"), "Bob got no invite from Alice after arriving")
			end
		end
		t.clean(u)

		-- The stayer leaves first: the traveller hears about it.
		local u2 = t.universe()
		local c, d = u2:server({ name = "server C" }), u2:server({ name = "server D" })
		u2:advance(5)
		local carol, dave = c:join(u2:account(2001, "Carol")), d:join(u2:account(2002, "Dave"))
		u2:advance(5)
		if matchUp(t, u2, c, d, carol, dave) then
			carol:leave()
			u2:advance(15)
			local moved = dave.movedTo
			if t.check(moved ~= nil, "Dave never travelled to Carol's server") then
				t.check(saw(moved, "left before you arrived"), "Dave wasn't told his partner had left")
			end
		end
		t.clean(u2)

		-- Same server: the host leaves before the guest answers. The guest is told and the invite goes away.
		local u3 = t.universe()
		local e = u3:server()
		u3:advance(5)
		local erin, finn = e:join(u3:account(3001, "Erin")), e:join(u3:account(3002, "Finn"))
		u3:advance(5)
		if ready(t, e, erin) and ready(t, e, finn) then
			erin:fire("BattleAction", "duoInvite", 3002)
			u3:advance(1)
			local function invites(): number?
				local count = nil
				for _, args in finn:received("BattleEvent") do
					if typeof(args[1]) == "table" and args[1].type == "duo" then
						count = #args[1].invites
					end
				end
				return count
			end
			t.equal(invites(), 1, "Finn has Erin's invite")
			erin:leave()
			u3:advance(2)
			t.equal(invites(), 0, "Finn's Join button goes away when Erin leaves")
			t.check(saw(finn, "left the game"), "Finn wasn't told Erin had left")
		end
		t.clean(u3)
	end,
}
