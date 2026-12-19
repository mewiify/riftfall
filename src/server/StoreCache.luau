--!strict
-- A small cache in front of a data store or MemoryStore read, so spammed requests can't use up the
-- server's request budget (which ProfileStore needs for loading and saving players).
--   * A good answer is kept for `ttl` seconds; a failed read is remembered for `failTtl` seconds, so a
--     store outage doesn't turn every request into another call.
--   * When several threads ask for the same key at once, only the first one calls the store; the others
--     wait for its answer.
-- Pure Luau with no Roblox services, so tests/security.luau can check it in Lune.

local StoreCache = {}
StoreCache.__index = StoreCache

type Entry = { ok: boolean, value: any, at: number }

export type Cache = typeof(setmetatable(
	{} :: {
		ttl: number,
		failTtl: number,
		clock: () -> number,
		entries: { [any]: Entry },
		pending: { [any]: { thread } },
	},
	StoreCache
))

-- clock: seconds, os.clock by default (tests pass their own).
function StoreCache.new(ttl: number, failTtl: number, clock: (() -> number)?): Cache
	return setmetatable({
		ttl = ttl,
		failTtl = failTtl,
		clock = clock or os.clock,
		entries = {},
		pending = {},
	}, StoreCache)
end

-- The cached answer for `key` if it is still fresh: (true, ok, value), else (false).
function StoreCache.peek(self: Cache, key: any): (boolean, boolean?, any)
	local e = self.entries[key]
	if not e then
		return false
	end
	local age = self.clock() - e.at
	if age < (if e.ok then self.ttl else self.failTtl) then
		return true, e.ok, e.value
	end
	return false
end

-- Returns (ok, value). `read` is called only when nothing fresh is cached and no other thread is reading
-- this key; it must return (ok, value) and may yield. Errors inside `read` count as a failed read.
function StoreCache.get(self: Cache, key: any, read: () -> (boolean, any)): (boolean, any)
	local hit, ok, value = self:peek(key)
	if hit then
		return ok :: boolean, value
	end
	local waiting = self.pending[key]
	if waiting then
		table.insert(waiting, coroutine.running())
		return coroutine.yield()
	end
	waiting = {}
	self.pending[key] = waiting
	local called, readOk, readValue = pcall(read)
	ok = called and readOk == true
	value = if ok then readValue else nil
	self.entries[key] = { ok = ok :: boolean, value = value, at = self.clock() }
	self.pending[key] = nil
	for _, thread in (waiting :: any) :: { thread } do
		task.spawn(thread, ok, value)
	end
	return ok :: boolean, value
end

-- Puts a value this server knows is current (for example one it just wrote) into the cache.
function StoreCache.set(self: Cache, key: any, value: any)
	self.entries[key] = { ok = true, value = value, at = self.clock() }
end

-- Makes the next get() read the store again within `seconds` (default now).
function StoreCache.expireIn(self: Cache, key: any, seconds: number?)
	local e = self.entries[key]
	if e then
		local life = if e.ok then self.ttl else self.failTtl
		e.at = math.min(e.at, self.clock() - life + (seconds or 0))
	end
end

-- Drops everything older than its lifetime, so a long-running server doesn't keep every key forever.
function StoreCache.prune(self: Cache)
	local now = self.clock()
	for key, e in self.entries do
		if now - e.at >= math.max(self.ttl, self.failTtl) then
			self.entries[key] = nil
		end
	end
end

return StoreCache
