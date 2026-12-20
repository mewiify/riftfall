-- Friends and guild leaderboard checks (src/server/BoardRules.luau and SocialBoards.luau).
-- Run with `lune run tests/lune/rules`, or paste into the Studio command bar. Uses fake data stores,
-- so it never touches real ones.
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local BoardRules = require(Server:WaitForChild("BoardRules"))
local SocialBoards = require(Server:WaitForChild("SocialBoards"))

-- Ranking ---------------------------------------------------------------------------------------

assert(#BoardRules.rank({}) == 0, "an empty board has no rows")

-- Ties share a rank, the next rank skips (1, 2, 2, 4), and tied rows are listed by user id.
local ranked = BoardRules.rank({
	{ key = "10", value = 5 },
	{ key = "7", value = 9 },
	{ key = "2", value = 5 },
	{ key = "4", value = 3 },
})
assert(#ranked == 4)
assert(ranked[1].key == "7" and ranked[1].rank == 1)
assert(ranked[2].key == "2" and ranked[2].rank == 2, "ties: lower user id first")
assert(ranked[3].key == "10" and ranked[3].rank == 2, "ties share a rank")
assert(ranked[4].key == "4" and ranked[4].rank == 4, "the rank after a tie skips")

-- More rows than the cap: only the best `cap` stay.
local many = {}
for i = 1, 80 do
	table.insert(many, { key = tostring(i), value = i })
end
ranked = BoardRules.rank(many, 50)
assert(#ranked == 50, "capped at 50")
assert(ranked[1].value == 80 and ranked[50].value == 31 and ranked[50].rank == 50)
local flat = {}
for i = 1, 60 do
	table.insert(flat, { key = tostring(i), value = 7 })
end
ranked = BoardRules.rank(flat, 50)
assert(#ranked == 50 and ranked[50].rank == 1, "60 equal scores: 50 rows, all rank 1")

-- A key listed twice keeps its best; broken rows are dropped.
ranked = BoardRules.rank({
	{ key = "1", value = 4 },
	{ key = "1", value = 9 },
	{ key = "2", value = -1 },
	{ key = "3", value = 1.5 },
	{ key = "4", value = 0 / 0 },
	{ key = "5", value = math.huge },
	{ key = "6", value = "8" },
	{ value = 8 },
	"row",
	{ key = "7", value = 0 },
})
assert(#ranked == 2 and ranked[1].key == "1" and ranked[1].value == 9 and ranked[2].key == "7", "only good rows stay")

-- Scores
for _, good in { 0, 1, 42, BoardRules.MAX_SCORE } do
	assert(BoardRules.validScore(good), "good score " .. good)
end
for _, bad in { -1, 2.5, BoardRules.MAX_SCORE + 1, 0 / 0, math.huge, -math.huge, "3", true, {} } do
	assert(not BoardRules.validScore(bad), "bad score " .. tostring(bad))
end
assert(not BoardRules.validScore(nil))

-- Friends board members: in-game friends first, no duplicates, not the player, broken ids skipped, capped.
local picked = BoardRules.pickFriends(1, { 5, "6", 1, 5, "abc", 0, 2.5 }, { 6, 7, 8 }, 4)
assert(#picked == 4 and picked[1] == 5 and picked[2] == 6 and picked[3] == 7 and picked[4] == 8)
assert(#BoardRules.pickFriends(1, { 2, 3, 4 }, { 5 }, 2) == 2, "capped")
assert(#BoardRules.pickFriends(1, nil, nil, 50) == 0, "no friends")

-- Guild score: the sum of members' best floors. No score counts 0, a broken value counts 0, a member
-- listed twice counts once, and one failed read means no total at all.
local function reader(values: { [string]: any }, failing: string?)
	return function(key: string): (boolean, number?)
		if key == failing then
			return false, nil
		end
		return true, values[key]
	end
end
local members = { "1", "2", "3", "4", "2" }
assert(BoardRules.guildScore(members, reader({ ["1"] = 12, ["2"] = 20, ["4"] = -5 })) == 32)
assert(BoardRules.guildScore(members, reader({ ["1"] = 12, ["2"] = 20 }, "3")) == nil, "a failed read gives no total")
assert(BoardRules.guildScore({}, reader({})) == 0)

-- Remote arguments: exactly one board name, nothing else.
assert(BoardRules.parseRequest("friends") == "friends")
assert(BoardRules.parseRequest("guild") == "guild")
assert(BoardRules.parseRequest("friends", nil) == "friends")
assert(BoardRules.parseRequest("friends", 9999) == nil, "a score sent along is refused")
assert(BoardRules.parseRequest("guild", { floor = 9999 }) == nil)
assert(BoardRules.parseRequest("guild", nil, 5) == nil)
for _, bad in { "duo", "Friends", "", 5, true, { "friends" } } do
	assert(BoardRules.parseRequest(bad) == nil, "not a board: " .. tostring(bad))
end
assert(BoardRules.parseRequest() == nil)

-- The boards with fake data stores -----------------------------------------------------------------

local function fakeStore(w: any): any
	local s = { data = {}, fail = false, gets = 0, writes = 0 }
	local function check()
		if s.fail then
			error("data store down")
		end
	end
	function s.GetAsync(_, key)
		check()
		s.gets += 1
		w.budget -= 1
		return s.data[key]
	end
	function s.UpdateAsync(_, key, change)
		check()
		local new = change(s.data[key])
		if new ~= nil then
			s.data[key] = new
			s.writes += 1
		end
		return new
	end
	function s.SetAsync(_, key, value)
		check()
		s.data[key] = value
		s.writes += 1
	end
	function s.RemoveAsync(_, key)
		check()
		s.data[key] = nil
		s.writes += 1
	end
	function s.GetSortedAsync(_, ascending, size)
		check()
		local rows = {}
		for key, value in s.data do
			table.insert(rows, { key = key, value = value })
		end
		table.sort(rows, function(a, b)
			return if ascending then a.value < b.value else a.value > b.value
		end)
		local page = {}
		for i = 1, math.min(size, #rows) do
			page[i] = rows[i]
		end
		return { IsFinished = true, GetCurrentPage = function()
			return page
		end }
	end
	return s
end

local function world(noStores: boolean?): any
	local w: any = {
		season = 3,
		clock = 0,
		budget = 1000,
		saves = {}, -- userId -> this season's best floor in the server-held save
		social = {}, -- userId -> { guild = id, friends = { [userId string] = time } }
		roblox = {}, -- userId -> Roblox friend ids
		guildList = {}, -- id -> { name, members }
		stores = {},
		allowed = true,
		failSocial = false,
		failGuild = false,
	}
	local function store(name: string): any
		if noStores then
			error("no data store access")
		end
		w.stores[name] = w.stores[name] or fakeStore(w)
		return w.stores[name]
	end
	w.boards = SocialBoards.new({
		season = function()
			return w.season
		end,
		clock = function()
			return w.clock
		end,
		ordered = store,
		plain = store,
		budget = function()
			return w.budget
		end,
		scoreOf = function(userId)
			return w.saves[userId]
		end,
		guildIdOf = function(userId)
			if w.failSocial then
				error("social store down")
			end
			return (w.social[userId] or {}).guild
		end,
		guild = function(id)
			if w.failGuild then
				error("guild store down")
			end
			return w.guildList[id]
		end,
		friendsOf = function(userId)
			if w.failSocial then
				error("social store down")
			end
			local gameFriends = {}
			for key in (w.social[userId] or {}).friends or {} do
				table.insert(gameFriends, tonumber(key))
			end
			table.sort(gameFriends)
			return gameFriends, w.roblox[userId] or {}
		end,
		namesOf = function(ids)
			local out = {}
			for _, id in ids do
				out[id] = "P" .. id
			end
			return out
		end,
		allow = function()
			return w.allowed
		end,
		endsIn = function()
			return 1000
		end,
		log = function() end,
	})
	return w
end

local function writes(w: any): number
	local n = 0
	for _, s in w.stores do
		n += s.writes
	end
	return n
end

local PLAYERS = "RiftfallTower_S3"
local GUILDS = "RiftfallGuildBoard_S3"

-- Scores come only from the server-held save -------------------------------------------------------
do
	local w = world()
	w.boards.refresh(1)
	assert(w.stores[PLAYERS] == nil or w.stores[PLAYERS].data["1"] == nil, "save not loaded: nothing written")
	w.saves[1] = 12
	w.boards.refresh(1)
	assert(w.stores[PLAYERS].data["1"] == 12, "the save's floor is written")
	local before = writes(w)
	-- Whatever the client sends, nothing is written.
	for _, args in { { "friends", 9999 }, { "guild", { floor = 9999 } }, { 9999 }, { "submit", 9999 }, { { floor = 9999 } } } do
		local reply = w.boards.handle(1, table.unpack(args))
		assert(reply.ok == false and reply.reason == "bad request", "bad remote args are refused")
	end
	local reply = w.boards.handle(1, "friends")
	assert(reply.ok and reply.kind == "friends" and reply.season == 3 and reply.endsIn == 1000)
	assert(writes(w) == before and w.stores[PLAYERS].data["1"] == 12, "the remote never writes a score")
	-- Only a better floor replaces the saved one; broken save values are ignored.
	w.saves[1] = 10
	w.boards.refresh(1)
	assert(w.stores[PLAYERS].data["1"] == 12, "a lower floor never replaces a better one")
	for _, bad in { 1.5, -3, BoardRules.MAX_SCORE + 1, 0 / 0 } do
		w.saves[1] = bad
		w.boards.refresh(1)
		assert(w.stores[PLAYERS].data["1"] == 12, "a broken save value is not written")
	end
	w.saves[1] = 15
	w.boards.refresh(1)
	assert(w.stores[PLAYERS].data["1"] == 15)
	-- A floor of 0 puts nobody on the board.
	w.saves[2] = 0
	w.boards.refresh(2)
	assert(w.stores[PLAYERS].data["2"] == nil)
	-- Rate limit
	w.allowed = false
	assert(w.boards.handle(1, "friends").reason == "slow down")
end

-- Friends board ---------------------------------------------------------------------------------
do
	local w = world()
	w.social[1] = { friends = { ["2"] = 0, ["3"] = 0 } }
	w.roblox[1] = { 3, 4, 5 }
	w.saves = { [1] = 12, [2] = 20, [3] = 12, [4] = 0 }
	for id = 2, 4 do
		w.boards.refresh(id)
	end
	w.saves[2], w.saves[3] = nil, nil -- they left; their saved scores stay on the board
	w.clock = 1000 -- every cached score is stale, so they are read from the store
	local entries, complete = w.boards.friends(1)
	assert(complete, "everything was read")
	assert(#entries == 3, "friends with no floor this season are not listed")
	assert(entries[1].userId == 2 and entries[1].rank == 1 and entries[1].floor == 20 and entries[1].name == "P2")
	assert(entries[2].userId == 1 and entries[2].rank == 2 and entries[2].you, "the player is on their own board")
	assert(entries[3].userId == 3 and entries[3].rank == 2 and not entries[3].you, "a tie shares the rank")
	-- The player's own row uses the save, even before it was written.
	w.saves[1] = 30
	entries = w.boards.friends(1)
	assert(entries[1].userId == 1 and entries[1].floor == 30)
end

-- At most 50 friends are read, and only while the budget has room.
do
	local w = world()
	w.saves[1] = 3
	w.roblox[1] = {}
	for id = 100, 179 do
		table.insert(w.roblox[1], id)
	end
	local entries, complete = w.boards.friends(1)
	w.stores[PLAYERS] = w.stores[PLAYERS] or fakeStore(w)
	assert(w.stores[PLAYERS].gets == BoardRules.FRIENDS_CAP, "one read per friend, 50 at most")
	assert(complete and #entries == 1 and entries[1].you)

	w = world()
	w.saves[1] = 3
	w.roblox[1] = { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }
	w.budget = SocialBoards.BUDGET_RESERVE + 5
	entries, complete = w.boards.friends(1)
	assert(w.stores[PLAYERS].gets == 5, "stops reading when the budget runs low")
	assert(not complete and #entries == 1, "partial board, still with the player")
	w.budget = SocialBoards.BUDGET_RESERVE
	local reply = w.boards.handle(1, "friends")
	assert(reply.ok and reply.partial, "the client is told the board is partial")
end

-- Store failures: no errors, partial boards, and writes are tried again.
do
	local w = world()
	w.saves = { [1] = 5, [2] = 9 }
	w.boards.refresh(2)
	w.roblox[1] = { 2 }
	w.clock = 1000
	w.stores[PLAYERS].fail = true
	w.boards.refresh(1)
	local entries, complete = w.boards.friends(1)
	assert(not complete and #entries == 1 and entries[1].floor == 5, "store down: partial board with the player")
	w.failSocial = true
	w.clock = 2000
	local reply = w.boards.handle(1, "friends")
	assert(reply.ok and reply.partial)
	w.failSocial = false
	w.stores[PLAYERS].fail = false
	w.boards.refresh(1)
	assert(w.stores[PLAYERS].data["1"] == 5, "a failed write is tried again on the next check")
	w.clock = 3000
	entries, complete = w.boards.friends(1)
	assert(complete and #entries == 2 and entries[1].userId == 2)
end

-- Guild board -----------------------------------------------------------------------------------
do
	local w = world()
	w.guildList.g1 = { name = "Frost", members = { "1", "2", "3" } }
	w.guildList.g2 = { name = "Ember", members = { "4" } }
	w.social = { [1] = { guild = "g1" }, [2] = { guild = "g1" }, [4] = { guild = "g2" } }
	w.saves = { [1] = 12, [2] = 20, [4] = 40 }
	w.boards.refresh(1, true)
	w.boards.refresh(2)
	w.boards.refresh(4, true)
	w.guildList.g0 = { name = "New", members = { "9" } }
	w.social[9] = { guild = "g0" }
	w.saves[9] = 0
	w.boards.refresh(9, true)
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g1 == 32, "guild total = sum of members' best floors")
	assert(w.stores[GUILDS].data.g0 == nil, "a guild with no floors yet stays off the board")
	assert(w.stores[GUILDS].data.g2 == 40)
	assert(w.stores["RiftfallGuildBoardName_S3"].data.g1 == "Frost")
	local entries, readable = w.boards.guilds(1)
	assert(readable and #entries == 2)
	assert(entries[1].guildId == "g2" and entries[1].rank == 1 and entries[1].floors == 40 and not entries[1].yours)
	assert(entries[2].guildId == "g1" and entries[2].name == "Frost" and entries[2].floors == 32 and entries[2].yours)
	local reply = w.boards.handle(1, "guild")
	assert(reply.ok and reply.kind == "guild" and #reply.entries == 2 and not reply.partial)

	-- A member climbs, but a member's score can't be read: the old total stays, then it is fixed.
	w.saves[1] = 14
	w.boards.refresh(1)
	w.clock = 1000
	w.stores[PLAYERS].fail = true
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g1 == 32, "never a lower total from a half-read guild")
	w.stores[PLAYERS].fail = false
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g1 == 34)

	-- The guild record can't be read: tried again later.
	w.saves[2] = 25
	w.social[2] = { guild = "g1" }
	w.boards.refresh(2)
	w.failGuild = true
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g1 == 34)
	w.failGuild = false
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g1 == 39)

	-- The board is cached for a while, then read again; while the store is down it keeps the last list.
	entries = w.boards.guilds(1)
	assert(#entries == 2 and entries[1].guildId == "g2" and entries[2].floors == 39)
	w.stores[GUILDS].data.g3 = 50 -- a guild saved by another server
	assert(#w.boards.guilds(1) == 2, "cached for a while")
	w.clock = 2000
	entries = w.boards.guilds(1)
	assert(#entries == 3 and entries[1].guildId == "g3" and entries[1].name == "Guild" and entries[3].guildId == "g1")
	w.stores[GUILDS].fail = true
	w.clock = 3000
	entries, readable = w.boards.guilds(1)
	assert(not readable and #entries == 3, "store down: last good list, marked partial")
	assert(w.boards.handle(1, "guild").partial)
	w.stores[GUILDS].fail = false

	-- Made or joined after the score was saved: counted on the next check, without a new climb.
	w.saves[6] = 11
	w.boards.refresh(6, true)
	w.guildList.g4 = { name = "Late", members = { "6" } }
	w.social[6] = { guild = "g4" }
	w.boards.refresh(6)
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g4 == 11, "a new guild gets its members' saved floors")
	w.guildList.g4 = nil
	w.social[6] = nil
	w.boards.refresh(6)
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g4 == nil, "a guild its member left is summed again")

	-- A guild that no longer exists leaves the board.
	w.guildList.g1 = nil
	w.boards.refresh(1, true)
	w.boards.flushGuilds()
	assert(w.stores[GUILDS].data.g1 == nil and w.stores[GUILDS].data.g2 == 40)
end

-- Without data store access, everything stays in memory for this server.
do
	local w = world(true)
	w.guildList.g1 = { name = "Frost", members = { "1", "2" } }
	w.social = { [1] = { guild = "g1", friends = { ["2"] = 0 } }, [2] = { guild = "g1" } }
	w.saves = { [1] = 6, [2] = 8 }
	w.boards.refresh(1, true)
	w.boards.refresh(2, true)
	local entries, complete = w.boards.friends(1)
	assert(complete and #entries == 2 and entries[1].userId == 2 and entries[2].you)
	w.boards.flushGuilds()
	local guilds = w.boards.guilds(1)
	assert(#guilds == 1 and guilds[1].floors == 14 and guilds[1].name == "Frost" and guilds[1].yours)
end

-- A new season starts empty.
do
	local w = world()
	w.saves = { [1] = 9, [2] = 7 }
	w.roblox[1] = { 2 }
	w.boards.refresh(1)
	w.boards.refresh(2)
	w.season = 4
	w.saves[1] = 2
	local entries = w.boards.friends(1)
	assert(#entries == 1 and entries[1].floor == 2, "last season's friend scores are not shown")
	w.boards.refresh(1)
	assert(w.stores["RiftfallTower_S4"].data["1"] == 2 and w.stores[PLAYERS].data["1"] == 9)
end

print("Friends and guild board checks passed")
