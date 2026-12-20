-- The fake game's clock and task scheduler. Time is virtual: nothing really waits, `task.wait(60)` just moves the
-- clock. Every thread remembers who runs it ("server", or a fake player's client), so a remote call knows which
-- player sent it and an error report says where it came from.

export type Owner = any

local Scheduler = {}
Scheduler.__index = Scheduler

export type Scheduler = typeof(setmetatable(
	{} :: {
		now: number,
		ready: { { thread: thread, args: { any }, n: number } },
		timers: { { at: number, seq: number, thread: thread, args: { any }, n: number } },
		owners: { [thread]: Owner },
		waiting: { [thread]: { what: string, since: number } },
		cancelled: { [thread]: boolean },
		errors: { { owner: Owner, message: string, at: number } },
		seq: number,
		onError: ((owner: Owner, message: string) -> ())?,
	},
	Scheduler
))

function Scheduler.new(): Scheduler
	return setmetatable({
		now = 0,
		ready = {},
		timers = {},
		owners = setmetatable({}, { __mode = "k" }) :: any,
		waiting = setmetatable({}, { __mode = "k" }) :: any,
		cancelled = setmetatable({}, { __mode = "k" }) :: any,
		errors = {},
		seq = 0,
		onError = nil,
	}, Scheduler)
end

-- Who runs the current thread (nil outside the fake game).
function Scheduler.owner(self: Scheduler): Owner
	local thread = coroutine.running()
	return thread and self.owners[thread]
end

function Scheduler.report(self: Scheduler, owner: Owner, message: string)
	table.insert(self.errors, { owner = owner, message = message, at = self.now })
	if self.onError then
		self.onError(owner, message)
	end
end

-- Resumes a thread now. Errors are recorded, like Studio's output window, and never stop the test.
function Scheduler.resume(self: Scheduler, thread: thread, ...: any): boolean
	if self.cancelled[thread] or coroutine.status(thread) ~= "suspended" then
		return false
	end
	self.waiting[thread] = nil
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		self:report(self.owners[thread], tostring(err) .. "\n" .. debug.traceback(thread))
	elseif
		coroutine.status(thread) == "suspended"
		and not self.waiting[thread]
		and not self.yielding
		and debug.info(thread, 1, "s") == "__mlua_async_poll"
	then
		-- It paused inside a Lune call, so Lune's own scheduler holds it and the fake clock lost it.
		-- (A raw coroutine.yield is fine: game code like ProfileStore's free threads resumes it later.)
		self:report(self.owners[thread], "a thread paused inside a Lune call the fake game doesn't run\n" .. debug.traceback(thread))
	end
	return ok
end

-- Makes a thread for a function, owned by `owner` (default: whoever runs the current thread).
function Scheduler.thread(self: Scheduler, f: ((...any) -> ...any) | thread, owner: Owner?): thread
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	if self.owners[thread] == nil then
		self.owners[thread] = if owner ~= nil then owner else self:owner()
	end
	return thread
end

-- task.spawn: runs right away until it first yields.
function Scheduler.spawn(self: Scheduler, f: any, ...: any): thread
	local thread = self:thread(f)
	self:resume(thread, ...)
	return thread
end

-- Like spawn, but with an explicit owner (used to start scripts and fire events to a given player).
function Scheduler.spawnAs(self: Scheduler, owner: Owner, f: any, ...: any): thread
	local thread = self:thread(f, owner)
	self:resume(thread, ...)
	return thread
end

function Scheduler.defer(self: Scheduler, f: any, ...: any): thread
	local thread = self:thread(f)
	table.insert(self.ready, { thread = thread, args = { ... }, n = select("#", ...) })
	return thread
end

function Scheduler.deferAs(self: Scheduler, owner: Owner, f: any, ...: any): thread
	local thread = self:thread(f, owner)
	table.insert(self.ready, { thread = thread, args = { ... }, n = select("#", ...) })
	return thread
end

function Scheduler.at(self: Scheduler, at: number, thread: thread, ...: any)
	self.seq += 1
	local timer = { at = at, seq = self.seq, thread = thread, args = { ... }, n = select("#", ...) }
	-- keep timers sorted by time, then by order added
	local i = #self.timers
	while i >= 1 and (self.timers[i].at > at or (self.timers[i].at == at and self.timers[i].seq > timer.seq)) do
		i -= 1
	end
	table.insert(self.timers, i + 1, timer)
end

function Scheduler.delay(self: Scheduler, seconds: number?, f: any, ...: any): thread
	local thread = self:thread(f)
	self:at(self.now + math.max(seconds or 0, 0), thread, ...)
	return thread
end

-- task.wait: yields the current thread and returns the time that passed.
function Scheduler.wait(self: Scheduler, seconds: number?): number
	local thread = coroutine.running()
	assert(self.owners[thread] ~= nil, "task.wait was called outside the fake game")
	local start = self.now
	self:at(self.now + math.max(seconds or 0, 1 / 60), thread)
	self.waiting[thread] = { what = `task.wait({seconds or 0})`, since = start }
	coroutine.yield()
	return self.now - start
end

-- Yields the current thread until `wake` is called with it. `what` describes the wait for "stuck" reports.
function Scheduler.park(self: Scheduler, what: string): ...any
	local thread = coroutine.running()
	assert(self.owners[thread] ~= nil, what .. " was called outside the fake game")
	self.waiting[thread] = { what = what, since = self.now }
	return coroutine.yield()
end

function Scheduler.wake(self: Scheduler, thread: thread, ...: any)
	self.waiting[thread] = nil
	table.insert(self.ready, { thread = thread, args = { ... }, n = select("#", ...) })
end

function Scheduler.cancel(self: Scheduler, thread: thread)
	self.cancelled[thread] = true
	self.waiting[thread] = nil
	if coroutine.status(thread) == "suspended" then
		pcall(coroutine.close, thread)
	end
end

-- Runs everything that is ready now, including what that work makes ready. Does not move the clock.
function Scheduler.flush(self: Scheduler)
	local guard = 0
	while #self.ready > 0 do
		local batch = self.ready
		self.ready = {}
		for _, item in batch do
			self:resume(item.thread, table.unpack(item.args, 1, item.n))
		end
		guard += 1
		if guard > 100000 then
			error("the fake game never settled: something keeps scheduling work with no wait")
		end
	end
end

-- Moves the clock forward by `seconds`, running every timer that comes due on the way.
function Scheduler.advance(self: Scheduler, seconds: number)
	local target = self.now + seconds
	self:flush()
	while #self.timers > 0 and self.timers[1].at <= target do
		local timer = table.remove(self.timers, 1) :: any
		self.now = math.max(self.now, timer.at)
		self:resume(timer.thread, table.unpack(timer.args, 1, timer.n))
		self:flush()
	end
	self.now = target
end

-- Runs until `done()` is true, moving the clock to each next timer. Fails after `limit` virtual seconds.
function Scheduler.runUntil(self: Scheduler, done: () -> boolean, limit: number, what: string)
	local stop = self.now + limit
	self:flush()
	while not done() do
		local nextTimer = self.timers[1]
		if not nextTimer or nextTimer.at > stop then
			error(`{what} did not finish within {limit} game seconds`, 0)
		end
		table.remove(self.timers, 1)
		self.now = math.max(self.now, nextTimer.at)
		self:resume(nextTimer.thread, table.unpack(nextTimer.args, 1, nextTimer.n))
		self:flush()
	end
end

-- Threads still parked on something for at least `seconds` (an endless WaitForChild, a queue nobody fills).
function Scheduler.stuck(self: Scheduler, seconds: number): { { owner: Owner, what: string, trace: string } }
	local out = {}
	for thread, info in self.waiting do
		if self.now - info.since >= seconds and coroutine.status(thread) == "suspended" and not info.what:match("^task%.wait") then
			table.insert(out, { owner = self.owners[thread], what = info.what, trace = debug.traceback(thread) })
		end
	end
	return out
end

return Scheduler
