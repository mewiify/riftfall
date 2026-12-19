-- "Find a partner from any server": two players on different servers queue for Duo Tower, the servers match them
-- through the shared MemoryStore queue, one teleports to the other, and the guest gets the Join invite.
local function unlockDuo(server, client)
	local PlayerData = server:module("ServerScriptService.Server.PlayerData")
	local data = PlayerData.get(client.player)
	data.campaignDone = true
end

local function notes(client)
	local out = {}
	for _, args in client:received("BattleEvent") do
		local msg = args[1]
		if type(msg) == "table" and msg.type == "duoNote" then
			table.insert(out, msg.text)
		end
	end
	return out
end

local function heard(client, pattern)
	for _, text in notes(client) do
		if text:find(pattern) then
			return true
		end
	end
	return false
end

return {
	name = "Duo: partners matched across servers",
	run = function(t)
		local u = t.universe()
		local a, b = u:server({ name = "server A" }), u:server({ name = "server B" })
		u:advance(30)
		local ann = a:join(u:account(3001, "Ann"))
		local ben = b:join(u:account(3002, "Ben"))
		u:advance(5)
		unlockDuo(a, ann)
		unlockDuo(b, ben)
		ann:fire("BattleAction", "duoQueue")
		ben:fire("BattleAction", "duoQueue")
		u:advance(20)

		local benNow = u:clientFor(3002)
		t.check(benNow ~= nil, "Ben is not on any server after matching")
		if benNow then
			t.equal(benNow.world, a, "Ben's server after matching (Ann has the lower UserId, so her server hosts)")
			t.check(heard(benNow, "wants to climb with you"), "Ben never got Ann's Join invite. Notes: " .. table.concat(notes(benNow), " | "))
		end
		t.check(heard(ann, "Waiting for them to tap Join"), "Ann never heard the match. Notes: " .. table.concat(notes(ann), " | "))
		t.equal(ben.leftBecause, "teleported", "why Ben left server B")
		t.clean(u)
	end,
}
