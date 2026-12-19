-- Checks for the pre-launch audit fixes (2026-12-19): request spam must not turn into data store or
-- MemoryStore calls, and a failed store read must never be mistaken for an answer.
-- Runs with the other rule tests: `lune run tests/lune/rules`. An error means a check broke.

local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local StoreCache = require(Server:WaitForChild("StoreCache"))
local DuoSeen = require(Server:WaitForChild("DuoSeen"))

local now = 0
local function clock(): number
	return now
end

-- StoreCache ------------------------------------------------------------------------

do
	local cache = StoreCache.new(60, 10, clock)
	local reads = 0
	local function read()
		reads += 1
		return true, "v" .. reads
	end
	for _ = 1, 100 do
		local ok, value = cache:get("k", read)
		assert(ok and value == "v1", "a fresh answer is reused")
	end
	assert(reads == 1, "100 requests in a row read the store once, not " .. reads .. " times")
	now = 61
	assert(select(2, cache:get("k", read)) == "v2", "an old answer is read again")

	-- A failed read is remembered for a short time, so an outage doesn't mean a call per request.
	local fails = 0
	for _ = 1, 50 do
		local ok = cache:get("bad", function()
			fails += 1
			return false, nil
		end)
		assert(ok == false)
	end
	assert(fails == 1, "failed reads are cached too")
	now += 11
	cache:get("bad", function()
		fails += 1
		error("store down") -- an error counts as a failed read, not a crash
	end)
	assert(fails == 2)

	-- Threads that ask at the same time share one read.
	local calls, answers = 0, 0
	local gate = false
	local function slow()
		calls += 1
		while not gate do
			task.wait()
		end
		return true, 42
	end
	for _ = 1, 5 do
		task.spawn(function()
			local ok, value = cache:get("shared", slow)
			assert(ok and value == 42)
			answers += 1
		end)
	end
	gate = true
	local deadline = os.clock() + 2
	while answers < 5 and os.clock() < deadline do
		task.wait()
	end
	assert(calls == 1 and answers == 5, "5 waiting threads got 1 read (" .. calls .. ") and 5 answers (" .. answers .. ")")

	-- expireIn makes the next get read again soon; set puts a known value in.
	cache:set("k", "mine")
	assert(select(2, cache:get("k", read)) == "mine")
	cache:expireIn("k", 0)
	assert(select(2, cache:get("k", read)) ~= "mine")
	cache:prune()
end

-- DuoSeen (partner lock records) ---------------------------------------------------

do
	now = 1000
	local store: { [number]: any } = { [7] = { at = 500, partner = 9 } }
	local reads, writes, broken = 0, 0, false
	local io = {
		read = function(userId: number): any
			reads += 1
			if broken then
				error("data store down")
			end
			return store[userId]
		end,
		write = function(userId: number, record: any)
			writes += 1
			store[userId] = record
		end,
	}
	local seen = DuoSeen.new(io, clock, clock)

	-- A cheat script spamming Duo invites reads each partner record once a minute at most.
	for _ = 1, 200 do
		local record = seen:get(7)
		assert(record and record.partner == 9 and record.at == 500)
	end
	assert(reads == 1, "200 invite checks made " .. reads .. " reads")

	-- Writing the same partner again soon after is skipped; a new partner is always written.
	seen:set(1, 7)
	seen:set(1, 7)
	seen:set(1, 7)
	assert(writes == 1, "unchanged records are not written again (" .. writes .. " writes)")
	seen:set(1, 0)
	assert(writes == 2 and store[1].partner == 0, "a changed partner is written at once")
	now += DuoSeen.REWRITE_SECONDS
	seen:set(1, 0)
	assert(writes == 3, "the 'last seen' time is still refreshed now and then")

	-- A failed read must not answer with an old copy: that could end a valid lock.
	local fresh = DuoSeen.new(io, clock, clock)
	broken = true
	assert(fresh:get(7) == nil, "no answer when the store can't be read")
	broken = false
	assert(fresh:get(7) == nil, "the failure is remembered for a moment, still no answer")
	now += DuoSeen.FAIL_SECONDS
	assert(fresh:get(7) ~= nil, "after a moment the store is read again")

	-- Bad data in the store is ignored instead of breaking the lock check.
	store[8] = { at = "soon", partner = "x" }
	assert(fresh:get(8) == nil)

	-- Without a data store (Studio) records stay in this server's memory.
	local memory = DuoSeen.new(nil, clock, clock)
	assert(memory:get(3) == nil)
	memory:set(3, 4)
	assert(memory:get(3).partner == 4)
end

print("security checks passed")
