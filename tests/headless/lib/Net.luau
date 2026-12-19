-- What happens to values when they cross the network or go into a data store. Roblox copies tables, drops
-- functions and metatables, turns odd keys into strings and loses data in mixed or gappy tables. The fake does
-- the same and lists every case, because these are bugs that only show up with two machines.

local Instance = require("./Instance")
local Types = require("./Types")

local Net = {}

local function warnOnce(world: any, text: string)
	world.netWarnings = world.netWarnings or {}
	world.netWarnings[text] = (world.netWarnings[text] or 0) + 1
end

type Shape = { array: number, strings: number, numbers: number, other: number, gaps: boolean }

local function shape(t: { [any]: any }): Shape
	local n = #t
	local strings, numbers, other = 0, 0, 0
	local maxN = 0
	for k in t do
		local kt = type(k)
		if kt == "string" then
			strings += 1
		elseif kt == "number" then
			numbers += 1
			if k > maxN then
				maxN = k
			end
		else
			other += 1
		end
	end
	return { array = n, strings = strings, numbers = numbers, other = other, gaps = numbers > 0 and (numbers ~= n or maxN ~= n) }
end
Net.shape = shape

local function isServerOnly(inst: any): boolean
	local cur = inst
	while cur do
		local c = Instance.className(cur)
		if c == "ServerScriptService" or c == "ServerStorage" then
			return true
		end
		cur = Instance.state[cur].parent
	end
	return false
end

local function copyValue(world: any, where: string, direction: string?, value: any, seen: { [any]: boolean }, path: string): any
	local t = Types.typeof(value)
	if t == "function" then
		warnOnce(world, `{where}: a function at {path} arrives as nil (functions can't be sent)`)
		return nil
	elseif t == "thread" then
		warnOnce(world, `{where}: a thread at {path} arrives as nil`)
		return nil
	elseif t == "Instance" then
		if Instance.state[value].destroyed then
			return nil
		end
		if direction == "server to client" and isServerOnly(value) then
			warnOnce(world, `{where}: {Instance.fullName(value)} at {path} arrives as nil (the client can't see server-only objects)`)
			return nil
		end
		return value
	elseif t ~= "table" then
		return value
	end
	if seen[value] then
		error(`{where}: the table at {path} contains itself and can't be sent`, 0)
	end
	seen[value] = true
	if getmetatable(value) ~= nil then
		warnOnce(world, `{where}: the table at {path} loses its metatable`)
	end
	local s = shape(value)
	local out = {}
	if s.strings > 0 and s.numbers > 0 then
		warnOnce(world, `{where}: the table at {path} mixes number and string keys; Roblox keeps only one kind`)
		for k, v in value do
			if type(k) == "string" then
				out[k] = copyValue(world, where, direction, v, seen, path .. "." .. k)
			end
		end
	elseif s.gaps then
		warnOnce(world, `{where}: the list at {path} has gaps or doesn't start at 1, so some items can be lost`)
		for i = 1, s.array do
			out[i] = copyValue(world, where, direction, value[i], seen, path .. "[" .. i .. "]")
		end
	else
		for k, v in value do
			local key = k
			if type(k) ~= "string" and type(k) ~= "number" then
				warnOnce(world, `{where}: a {Types.typeof(k)} key at {path} becomes a string`)
				key = tostring(k)
			end
			out[key] = copyValue(world, where, direction, v, seen, path .. "." .. tostring(key))
		end
	end
	seen[value] = nil
	return out
end

-- Copies remote arguments the way they arrive on the other side. remote: the RemoteEvent/RemoteFunction.
function Net.send(world: any, remote: any, direction: string, packed: any): any
	local where = `{remote.Name} ({direction})`
	local out = { n = packed.n }
	for i = 1, packed.n do
		out[i] = copyValue(world, where, direction, packed[i], {}, "argument " .. i)
	end
	local size = Net.size(packed)
	if size > 100000 then
		warnOnce(world, `{where}: about {math.floor(size / 1000)} KB in one message; big payloads lag phones`)
	end
	world.traffic = world.traffic or {}
	local entry = world.traffic[remote.Name] or { calls = 0, bytes = 0, biggest = 0 }
	entry.calls += 1
	entry.bytes += size
	entry.biggest = math.max(entry.biggest, size)
	world.traffic[remote.Name] = entry
	return out
end

-- Copies Bindable arguments (same side, so Instances stay, but tables are still copied).
function Net.copy(world: any, inst: any, packed: any): any
	local out = { n = packed.n }
	for i = 1, packed.n do
		out[i] = copyValue(world, inst.Name .. " (bindable)", nil, packed[i], {}, "argument " .. i)
	end
	return out
end

-- Rough size in bytes of a value as Roblox would send it.
function Net.size(value: any, seen: { [any]: boolean }?): number
	local t = Types.typeof(value)
	if t == "string" then
		return #value + 2
	elseif t == "number" then
		return 9
	elseif t == "boolean" or t == "nil" then
		return 1
	elseif t == "table" then
		seen = seen or {}
		if (seen :: any)[value] then
			return 0
		end
		(seen :: any)[value] = true
		local total = 2
		for k, v in value do
			if k ~= "n" then
				total += Net.size(k, seen) + Net.size(v, seen)
			end
		end
		return total
	end
	return 12
end

-- Can this value go into a DataStore or MemoryStore? Returns nil if yes, or the reason Roblox would refuse it.
function Net.storeProblem(value: any, path: string?, seen: { [any]: boolean }?): string?
	path = path or "value"
	local t = Types.typeof(value)
	if t == "nil" or t == "boolean" or t == "string" then
		if t == "string" and not utf8.len(value) then
			return `{path} is not valid UTF-8`
		end
		return nil
	elseif t == "number" then
		if value ~= value then
			return `{path} is NaN`
		elseif value == math.huge or value == -math.huge then
			return `{path} is infinite`
		end
		return nil
	elseif t ~= "table" then
		return `{path} is a {t}, which data stores can't hold`
	end
	seen = seen or {}
	if (seen :: any)[value] then
		return `{path} contains itself`
	end
	(seen :: any)[value] = true
	local s = shape(value)
	if s.other > 0 then
		return `{path} has keys that are not strings or numbers`
	end
	if s.strings > 0 and s.numbers > 0 then
		return `{path} mixes number and string keys`
	end
	if s.gaps then
		return `{path} is a list with gaps (or number keys that don't start at 1)`
	end
	for k, v in value do
		local problem = Net.storeProblem(v, (path :: string) .. "." .. tostring(k), seen)
		if problem then
			return problem
		end
	end
	;(seen :: any)[value] = nil
	return nil
end

function Net.check(world: any, value: any, where: string)
	local problem = Net.storeProblem(value)
	if problem then
		warnOnce(world, `{where}: {problem}`)
	end
end

return Net
