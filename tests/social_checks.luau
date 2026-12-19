-- Checks for the social audit fixes (2026-12-19): user ids from requests, guild kicks read from the
-- stored guild, and presence reads shared through a short cache.
-- Runs with the other rule tests: `lune run tests/lune/rules`. An error means a check broke.

local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local SocialChecks = require(Server:WaitForChild("SocialChecks"))
local StoreCache = require(Server:WaitForChild("StoreCache"))

-- User ids ----------------------------------------------------------------------------
assert(SocialChecks.userId(12345, false) == 12345)
assert(SocialChecks.userId(-1, true) == -1, "Studio test players count in Studio")
assert(SocialChecks.userId(-1, false) == nil, "negative ids only in Studio")
for _, bad in { 0, 1.5, 0 / 0, math.huge, -math.huge, 2 ^ 53, "123", true } do
	assert(SocialChecks.userId(bad, true) == nil, `refuses {tostring(bad)}`)
end

-- Kicks -------------------------------------------------------------------------------
local ranks = { Leader = 3, Officer = 2, Member = 1 }
local function guild(roles: { [number]: string }): any
	local members = {}
	for id, role in roles do
		members[tostring(id)] = { role = role }
	end
	return { members = members }
end
assert(SocialChecks.canKick(guild({ [1] = "Leader", [2] = "Member" }), 1, 2, ranks))
assert(SocialChecks.canKick(guild({ [1] = "Officer", [2] = "Member" }), 1, 2, ranks))
assert(SocialChecks.canKick(guild({ [1] = "Leader", [2] = "Officer" }), 1, 2, ranks))
assert(not SocialChecks.canKick(guild({ [1] = "Officer", [2] = "Officer" }), 1, 2, ranks), "not an equal")
assert(not SocialChecks.canKick(guild({ [1] = "Officer", [2] = "Leader" }), 1, 2, ranks), "not someone above")
-- Demoted on another server: this server's copy said Officer, the stored guild says Member.
assert(not SocialChecks.canKick(guild({ [1] = "Member", [2] = "Member" }), 1, 2, ranks), "members can't kick")
assert(not SocialChecks.canKick(guild({ [2] = "Member" }), 1, 2, ranks), "no longer in the guild")
assert(not SocialChecks.canKick(guild({ [1] = "Leader" }), 1, 2, ranks), "target already gone")
assert(not SocialChecks.canKick(nil, 1, 2, ranks))

-- Presence cache: many asks about one player in a short time make one store read --------
local now = 0
local cache = StoreCache.new(10, 5, function()
	return now
end)
local reads = 0
local function read()
	reads += 1
	return true, { place = 1, at = now }
end
for _ = 1, 50 do
	cache:get(777, read)
end
assert(reads == 1, "one read for a burst")
cache:set(777, nil) -- the player left: this server cleared their presence
local ok, value = cache:get(777, read)
assert(ok and value == nil and reads == 1, "a cleared presence reads as offline without a store call")
now = 11
cache:get(777, read)
assert(reads == 2, "read again once stale")

print("social checks passed")

-- Message topics: one guild or player always lands on the same topic, and many spread over all of them.
do
	assert(SocialChecks.topic({ k = "guild", g = "abc123" }, 8) == SocialChecks.topic({ k = "chat", g = "abc123" }, 8))
	assert(SocialChecks.topic({ k = "party" }, 8) == 0, "messages with no id use the first topic")
	local used = {}
	for id = 1, 200 do
		local t = SocialChecks.topic({ k = "user", u = 1000000 + id }, 8)
		assert(t >= 0 and t < 8)
		used[t] = true
	end
	local n = 0
	for _ in used do
		n += 1
	end
	assert(n == 8, "200 players spread over all 8 topics")
	print("social topic checks passed")
end
