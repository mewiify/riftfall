-- Checks right to erasure (src/server/DataErasure.luau) against fake in-memory stores: every kind of store is
-- emptied for the player, guilds are left or handed on properly, and nobody else's data changes.
-- Runs with the other rule tests: `lune run tests/lune/rules`.

local DataErasure = require(game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("DataErasure"))

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local new = {}
	for k, v in value do
		new[k] = copy(v)
	end
	return new
end

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- A fake data store: values are copied in and out like the real one, UpdateAsync with nil leaves it alone,
-- RemoveAsync returns what was there. `broken` makes every call fail.
local function fakeStore(): any
	local store = { rows = {}, broken = false }
	function store:GetAsync(key: string): any
		assert(not self.broken, "store is down")
		return copy(self.rows[key])
	end
	function store:UpdateAsync(key: string, change: (any) -> any): any
		assert(not self.broken, "store is down")
		local new = change(copy(self.rows[key]))
		if new ~= nil then
			self.rows[key] = copy(new)
		end
		return new
	end
	function store:RemoveAsync(key: string): any
		assert(not self.broken, "store is down")
		local old = self.rows[key]
		self.rows[key] = nil
		return old
	end
	return store
end

-- The whole game's stores, by name, plus the ProfileStore saves.
local function fakeGame(duoSeason: number, week: number): any
	local world = { data = {}, ordered = {}, memory = {}, profiles = {}, profilesBroken = false }
	local function get(kind: string): (string) -> any
		return function(name: string): any
			world[kind][name] = world[kind][name] or fakeStore()
			return world[kind][name]
		end
	end
	world.access = {
		removeProfile = function(key: string): boolean
			if world.profilesBroken then
				return false
			end
			world.profiles[key] = nil
			return true
		end,
		data = get("data"),
		ordered = get("ordered"),
		memory = get("memory"),
		duoSeason = duoSeason,
		week = week,
	}
	return world
end

local A = 1001 -- the player who asked to be erased (example IDs)
local B = 2002 -- a friend, in the same guild
local C = 3003 -- someone with no link to A

-- Fills every store with A, B and C, with A in a guild with B, friends with B, and a friend request from C.
local function filled(aRole: string): any
	local w = fakeGame(2, 3)
	for _, id in { A, B, C } do
		w.profiles["User_" .. id] = { gold = id }
		for season = 0, 2 do
			w.access.ordered("RiftfallDuo_S" .. season).rows[tostring(id)] = 100 + season
			w.access.data("RiftfallDuoPartner_S" .. season).rows[tostring(id)] = "partner" .. season
			w.access.ordered("RiftfallTower_S" .. season).rows[tostring(id)] = 10 + season
		end
		w.access.data("RiftfallDuoSeen_v1").rows["u" .. id] = { at = 5, partner = 0 }
		for week = 1, 3 do
			w.access.ordered("RiftfallWeekly_W" .. week).rows[tostring(id)] = 10 + week
		end
		w.access.memory("RiftfallPresence_v1").rows[tostring(id)] = { job = "x" }
		w.access.memory("RiftfallDuoReturn_v1").rows[tostring(id)] = { job = "x" }
		w.access.memory("RiftfallParty_v1").rows["U_" .. id] = "p1"
		w.access.memory("RiftfallParty_v1").rows["I_" .. id] = { { from = 1 } }
	end
	local social = w.access.data("RiftfallSocial_v1").rows
	social["S_" .. A] = { guild = "g1", friends = { [tostring(B)] = 1 }, incoming = { [tostring(C)] = 2 }, card = { name = "a" } }
	social["S_" .. B] = { guild = "g1", friends = { [tostring(A)] = 1, ["4004"] = 1 }, sent = { [tostring(A)] = 9 }, coins = 7 }
	social["S_" .. C] = { outgoing = { [tostring(A)] = 2 }, coins = 3 }
	w.access.data("RiftfallGuilds_v1").rows["G_g1"] = {
		id = "g1",
		name = "Frost Club",
		xp = 50,
		members = {
			[tostring(A)] = { name = "a", role = aRole, joined = 1 },
			[tostring(B)] = { name = "b", role = if aRole == "Leader" then "Member" else "Leader", joined = 2 },
		},
		requests = {},
	}
	w.access.data("RiftfallGuildNames_v1").rows["frost club"] = "g1"
	w.access.memory("RiftfallGuildChat_v1").rows["g1"] = { { u = A, t = "hi" }, { u = B, t = "yo" } }
	w.access.memory("RiftfallGuildIndex_v1").rows["g1"] = { id = "g1", members = 2 }
	return w
end

-- Nothing anywhere still mentions `id` as a key.
local function gone(w: any, id: number)
	assert(w.profiles["User_" .. id] == nil, "the save is still there")
	for kind in { data = true, ordered = true, memory = true } do
		for name, store in w[kind] do
			for key in store.rows do
				assert(key ~= tostring(id) and key ~= "u" .. id and key ~= "S_" .. id, `{name}/{key} is still there`)
			end
		end
	end
end

-- Invalid input: no report, and nothing is touched.
local badInputs = { "1001", 0, -5, 1.5, 0 / 0, math.huge, -math.huge, true, {} }
for i = 0, #badInputs do
	local bad = badInputs[i] -- index 0 is nil: no ID at all
	local w = filled("Member")
	local report, problem = DataErasure.erase(bad, w.access)
	assert(report == nil and type(problem) == "string", "bad input should be refused: " .. tostring(bad))
	assert(w.profiles["User_" .. A] ~= nil, "bad input must not erase anything")
	assert(w.data.RiftfallSocial_v1.rows["S_" .. A] ~= nil and w.ordered.RiftfallDuo_S0.rows[tostring(A)] ~= nil)
end
assert(DataErasure.validUserId(A) == A and DataErasure.validUserId(-1) == nil and DataErasure.validUserId("5") == nil)

-- A member of a guild: every store kind is emptied for them, across every season and week.
do
	local w = filled("Member")
	local before = copy({ data = w.data, ordered = w.ordered, profiles = w.profiles })
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done, "erasure failed: " .. table.concat(report and report.failed or {}, "; "))
	gone(w, A)
	-- Every season and week board held a score and lost it.
	for season = 0, 2 do
		assert(table.find(report.cleared, "RiftfallDuo_S" .. season .. "/" .. A), "duo season " .. season)
		assert(table.find(report.cleared, "RiftfallDuoPartner_S" .. season .. "/" .. A))
		assert(table.find(report.cleared, "RiftfallTower_S" .. season .. "/" .. A), "friends board season " .. season)
	end
	for week = 1, 3 do
		assert(table.find(report.cleared, "RiftfallWeekly_W" .. week .. "/" .. A), "week " .. week)
	end
	assert(table.find(report.cleared, "RiftfallPlayers_v1/User_" .. A))
	assert(table.find(report.cleared, "RiftfallDuoSeen_v1/u" .. A))
	assert(table.find(report.cleared, "RiftfallSocial_v1/S_" .. A))
	assert(table.find(report.cleared, "RiftfallPresence_v1/" .. A))
	assert(table.find(report.cleared, "RiftfallDuoReturn_v1/" .. A), "Duo rejoin note")
	assert(table.find(report.cleared, "RiftfallParty_v1/U_" .. A) and table.find(report.cleared, "RiftfallParty_v1/I_" .. A), "party entries")
	assert(w.memory.RiftfallParty_v1.rows["U_" .. B] ~= nil and w.memory.RiftfallParty_v1.rows["I_" .. C] ~= nil, "other players' party entries stay")
	assert(#report.skipped == 0, "nothing is skipped with a live MemoryStore")
	-- The guild stays, with B still its leader; A's chat line is gone, B's stays.
	local guild = w.data.RiftfallGuilds_v1.rows.G_g1
	assert(guild and guild.members[tostring(A)] == nil and guild.members[tostring(B)].role == "Leader")
	assert(w.data.RiftfallGuildNames_v1.rows["frost club"] == "g1", "the guild keeps its name")
	local chat = w.memory.RiftfallGuildChat_v1.rows.g1
	assert(#chat == 1 and chat[1].u == B, "only A's chat lines go")
	-- B and C no longer point at A, and keep everything else.
	local social = w.data.RiftfallSocial_v1.rows
	assert(social["S_" .. B].friends[tostring(A)] == nil and social["S_" .. B].sent[tostring(A)] == nil)
	assert(social["S_" .. B].friends["4004"] == 1 and social["S_" .. B].coins == 7 and social["S_" .. B].guild == "g1")
	assert(social["S_" .. C].outgoing[tostring(A)] == nil and social["S_" .. C].coins == 3)
	-- Other players' saves and scores are exactly as they were.
	for _, id in { B, C } do
		assert(same(w.profiles["User_" .. id], before.profiles["User_" .. id]), "someone else's save changed")
		for name, store in before.ordered do
			assert(w.ordered[name].rows[tostring(id)] == store.rows[tostring(id)], name .. " changed for " .. id)
		end
		for season = 0, 2 do
			local name = "RiftfallDuoPartner_S" .. season
			assert(w.data[name].rows[tostring(id)] == before.data[name].rows[tostring(id)])
		end
		assert(same(w.data.RiftfallDuoSeen_v1.rows["u" .. id], before.data.RiftfallDuoSeen_v1.rows["u" .. id]))
		assert(w.memory.RiftfallPresence_v1.rows[tostring(id)] ~= nil)
	end
	-- Running it again finds nothing left but still works.
	local again = DataErasure.erase(A, w.access)
	assert(again and again.done and #again.cleared == 1, "a second run should only redo the save") -- the save always reports
end

-- The guild's leader: the role passes to the next in line.
do
	local w = filled("Leader")
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done)
	local guild = w.data.RiftfallGuilds_v1.rows.G_g1
	assert(guild.members[tostring(A)] == nil and guild.members[tostring(B)].role == "Leader", "B should lead now")
	assert(#report.notes >= 1)
end

-- An officer outranks an older member when the leader leaves.
do
	local w = filled("Leader")
	local members = w.data.RiftfallGuilds_v1.rows.G_g1.members
	members["5005"] = { name = "e", role = "Officer", joined = 9 }
	DataErasure.erase(A, w.access)
	members = w.data.RiftfallGuilds_v1.rows.G_g1.members
	assert(members["5005"].role == "Leader" and members[tostring(B)].role == "Member")
end

-- The last member: the guild, its name, its chat, its browse entry and its guild board rows (PR 206) are all deleted.
do
	local w = filled("Leader")
	w.data.RiftfallGuilds_v1.rows.G_g1.members[tostring(B)] = nil
	for season = 0, 2 do
		w.access.ordered("RiftfallGuildBoard_S" .. season).rows.g1 = 40
		w.access.ordered("RiftfallGuildBoard_S" .. season).rows.g9 = 30
		w.access.data("RiftfallGuildBoardName_S" .. season).rows.g1 = "Frost Club"
		w.access.data("RiftfallGuildBoardName_S" .. season).rows.g9 = "Other Club"
	end
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done)
	assert(w.data.RiftfallGuilds_v1.rows.G_g1 == nil, "an empty guild is deleted")
	assert(w.data.RiftfallGuildNames_v1.rows["frost club"] == nil, "its name is free again")
	assert(w.memory.RiftfallGuildChat_v1.rows.g1 == nil and w.memory.RiftfallGuildIndex_v1.rows.g1 == nil)
	for season = 0, 2 do
		assert(w.ordered["RiftfallGuildBoard_S" .. season].rows.g1 == nil, "guild board row, season " .. season)
		assert(w.data["RiftfallGuildBoardName_S" .. season].rows.g1 == nil, "guild board name, season " .. season)
		assert(w.ordered["RiftfallGuildBoard_S" .. season].rows.g9 == 30 and w.data["RiftfallGuildBoardName_S" .. season].rows.g9 == "Other Club", "other guilds stay")
	end
end

-- A guild that keeps members keeps its guild board rows.
do
	local w = filled("Member")
	w.access.ordered("RiftfallGuildBoard_S1").rows.g1 = 40
	DataErasure.erase(A, w.access)
	assert(w.ordered.RiftfallGuildBoard_S1.rows.g1 == 40)
end

-- The guild's weekly goals keep who helped and who collected under user IDs: theirs go, the others' stay.
do
	local w = fakeGame(0, 1)
	local g = {
		id = "g1", name = "Goals", xp = 0, requests = {},
		members = { [tostring(A)] = { name = "a", role = "Member", joined = 1 }, [tostring(B)] = { name = "b", role = "Leader", joined = 1 } },
		goals = { week = 1, ids = { "x" }, progress = { x = 3 }, contrib = { [tostring(A)] = { x = 1 }, [tostring(B)] = { x = 2 } }, claimed = { [tostring(A)] = { x = true } } },
	}
	w.access.data(DataErasure.GUILDS).rows["G_g1"] = g
	w.access.data(DataErasure.SOCIAL).rows["S_" .. A] = { guild = "g1" }
	local report = DataErasure.erase(A, w.access)
	local after = w.access.data(DataErasure.GUILDS).rows["G_g1"]
	assert(report and report.done, "the erasure should finish")
	assert(after.goals.contrib[tostring(A)] == nil and after.goals.claimed[tostring(A)] == nil, "their ID stayed in the weekly goals")
	assert(after.goals.contrib[tostring(B)].x == 2 and after.goals.progress.x == 3, "the guild's goals changed for the others")
end

-- A join request waiting in another guild (record.applied) is removed from that guild, and its other requests stay.
do
	local w = filled("Member")
	w.data.RiftfallSocial_v1.rows["S_" .. A].applied = "g2"
	w.data.RiftfallGuilds_v1.rows.G_g2 = {
		id = "g2",
		name = "Ember Club",
		members = { [tostring(C)] = { name = "c", role = "Leader", joined = 1 } },
		requests = { [tostring(A)] = { name = "a", at = 3 }, ["6006"] = { name = "f", at = 4 } },
	}
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done)
	local g2 = w.data.RiftfallGuilds_v1.rows.G_g2
	assert(g2.requests[tostring(A)] == nil, "the join request with their name is gone")
	assert(g2.requests["6006"] ~= nil and g2.members[tostring(C)] ~= nil, "the rest of that guild stays")
	assert(table.find(report.cleared, "RiftfallGuilds_v1/G_g2 (join request)"))
end

-- No live MemoryStore (Studio): the MemoryStore steps are skipped and listed, everything else still runs.
do
	local w = filled("Member")
	w.access.memory = nil
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done, "skipped steps are not failures")
	assert(w.profiles["User_" .. A] == nil and w.data.RiftfallSocial_v1.rows["S_" .. A] == nil)
	for _, line in { "RiftfallPresence_v1/" .. A, "RiftfallDuoReturn_v1/" .. A, "RiftfallParty_v1/U_" .. A, "RiftfallParty_v1/I_" .. A, "RiftfallGuildChat_v1/g1" } do
		assert(table.find(report.skipped, line), "skipped: " .. line)
	end
	assert(w.memory.RiftfallPresence_v1.rows[tostring(A)] ~= nil, "nothing in MemoryStore was touched")
end

-- The save's session lock: a fresh lock means a server has the save open; an old one is a crashed server.
do
	local now = 1_000_000
	assert(DataErasure.liveSession(nil, (now - 5) * 1000, now) == false, "no lock")
	assert(DataErasure.liveSession({ PlaceId = 1, JobId = "j" }, (now - 60) * 1000, now) == true, "saved a minute ago")
	assert(DataErasure.liveSession({ PlaceId = 1, JobId = "j" }, (now - 3600) * 1000, now) == false, "an hour old: crashed server")
	assert(DataErasure.liveSession({ PlaceId = 1, JobId = "j" }, nil, now) == true, "no time: treat as open")
end

-- A pending request to join a guild is removed too.
do
	local w = filled("Member")
	local guild = w.data.RiftfallGuilds_v1.rows.G_g1
	guild.members[tostring(A)] = nil
	guild.requests[tostring(A)] = { name = "a", at = 1 }
	DataErasure.erase(A, w.access)
	guild = w.data.RiftfallGuilds_v1.rows.G_g1
	assert(guild.requests[tostring(A)] == nil and guild.members[tostring(B)] ~= nil)
end

-- A player with no data at all: nothing to delete, nothing fails, nobody else changes.
do
	local w = filled("Member")
	local before = copy({ data = w.data, ordered = w.ordered, memory = w.memory, profiles = w.profiles })
	local report = DataErasure.erase(9009, w.access)
	assert(report and report.done and #report.failed == 0)
	assert(#report.cleared == 1, "only the save step reports for a stranger") -- ProfileStore can't say if it existed
	assert(same(w.data, before.data) and same(w.ordered, before.ordered) and same(w.memory, before.memory))
	assert(same(w.profiles, before.profiles))
end

-- Preseason (season 0) and week 1 only.
do
	local w = fakeGame(0, 1)
	w.access.ordered("RiftfallDuo_S0").rows[tostring(A)] = 5
	w.access.ordered("RiftfallWeekly_W1").rows[tostring(A)] = 5
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done)
	assert(w.ordered.RiftfallDuo_S0.rows[tostring(A)] == nil and w.ordered.RiftfallWeekly_W1.rows[tostring(A)] == nil)
	assert(w.ordered.RiftfallDuo_S1 == nil and w.ordered.RiftfallWeekly_W2 == nil, "no store past the current one")
end

-- Many seasons and weeks: every one up to now is cleared.
do
	local w = fakeGame(6, 12)
	for season = 0, 6 do
		w.access.ordered("RiftfallDuo_S" .. season).rows[tostring(A)] = season
	end
	for week = 1, 12 do
		w.access.ordered("RiftfallWeekly_W" .. week).rows[tostring(A)] = week
	end
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done)
	gone(w, A)
end

-- A store that is down: the rest still runs, the failure is reported, and the social record is kept while
-- its guild could not be updated, so a later run can finish.
do
	local w = filled("Member")
	w.access.data("RiftfallGuilds_v1").broken = true
	w.access.ordered("RiftfallWeekly_W2").broken = true
	local report = DataErasure.erase(A, w.access)
	assert(report and not report.done and #report.failed >= 2)
	assert(w.data.RiftfallSocial_v1.rows["S_" .. A] ~= nil, "keep the social record until the guild step works")
	assert(w.profiles["User_" .. A] == nil and w.ordered.RiftfallWeekly_W3.rows[tostring(A)] == nil, "other steps still ran")
	-- Once the stores are back, a second run finishes.
	w.data.RiftfallGuilds_v1.broken = false
	w.ordered.RiftfallWeekly_W2.broken = false
	local again = DataErasure.erase(A, w.access)
	assert(again and again.done)
	gone(w, A)
	assert(w.data.RiftfallGuilds_v1.rows.G_g1.members[tostring(A)] == nil)
end

-- ProfileStore refusing counts as a failure.
do
	local w = filled("Member")
	w.profilesBroken = true
	local report = DataErasure.erase(A, w.access)
	assert(report and not report.done and #report.failed == 1)
end

-- Duo partners (audit 2026-12-22): A's name goes from partner B's board rows (an ID row in an old season, a
-- plain name this season while locked together), and other players' rows stay.
do
	local w = filled("Member")
	w.access.data("RiftfallDuoSeen_v1").rows["u" .. A] = { at = 5, partner = B }
	w.access.data("RiftfallDuoPartner_S1").rows[tostring(A)] = { id = B, name = "B" }
	w.access.data("RiftfallDuoPartner_S1").rows[tostring(B)] = { id = A, name = "A" }
	w.access.data("RiftfallDuoPartner_S2").rows[tostring(B)] = "A"
	w.access.data("RiftfallDuoPartner_S1").rows[tostring(C)] = { id = B, name = "B" }
	local report = DataErasure.erase(A, w.access)
	assert(report and report.done, "erasure failed: " .. table.concat(report and report.failed or {}, "; "))
	assert(w.data.RiftfallDuoPartner_S1.rows[tostring(B)] == "Deleted player", "old season row with A's ID")
	assert(w.data.RiftfallDuoPartner_S2.rows[tostring(B)] == "Deleted player", "this season's row while locked")
	assert(w.data.RiftfallDuoPartner_S0.rows[tostring(B)] == "partner0", "an older plain name can't be matched")
	assert(type(w.data.RiftfallDuoPartner_S1.rows[tostring(C)]) == "table", "C's row is not about A")
end

print("Data erasure checks passed")
