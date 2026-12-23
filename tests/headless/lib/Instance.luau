-- Fake Roblox Instances. They behave like the real ones where game code can tell: properties check their names
-- and types against Roblox's API ("Sise is not a valid member of Frame" fails here as it does in Studio), children
-- can be found by name, signals fire, attributes only take the types Roblox allows. Classes with special behavior
-- (remotes, Players, stores...) add methods with Instance.define.

local roblox = require("@lune/roblox")
local Api = require("./Api")
local Signal = require("./Signal")
local Types = require("./Types")

local Instance = {}

-- Per-instance data, kept outside the proxy so every key read goes through __index.
local state: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
Instance.state = state

-- Special behavior per class: methods, computed reads (get), checked writes (set), init.
type Impl = {
	methods: { [string]: (...any) -> ...any }?,
	get: { [string]: (self: any) -> any }?,
	set: { [string]: (self: any, value: any) -> () }?,
	init: ((self: any) -> ())?,
}
local impls: { [string]: Impl } = {}

function Instance.define(className: string, impl: Impl)
	local old = impls[className]
	if old then
		for _, key in { "methods", "get", "set" } do
			if (impl :: any)[key] then
				(old :: any)[key] = (old :: any)[key] or {}
				for k, v in (impl :: any)[key] do
					(old :: any)[key][k] = v
				end
			end
		end
		old.init = impl.init or old.init
	else
		impls[className] = impl
	end
end

function Instance.implMethods(className: string): { [string]: any }
	local impl = impls[className]
	return impl and impl.methods or {}
end

local function isInstance(v: any): boolean
	return type(v) == "table" and state[v] ~= nil
end
Instance.is = isInstance

local function s(inst: any): any
	return state[inst] or error("not a fake Instance", 3)
end

local function chain(className: string): { string }
	local list = {}
	local c: string? = className
	while c do
		table.insert(list, c)
		local info = Api.info(c)
		c = info and info.super
	end
	if #list == 0 or list[#list] ~= "Instance" then
		table.insert(list, "Instance")
	end
	return list
end

local function findImpl(inst: any, kind: string, name: string): any
	for _, c in s(inst).chain do
		local impl = impls[c]
		local t = impl and (impl :: any)[kind]
		if t and t[name] ~= nil then
			return t[name]
		end
	end
	return nil
end

local function fullName(inst: any): string
	local parts = {}
	local cur = inst
	while cur and s(cur).class ~= "DataModel" do
		table.insert(parts, 1, s(cur).props.Name)
		cur = s(cur).parent
	end
	return table.concat(parts, ".")
end
Instance.fullName = fullName

local function signal(inst: any, name: string, deferred: boolean?): any
	local st = s(inst)
	local sig = st.signals[name]
	if not sig then
		sig = Signal.new(st.world.scheduler, fullName(inst) .. "." .. name, deferred)
		st.signals[name] = sig
	end
	return sig
end
Instance.signal = signal

local function fire(inst: any, name: string, ...: any)
	local sig = s(inst).signals[name]
	if sig then
		sig:Fire(...)
	end
end
Instance.fire = fire

local function fail(inst: any, message: string)
	error(message, 3)
end

-- Values Roblox stores for a property type when nothing was set and Lune has no default.
local ZERO: { [string]: () -> any } = {
	String = function()
		return ""
	end,
	Content = function()
		return ""
	end,
	ContentId = function()
		return ""
	end,
	Bool = function()
		return false
	end,
	Float = function()
		return 0
	end,
	Double = function()
		return 0
	end,
	Int = function()
		return 0
	end,
	Int64 = function()
		return 0
	end,
	UDim2 = function()
		return roblox.UDim2.new()
	end,
	UDim = function()
		return roblox.UDim.new()
	end,
	Vector2 = function()
		return roblox.Vector2.zero
	end,
	Vector3 = function()
		return roblox.Vector3.zero
	end,
	Color3 = function()
		return roblox.Color3.new()
	end,
	CFrame = function()
		return roblox.CFrame.new()
	end,
}

local NUMBER = { Float = true, Double = true, Int = true, Int64 = true }
local STRING = { String = true, Content = true, ContentId = true, BinaryString = true }

-- Checks and converts a value written to a property, the way Roblox does.
local function convert(inst: any, name: string, value: any): any
	local dt = Api.datatype(s(inst).class, name)
	if dt == nil or value == nil and dt == "Ref" then
		return value
	end
	local t = Types.typeof(value)
	local function bad()
		fail(inst, `Unable to assign property {name}. {dt} expected, got {t}`)
	end
	if NUMBER[dt] then
		if t ~= "number" then
			bad()
		end
	elseif STRING[dt] then
		if dt == "String" and t == "number" then
			return tostring(value)
		end
		if t ~= "string" and not (dt ~= "String" and t == "Content") then
			bad()
		end
	elseif dt == "Bool" then
		if t ~= "boolean" then
			bad()
		end
	elseif dt == "Ref" then
		if not isInstance(value) then
			bad()
		end
	elseif string.sub(dt, 1, 5) == "Enum." then
		local enumName = string.sub(dt, 6)
		local ok, enum = pcall(function()
			return (roblox.Enum :: any)[enumName]
		end)
		if ok and enum then
			if t == "string" then
				local okItem, item = pcall(function()
					return enum[value]
				end)
				if not okItem or not item then
					fail(inst, `Unable to assign property {name}. Invalid value "{value}" for enum {enumName}`)
				end
				return item
			elseif t == "number" then
				for _, item in enum:GetEnumItems() do
					if item.Value == value then
						return item
					end
				end
				fail(inst, `Unable to assign property {name}. Invalid value {value} for enum {enumName}`)
			elseif t ~= "EnumItem" then
				bad()
			elseif tostring(value.EnumType) ~= enumName and string.find(tostring(value), "Enum." .. enumName .. ".", 1, true) ~= 1 then
				fail(inst, `Unable to assign property {name}. {dt} expected, got {tostring(value)}`)
			end
		end
	elseif ZERO[dt] or dt == "Rect" or dt == "NumberRange" or dt == "NumberSequence" or dt == "ColorSequence" or dt == "Font" then
		if t ~= dt then
			bad()
		end
	end
	return value
end

local ATTRIBUTE_TYPES = {
	string = true,
	number = true,
	boolean = true,
	UDim = true,
	UDim2 = true,
	BrickColor = true,
	Color3 = true,
	Vector2 = true,
	Vector3 = true,
	CFrame = true,
	NumberSequence = true,
	ColorSequence = true,
	NumberRange = true,
	Rect = true,
	Font = true,
	EnumItem = true,
}

local Meta = {}

local function getChild(inst: any, name: string): any
	for _, child in s(inst).children do
		if state[child].props.Name == name then
			return child
		end
	end
	return nil
end

local function setParent(inst: any, parent: any)
	local st = s(inst)
	if st.locked then
		fail(inst, `The Parent property of {st.props.Name} is locked, current parent: NULL, new parent {parent and state[parent].props.Name or "NULL"}`)
	end
	if parent ~= nil and not isInstance(parent) then
		fail(inst, "Unable to assign property Parent. Object expected, got " .. typeof(parent))
	end
	if parent == st.parent then
		return
	end
	local cur = parent
	while cur do
		if cur == inst then
			fail(inst, `Attempt to set parent of {fullName(inst)} to {parent and fullName(parent)} would result in circular reference`)
		end
		cur = state[cur].parent
	end
	local old = st.parent
	if old then
		local list = state[old].children
		local i = table.find(list, inst)
		if i then
			table.remove(list, i)
		end
		fire(old, "ChildRemoved", inst)
		local a = old
		while a do
			fire(a, "DescendantRemoving", inst)
			a = state[a].parent
		end
	end
	st.parent = parent
	if parent then
		table.insert(state[parent].children, inst)
		fire(parent, "ChildAdded", inst)
		-- like Roblox, for the added instance and everything already inside it
		local added = { inst }
		for _, d in added do
			table.move(state[d].children, 1, #state[d].children, #added + 1, added)
		end
		local a = parent
		while a do
			for _, d in added do
				fire(a, "DescendantAdded", d)
			end
			a = state[a].parent
		end
		-- anyone waiting on WaitForChild for this name
		local waits = state[parent].childWaits[st.props.Name]
		if waits then
			state[parent].childWaits[st.props.Name] = nil
			for _, thread in waits do
				st.world.scheduler:wake(thread, inst)
			end
		end
	end
	fire(inst, "AncestryChanged", inst, parent)
	fire(inst, "Changed", "Parent")
	local ps = st.propSignals.Parent
	if ps then
		ps:Fire()
	end
end

local Methods: { [string]: (...any) -> ...any } = {}

function Methods.FindFirstChild(self: any, name: string, recursive: boolean?): any
	assert(type(name) == "string", "Argument 1 missing or nil")
	local found = getChild(self, name)
	if found or not recursive then
		return found
	end
	for _, child in s(self).children do
		local deep = Methods.FindFirstChild(child, name, true)
		if deep then
			return deep
		end
	end
	return nil
end

function Methods.WaitForChild(self: any, name: string, timeout: number?): any
	assert(type(name) == "string", "Argument 1 missing or nil")
	local found = getChild(self, name)
	if found then
		return found
	end
	local st = s(self)
	local scheduler = st.world.scheduler
	local thread = coroutine.running()
	st.childWaits[name] = st.childWaits[name] or {}
	table.insert(st.childWaits[name], thread)
	if timeout then
		scheduler:at(scheduler.now + timeout, thread, nil)
	end
	return scheduler:park(`{fullName(self)}:WaitForChild("{name}")`)
end

function Methods.FindFirstChildOfClass(self: any, className: string): any
	for _, child in s(self).children do
		if state[child].class == className then
			return child
		end
	end
	return nil
end

function Methods.FindFirstChildWhichIsA(self: any, className: string, recursive: boolean?): any
	for _, child in s(self).children do
		if Methods.IsA(child, className) then
			return child
		end
		if recursive then
			local deep = Methods.FindFirstChildWhichIsA(child, className, true)
			if deep then
				return deep
			end
		end
	end
	return nil
end

function Methods.FindFirstAncestor(self: any, name: string): any
	local cur = s(self).parent
	while cur do
		if state[cur].props.Name == name then
			return cur
		end
		cur = state[cur].parent
	end
	return nil
end

function Methods.FindFirstAncestorOfClass(self: any, className: string): any
	local cur = s(self).parent
	while cur do
		if state[cur].class == className then
			return cur
		end
		cur = state[cur].parent
	end
	return nil
end

function Methods.FindFirstAncestorWhichIsA(self: any, className: string): any
	local cur = s(self).parent
	while cur do
		if Methods.IsA(cur, className) then
			return cur
		end
		cur = state[cur].parent
	end
	return nil
end

function Methods.GetChildren(self: any): { any }
	return table.clone(s(self).children)
end

function Methods.GetDescendants(self: any): { any }
	local out = {}
	local function walk(inst)
		for _, child in state[inst].children do
			table.insert(out, child)
			walk(child)
		end
	end
	walk(self)
	return out
end

function Methods.IsA(self: any, className: string): boolean
	return table.find(s(self).chain, className) ~= nil
end

function Methods.IsDescendantOf(self: any, other: any): boolean
	local cur = s(self).parent
	while cur do
		if cur == other then
			return true
		end
		cur = state[cur].parent
	end
	return false
end

function Methods.IsAncestorOf(self: any, other: any): boolean
	return Methods.IsDescendantOf(other, self)
end

function Methods.GetFullName(self: any): string
	return fullName(self)
end

function Methods.ClearAllChildren(self: any)
	for _, child in table.clone(s(self).children) do
		Methods.Destroy(child)
	end
end

function Methods.Destroy(self: any)
	local st = s(self)
	if st.destroyed then
		return
	end
	fire(self, "Destroying")
	for _, child in table.clone(st.children) do
		Methods.Destroy(child)
	end
	setParent(self, nil)
	st.destroyed = true
	st.locked = true
	for _, sig in st.signals do
		for _, c in table.clone(sig._handlers) do
			c:Disconnect()
		end
	end
	for _, sig in st.propSignals do
		for _, c in table.clone(sig._handlers) do
			c:Disconnect()
		end
	end
end
Methods.Remove = Methods.Destroy

function Methods.Clone(self: any): any
	local st = s(self)
	if st.props.Archivable == false then
		return nil
	end
	local copy = Instance.new(st.world, st.class)
	local cs = state[copy]
	for k, v in st.props do
		if k ~= "Parent" then
			cs.props[k] = v
		end
	end
	for k, v in st.attrs do
		cs.attrs[k] = v
	end
	local d = Instance.data(self)
	if d.source or d.json then
		local cd = Instance.data(copy)
		cd.source, cd.json = d.source, d.json
	end
	for _, child in st.children do
		local c = Methods.Clone(child)
		if c then
			setParent(c, copy)
		end
	end
	local onClone = findImpl(self, "methods", "_cloned")
	if onClone then
		onClone(self, copy)
	end
	return copy
end

function Methods.GetAttribute(self: any, name: string): any
	return s(self).attrs[name]
end

function Methods.GetAttributes(self: any): { [string]: any }
	return table.clone(s(self).attrs)
end

function Methods.SetAttribute(self: any, name: string, value: any)
	if value ~= nil and not ATTRIBUTE_TYPES[Types.typeof(value)] then
		fail(self, `{typeof(value)} is not a supported attribute type`)
	end
	local st = s(self)
	if st.attrs[name] == value then
		return
	end
	st.attrs[name] = value
	fire(self, "AttributeChanged", name)
	local sig = st.attrSignals[name]
	if sig then
		sig:Fire()
	end
end

function Methods.GetAttributeChangedSignal(self: any, name: string): any
	local st = s(self)
	st.attrSignals[name] = st.attrSignals[name] or Signal.new(st.world.scheduler, fullName(self) .. " attribute " .. name)
	return st.attrSignals[name]
end

function Methods.GetPropertyChangedSignal(self: any, name: string): any
	local st = s(self)
	local kind = Api.member(st.class, name)
	if kind ~= "prop" and kind ~= "readOnly" and not findImpl(self, "get", name) then
		fail(self, `{name} is not a valid property name.`)
	end
	st.propSignals[name] = st.propSignals[name] or Signal.new(st.world.scheduler, fullName(self) .. " property " .. name)
	return st.propSignals[name]
end

function Methods.GetTags(self: any): { string }
	local out = {}
	for tag in s(self).tags do
		table.insert(out, tag)
	end
	return out
end

function Methods.HasTag(self: any, tag: string): boolean
	return s(self).tags[tag] == true
end

function Methods.AddTag(self: any, tag: string)
	s(self).tags[tag] = true
end

function Methods.RemoveTag(self: any, tag: string)
	s(self).tags[tag] = nil
end

function Methods.GetActor(self: any): any
	return nil
end

Meta.__index = function(self: any, key: any): any
	local st = state[self]
	if type(key) ~= "string" then
		error(`invalid key to Instance: {tostring(key)}`, 2)
	end
	-- special methods and computed values for this class
	local m = findImpl(self, "methods", key)
	if m then
		return m
	end
	local g = findImpl(self, "get", key)
	if g then
		return g(self)
	end
	if key == "Parent" then
		return st.parent
	elseif key == "ClassName" then
		return st.class
	end
	local v = st.props[key]
	if v ~= nil then
		return v
	end
	local kind = Api.member(st.class, key)
	if kind == "prop" or kind == "readOnly" or kind == "callback" then
		if kind == "callback" then
			return nil
		end
		local d = Api.default(st.class, key)
		if d ~= nil then
			return d
		end
		local dt = Api.datatype(st.class, key)
		local zero = dt and ZERO[dt]
		return if zero then zero() else nil
	end
	if Methods[key] then
		return Methods[key]
	end
	local child = getChild(self, key)
	if child then
		return child
	end
	if kind == "event" then
		return signal(self, key)
	elseif kind == "function" then
		-- A real Roblox method the fake doesn't do yet: it runs, returns nothing, and is listed in the report
		-- so nobody mistakes "passed" for "tested".
		return function()
			st.world:note(`not faked: {st.class}:{key}()`)
			return nil
		end
	end
	error(`{key} is not a valid member of {st.class} "{fullName(self)}"`, 2)
end

Meta.__newindex = function(self: any, key: any, value: any)
	local st = state[self]
	if key == "Parent" then
		setParent(self, value)
		return
	end
	local setter = findImpl(self, "set", key)
	local kind = Api.member(st.class, key)
	if not setter then
		if kind == "readOnly" then
			error(`Unable to assign property {key}. Property is read only`, 2)
		elseif kind == "event" or kind == "function" or Methods[key] or (kind == nil and not findImpl(self, "get", key)) then
			if kind == nil and getChild(self, key) == nil then
				error(`{key} is not a valid member of {st.class} "{fullName(self)}"`, 2)
			end
			error(`Unable to assign property {key}`, 2)
		end
	end
	if kind == "callback" and value ~= nil and type(value) ~= "function" then
		error(`{key} must be a function`, 2)
	end
	if kind == "prop" then
		value = convert(self, key, value)
	end
	local old = st.props[key]
	if key == "Name" then
		value = tostring(value)
	end
	if setter then
		setter(self, value)
	else
		st.props[key] = value
	end
	if old ~= value then
		fire(self, "Changed", key)
		local ps = st.propSignals[key]
		if ps then
			ps:Fire()
		end
		if key == "Name" and st.parent then
			local waits = state[st.parent].childWaits[value]
			if waits then
				state[st.parent].childWaits[value] = nil
				for _, thread in waits do
					st.world.scheduler:wake(thread, self)
				end
			end
		end
	end
end

Meta.__tostring = function(self: any): string
	return state[self].props.Name
end

Meta.__type = "Instance"

-- Makes an Instance in `world` (the fake game it belongs to).
function Instance.new(world: any, className: string, parent: any?): any
	if not Api.exists(className) and not impls[className] then
		error(`Unable to create an Instance of type "{className}"`, 2)
	end
	local inst = setmetatable({}, Meta)
	state[inst] = {
		world = world,
		class = className,
		chain = chain(className),
		props = { Name = className },
		children = {},
		parent = nil,
		attrs = {},
		tags = {},
		signals = {},
		propSignals = {},
		attrSignals = {},
		childWaits = {},
		data = {}, -- room for class behavior (a remote's handler, a player's client...)
	}
	for _, c in state[inst].chain do
		local impl = impls[c]
		if impl and impl.init then
			impl.init(inst)
		end
	end
	if parent then
		setParent(inst, parent)
	end
	return inst
end

-- Private per-instance storage for class behavior.
function Instance.data(inst: any): { [string]: any }
	return s(inst).data
end

function Instance.className(inst: any): string
	return s(inst).class
end

function Instance.world(inst: any): any
	return s(inst).world
end

function Instance.rawSet(inst: any, key: string, value: any)
	s(inst).props[key] = value
end

return Instance
