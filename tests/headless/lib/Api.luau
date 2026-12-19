-- What Roblox classes really have: properties, read-only properties, events, functions and callbacks
-- (from api/members.json), plus default property values from Lune's copy of Roblox's reflection data.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local Api = {}

local raw = serde.decode("json", fs.readFile("tests/headless/api/members.json")).classes
local reflection = roblox.getReflectionDatabase()

type Info = {
	name: string,
	super: string?,
	props: { [string]: boolean },
	readOnly: { [string]: boolean },
	events: { [string]: boolean },
	functions: { [string]: boolean },
	callbacks: { [string]: boolean },
	types: { [string]: string },
	defaults: { [string]: any },
}

local cache: { [string]: Info | false } = {}

local function words(s: string): { [string]: boolean }
	local set = {}
	for w in string.gmatch(s, "%S+") do
		set[w] = true
	end
	return set
end

function Api.info(className: string): Info?
	local hit = cache[className]
	if hit ~= nil then
		return hit or nil
	end
	local entry = raw[className]
	if not entry then
		cache[className] = false
		return nil
	end
	local info: Info = {
		name = className,
		super = if entry[1] ~= "<<<ROOT>>>" then entry[1] else nil,
		props = words(entry[2]),
		readOnly = words(entry[3]),
		events = words(entry[4]),
		functions = words(entry[5]),
		callbacks = words(entry[6]),
		types = {},
		defaults = {},
	}
	local ok, class = pcall(function()
		return reflection:GetClass(className)
	end)
	if ok and class then
		for name, prop in class.Properties do
			info.types[name] = prop.Datatype
		end
		for name, value in class.DefaultProperties or {} do
			info.defaults[name] = value
		end
	end
	cache[className] = info
	return info
end

function Api.exists(className: string): boolean
	return raw[className] ~= nil
end

-- Walks the class and its superclasses. Returns the kind of member ("prop", "readOnly", "event", "function",
-- "callback") and the class that declares it, or nil if Roblox has no such member.
function Api.member(className: string, name: string): (string?, string?)
	local c: string? = className
	while c do
		local info = Api.info(c)
		if not info then
			return nil
		end
		if info.props[name] then
			return "prop", c
		elseif info.readOnly[name] then
			return "readOnly", c
		elseif info.events[name] then
			return "event", c
		elseif info.functions[name] then
			return "function", c
		elseif info.callbacks[name] then
			return "callback", c
		end
		c = info.super
	end
	return nil
end

function Api.isA(className: string, other: string): boolean
	local c: string? = className
	while c do
		if c == other then
			return true
		end
		local info = Api.info(c)
		c = info and info.super
	end
	return false
end

-- The value type Roblox expects for a property, like "UDim2", "Float", "Enum.Font" or "Ref".
function Api.datatype(className: string, name: string): string?
	local c: string? = className
	while c do
		local info = Api.info(c)
		if not info then
			return nil
		end
		if info.types[name] then
			return info.types[name]
		end
		c = info.super
	end
	return nil
end

function Api.default(className: string, name: string): any
	local c: string? = className
	while c do
		local info = Api.info(c)
		if not info then
			return nil
		end
		if info.defaults[name] ~= nil then
			return info.defaults[name]
		end
		c = info.super
	end
	return nil
end

return Api
