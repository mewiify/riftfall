-- RBXScriptSignal for the fake game. Each handler runs as the owner that connected it (server or a player's
-- client), so a RemoteEvent fired to one player only reaches that player's handlers.

local Signal = {}
Signal.__index = Signal
Signal.__type = "RBXScriptSignal"

local Connection = {}
Connection.__index = Connection
Connection.__type = "RBXScriptConnection"

function Connection.Disconnect(self: any)
	self.Connected = false
	local list = self._signal._handlers
	local i = table.find(list, self)
	if i then
		table.remove(list, i)
	end
end
Connection.disconnect = Connection.Disconnect

export type Signal = any

-- scheduler: the world's Scheduler. name: shown in reports. deferred: handlers run at the next resume point
-- (true for anything crossing the network), otherwise right away like task.spawn.
function Signal.new(scheduler: any, name: string?, deferred: boolean?): Signal
	return setmetatable({ _scheduler = scheduler, _handlers = {}, _waiting = {}, _name = name or "Signal", _deferred = deferred }, Signal)
end

local function connect(self: any, f: (...any) -> ...any, once: boolean?): any
	assert(type(f) == "function", `{self._name}:Connect needs a function`)
	local c = setmetatable({ Connected = true, _signal = self, _f = f, _owner = self._scheduler:owner(), _once = once }, Connection)
	table.insert(self._handlers, c)
	return c
end

function Signal.Connect(self: any, f: (...any) -> ...any): any
	return connect(self, f)
end
Signal.connect = Signal.Connect
Signal.ConnectParallel = Signal.Connect

function Signal.Once(self: any, f: (...any) -> ...any): any
	return connect(self, f, true)
end

function Signal.Wait(self: any): ...any
	local thread = coroutine.running()
	table.insert(self._waiting, { thread = thread, owner = self._scheduler:owner() })
	return self._scheduler:park(self._name .. ":Wait()")
end
Signal.wait = Signal.Wait

-- Fires to every handler, or only to those whose owner passes `only(owner)`.
function Signal.FireFiltered(self: any, only: ((any) -> boolean)?, ...: any)
	local scheduler = self._scheduler
	for _, c in table.clone(self._handlers) do
		if c.Connected and (only == nil or only(c._owner)) then
			if c._once then
				c:Disconnect()
			end
			if self._deferred then
				scheduler:deferAs(c._owner, c._f, ...)
			else
				scheduler:spawnAs(c._owner, c._f, ...)
			end
		end
	end
	local waiting = self._waiting
	self._waiting = {}
	for _, w in waiting do
		if only == nil or only(w.owner) then
			scheduler:wake(w.thread, ...)
		else
			table.insert(self._waiting, w)
		end
	end
end

function Signal.Fire(self: any, ...: any)
	self:FireFiltered(nil, ...)
end

function Signal.count(self: any): number
	return #self._handlers
end

function Signal.__tostring(self: any): string
	return "Signal " .. self._name
end

return Signal
