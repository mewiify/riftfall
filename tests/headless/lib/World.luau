-- One fake Roblox server: a DataModel built from default.project.json the way Rojo builds it, the real server
-- scripts running in it, and fake players (each with their own client) who can join, call remotes and leave.

local fs = require("./Files")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local Instance = require("./Instance")
local Types = require("./Types")
local Api = require("./Api")
local Client = require("./Client")

local World = {}
World.__index = World

local LIBS = {
	"assert", "error", "getmetatable", "setmetatable", "ipairs", "pairs", "next", "pcall", "xpcall", "rawequal",
	"rawget", "rawset", "rawlen", "select", "tonumber", "tostring", "type", "unpack", "newproxy", "gcinfo",
	"math", "string", "table", "coroutine", "bit32", "utf8", "buffer", "vector",
}

local ROBLOX_TYPES = {
	"Axes", "BrickColor", "CFrame", "Color3", "ColorSequence", "ColorSequenceKeypoint", "Faces", "Font", "NumberRange",
	"NumberSequence", "NumberSequenceKeypoint", "PhysicalProperties", "Ray", "Rect", "Region3", "Region3int16", "UDim",
	"UDim2", "Vector2", "Vector2int16", "Vector3", "Vector3int16", "Enum",
}

local function describe(owner: any): string
	return if owner then owner.label else "test"
end
World.describe = describe

-- universe: the Universe this server belongs to. opts: { studio, placeId, jobId, privateServerId, name, placeVersion }
function World.new(universe: any, opts: any): any
	local self = setmetatable({}, World)
	self.universe = universe
	self.scheduler = universe.scheduler
	self.studio = if opts.studio ~= nil then opts.studio else universe.studio
	self.placeId = opts.placeId or universe.placeId
	self.gameId = universe.gameId
	self.jobId = opts.jobId or universe:newJobId()
	self.privateServerId = opts.privateServerId or ""
	self.privateServerOwnerId = opts.privateServerOwnerId or 0
	self.reservedCode = opts.reservedCode
	self.placeVersion = opts.placeVersion or universe.placeVersion -- the published version this server runs
	self.name = opts.name or ("server " .. tostring(#universe.servers + 1))
	self.notes = {} -- "not faked" members that game code used, so a pass is not mistaken for a full test
	self.log = {}
	self.clients = {}
	self.closing = {} -- BindToClose callbacks
	self.running = true
	self.owner = { kind = "server", label = self.name, world = self, modules = {}, loading = {}, G = {}, shared = {} }
	self.game = Instance.new(self, "DataModel")
	Instance.rawSet(self.game, "Name", "Game")
	self:buildTree()
	return self
end

function World.note(self: any, text: string)
	self.notes[text] = (self.notes[text] or 0) + 1
end

function World.print(self: any, owner: any, kind: string, ...: any)
	local parts = table.pack(...)
	for i = 1, parts.n do
		parts[i] = tostring(parts[i])
	end
	local line = table.concat(parts, " ", 1, parts.n)
	table.insert(self.log, { owner = describe(owner), kind = kind, text = line, at = self.scheduler.now })
	if self.universe.verbose then
		print(`[{describe(owner)}{if kind == "warn" then " warn" else ""}] {line}`)
	end
end

-- Services -------------------------------------------------------------------------------------------------------

function World.service(self: any, name: string): any
	local found = Instance.state[self.game].children
	for _, child in found do
		if Instance.className(child) == name then
			return child
		end
	end
	if not Api.exists(name) or not Api.isA(name, "Instance") then
		error(`'{name}' is not a valid Service name`, 3)
	end
	local inst = Instance.new(self, name)
	Instance.rawSet(inst, "Name", name)
	inst.Parent = self.game
	return inst
end

-- Building the place from default.project.json (the same rules Rojo uses) ---------------------------------------

local function stripExt(file: string): (string, string?)
	for _, ext in { ".server.luau", ".client.luau", ".server.lua", ".client.lua", ".luau", ".lua", ".txt", ".json" } do
		if string.sub(file, -#ext) == ext then
			return string.sub(file, 1, -#ext - 1), ext
		end
	end
	return file, nil
end

local SCRIPT_CLASS = {
	[".server.luau"] = "Script",
	[".server.lua"] = "Script",
	[".client.luau"] = "LocalScript",
	[".client.lua"] = "LocalScript",
	[".luau"] = "ModuleScript",
	[".lua"] = "ModuleScript",
}

function World.buildPath(self: any, path: string, name: string, parent: any): any
	if fs.isDir(path) then
		local inst
		for _, init in { "init.server.luau", "init.client.luau", "init.luau", "init.server.lua", "init.client.lua", "init.lua" } do
			if fs.isFile(path .. "/" .. init) then
				local _, ext = stripExt(init)
				inst = Instance.new(self, SCRIPT_CLASS[ext :: string])
				Instance.data(inst).source = path .. "/" .. init
				break
			end
		end
		inst = inst or Instance.new(self, "Folder")
		Instance.rawSet(inst, "Name", name)
		local entries = fs.readDir(path)
		table.sort(entries)
		for _, entry in entries do
			if not string.match(entry, "^init%.") and not string.match(entry, "%.meta%.json$") and string.sub(entry, 1, 1) ~= "." then
				local childName = stripExt(entry)
				self:buildPath(path .. "/" .. entry, childName, inst)
			end
		end
		inst.Parent = parent
		return inst
	end
	local base, ext = stripExt(path)
	local _ = base
	local inst
	if ext and SCRIPT_CLASS[ext] then
		inst = Instance.new(self, SCRIPT_CLASS[ext])
		Instance.data(inst).source = path
	elseif ext == ".txt" then
		inst = Instance.new(self, "StringValue")
		Instance.rawSet(inst, "Value", fs.readFile(path))
	elseif ext == ".json" then
		inst = Instance.new(self, "ModuleScript")
		Instance.data(inst).json = path
	else
		return nil -- Rojo ignores other files
	end
	Instance.rawSet(inst, "Name", name)
	inst.Parent = parent
	return inst
end

function World.buildNode(self: any, node: any, name: string, parent: any): any
	local inst
	if node["$path"] then
		inst = self:buildPath(node["$path"], name, parent)
	elseif parent == self.game then
		inst = self:service(node["$className"] or name)
	elseif not node["$className"] and (name == "StarterPlayerScripts" or name == "StarterCharacterScripts") then
		-- Rojo takes these class names from the node's name; the place already has one of each
		inst = parent:FindFirstChild(name) or Instance.new(self, name, parent)
	else
		inst = Instance.new(self, node["$className"] or "Folder")
		Instance.rawSet(inst, "Name", name)
		inst.Parent = parent
	end
	for key, value in node["$properties"] or {} do
		Instance.rawSet(inst, key, value)
	end
	local keys = {}
	for key in node do
		if string.sub(key, 1, 1) ~= "$" then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	for _, key in keys do
		self:buildNode(node[key], key, inst)
	end
	return inst
end

function World.buildTree(self: any)
	local project = serde.decode("json", fs.readFile("default.project.json"))
	-- services every place has, even when the project file doesn't name them
	for _, name in { "Workspace", "Players", "ReplicatedStorage", "ReplicatedFirst", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "Lighting", "SoundService", "RunService" } do
		self:service(name)
	end
	local sp = self:service("StarterPlayer")
	if not sp:FindFirstChild("StarterPlayerScripts") then
		Instance.new(self, "StarterPlayerScripts", sp)
	end
	if not sp:FindFirstChild("StarterCharacterScripts") then
		Instance.new(self, "StarterCharacterScripts", sp)
	end
	for key, node in project.tree do
		if string.sub(key, 1, 1) ~= "$" then
			self:buildNode(node, key, self.game)
		end
	end
	local ws = self:service("Workspace")
	if not ws:FindFirstChild("Camera") then
		local cam = Instance.new(self, "Camera", ws)
		Instance.rawSet(ws, "CurrentCamera", cam)
	end
	if not ws:FindFirstChild("Terrain") then
		Instance.new(self, "Terrain", ws)
	end
end

-- Running code -----------------------------------------------------------------------------------------------------

function World.globals(self: any, owner: any): any
	if owner.globals then
		return owner.globals
	end
	local world = self
	local scheduler = self.scheduler
	local universe = self.universe
	local g: any = {}
	for _, name in LIBS do
		g[name] = (_G :: any)[name] or (getfenv and getfenv(0)[name])
	end
	-- the standard library lives in Lune's global environment, not in _G
	g.assert, g.error, g.getmetatable, g.setmetatable, g.ipairs, g.pairs, g.next = assert, error, getmetatable, setmetatable, ipairs, pairs, next
	g.pcall, g.xpcall, g.rawequal, g.rawget, g.rawset, g.rawlen, g.select = pcall, xpcall, rawequal, rawget, rawset, rawlen, select
	g.tonumber, g.tostring, g.type, g.unpack, g.newproxy, g.gcinfo = tonumber, tostring, type, table.unpack, newproxy, gcinfo
	g.math, g.string, g.table, g.coroutine, g.bit32, g.utf8, g.buffer = math, string, table, coroutine, bit32, utf8, buffer
	g.vector = (vector :: any)
	for _, name in ROBLOX_TYPES do
		g[name] = (roblox :: any)[name]
	end
	g.TweenInfo = Types.TweenInfo
	g.Content = Types.Content
	g.RaycastParams = Types.RaycastParams
	g.OverlapParams = Types.OverlapParams
	g.DateTime = Types.makeDateTime(function()
		return universe:clock()
	end)
	g.Random = Types.makeRandom(function()
		return universe:nextSeed()
	end)
	g.typeof = Types.typeof
	g.game = self.game
	g.Game = self.game
	g.workspace = self:service("Workspace")
	g.Workspace = g.workspace
	g._G = owner.G
	g.shared = owner.shared
	g.print = function(...)
		world:print(scheduler:owner(), "print", ...)
	end
	g.warn = function(...)
		world:print(scheduler:owner(), "warn", ...)
	end
	g.Instance = {
		new = function(className: string, parent: any?)
			return Instance.new(world, className, parent)
		end,
		fromExisting = function(inst: any)
			return inst:Clone()
		end,
	}
	local task = {}
	function task.spawn(f, ...)
		return scheduler:spawn(f, ...)
	end
	function task.defer(f, ...)
		return scheduler:defer(f, ...)
	end
	function task.delay(t, f, ...)
		return scheduler:delay(t, f, ...)
	end
	function task.wait(t)
		return scheduler:wait(t)
	end
	function task.cancel(thread)
		scheduler:cancel(thread)
	end
	function task.synchronize() end
	function task.desynchronize() end
	g.task = task
	g.wait = function(t)
		local waited = scheduler:wait(t or 0.03)
		return waited, universe:clock()
	end
	g.delay = function(t, f)
		scheduler:delay(t, f)
	end
	g.spawn = function(f)
		scheduler:defer(f)
	end
	g.tick = function()
		return universe:clock()
	end
	g.time = function()
		return scheduler.now
	end
	g.elapsedTime = g.time
	local os2 = {}
	function os2.time(t: any?)
		if t then
			return os.time(t)
		end
		return math.floor(universe:clock())
	end
	function os2.clock()
		return scheduler.now
	end
	function os2.date(format: string?, t: number?)
		return os.date(format or "%c", t or math.floor(universe:clock()))
	end
	os2.difftime = os.difftime
	g.os = os2
	g.debug = setmetatable({
		profilebegin = function() end,
		profileend = function() end,
		setmemorycategory = function() end,
		resetmemorycategory = function() end,
	}, { __index = debug })
	g.settings = function()
		return setmetatable({}, { __index = function()
			return setmetatable({}, { __index = function() return 0 end })
		end })
	end
	g.UserSettings = function()
		return setmetatable({ GetService = function() return setmetatable({}, { __index = function() return 0 end }) end }, {})
	end
	g.require = function(target: any)
		return world:require(target)
	end
	owner.globals = g
	return g
end

local function chunkEnv(globals: any, script: any): any
	return setmetatable({ script = script }, { __index = globals })
end

local function compile(self: any, inst: any, owner: any): () -> ...any
	local d = Instance.data(inst)
	local path = d.source
	local source = fs.readFile(path)
	return luau.load(source, {
		debugName = path,
		environment = chunkEnv(self:globals(owner), inst),
		injectGlobals = false,
	})
end

-- require(ModuleScript) with Roblox's rules: one result per client or server, and an error for a module that
-- requires itself in a loop.
function World.require(self: any, target: any): any
	local owner = self.scheduler:owner() or self.owner
	if type(target) == "number" then
		error("require(assetId) is not available in the fake game", 2)
	end
	if not Instance.is(target) or not target:IsA("ModuleScript") then
		error("Attempted to call require with invalid argument(s).", 2)
	end
	local cached = owner.modules[target]
	if cached ~= nil then
		return cached
	end
	local d = Instance.data(target)
	local loading = owner.loading[target]
	if loading then
		-- Another thread is still running this module: Roblox makes this one wait for it. The same thread asking
		-- again means the module requires itself in a loop.
		local me = coroutine.running()
		if loading.threads[me] then
			error(`Requested module was required recursively: {Instance.fullName(target)}`, 2)
		end
		table.insert(loading.waiters, me)
		local ok, value = self.scheduler:park(`require({Instance.fullName(target)})`)
		if not ok then
			error(`Requested module experienced an error while loading: {Instance.fullName(target)}`, 2)
		end
		return value
	end
	if d.json then
		local value = serde.decode("json", fs.readFile(d.json))
		owner.modules[target] = value
		return value
	end
	if not d.source then
		error(`{Instance.fullName(target)} has no source in the fake game`, 2)
	end
	local me = coroutine.running()
	local entry = { threads = { [me] = true }, waiters = {} }
	-- threads already loading a module that requires this one count as "the same thread" for loop detection
	for _, other in owner.loading do
		if other.threads[me] then
			entry.threads = other.threads
		end
	end
	owner.loading[target] = entry
	local ok, result = pcall(function()
		local f = compile(self, target, owner)
		local n, value = (function(...)
			return select("#", ...), ...
		end)(f())
		if n ~= 1 then
			error(`Module code did not return exactly one value: {Instance.fullName(target)}`, 0)
		end
		return value
	end)
	owner.loading[target] = nil
	for _, waiter in entry.waiters do
		self.scheduler:wake(waiter, ok, result)
	end
	if not ok then
		error(`Requested module experienced an error while loading: {Instance.fullName(target)}\n{result}`, 2)
	end
	owner.modules[target] = result
	return result
end

-- Starts a Script or LocalScript as `owner`, in its own thread, like Roblox does.
function World.runScript(self: any, inst: any, owner: any)
	local ok, f = pcall(compile, self, inst, owner)
	if not ok then
		self.scheduler:report(owner, `{Instance.fullName(inst)}: {f}`)
		return
	end
	self.scheduler:spawnAs(owner, f)
end

local function scriptsUnder(root: any, className: string): { any }
	local out = {}
	for _, inst in root:GetDescendants() do
		if Instance.className(inst) == className and inst.Enabled ~= false then
			table.insert(out, inst)
		end
	end
	return out
end
World.scriptsUnder = scriptsUnder

-- Starts every server Script (ServerScriptService and Workspace), then runs until nothing is left to do now.
function World.boot(self: any)
	for _, root in { self:service("ServerScriptService"), self:service("Workspace") } do
		for _, inst in scriptsUnder(root, "Script") do
			self:runScript(inst, self.owner)
		end
	end
	self.scheduler:flush()
	return self
end

-- Errors that happened on this server or its clients.
function World.errors(self: any): { any }
	local out = {}
	for _, e in self.scheduler.errors do
		if e.owner and e.owner.world == self then
			table.insert(out, e)
		end
	end
	return out
end

function World.remotes(self: any): { [string]: any }
	local out = {}
	for _, inst in self.game:GetDescendants() do
		local c = Instance.className(inst)
		if c == "RemoteEvent" or c == "RemoteFunction" or c == "UnreliableRemoteEvent" then
			out[inst.Name] = inst
		end
	end
	return out
end

-- require() a module as this server, by its path: server:module("ReplicatedStorage.Shared.Progression.Shop").
-- Tests use it to read the same tables the server scripts use, or to change one (say, give a product an id).
function World.module(self: any, path: string): any
	local node = self.game
	for part in path:gmatch("[^%.]+") do
		node = if node == self.game then self:service(part) else node:FindFirstChild(part)
		if not node then
			error(`no {path} in the game`, 2)
		end
	end
	local done, ok, value = false, false, nil
	self.scheduler:spawnAs(self.owner, function()
		ok, value = pcall(self.require, self, node)
		done = true
	end)
	self.scheduler:runUntil(function()
		return done
	end, 30, "require " .. path)
	if not ok then
		error(value, 2)
	end
	return value
end

-- Players ----------------------------------------------------------------------------------------------------------

function World.join(self: any, account: any, joinData: any?): any
	local client = Client.new(self, account, joinData)
	table.insert(self.clients, client)
	return client
end

function World.leave(self: any, client: any)
	client:leave()
end

-- Server shuts down: players are removed, BindToClose callbacks run (up to 30 game seconds).
function World.shutdown(self: any)
	for _, client in table.clone(self.clients) do
		client:leave()
	end
	local pending = 0
	for _, f in self.closing do
		pending += 1
		self.scheduler:spawnAs(self.owner, function()
			f()
			pending -= 1
		end)
	end
	local ok = pcall(function()
		self.scheduler:runUntil(function()
			return pending == 0
		end, 30, "BindToClose")
	end)
	if not ok then
		self.scheduler:report(self.owner, "BindToClose callbacks were still running after 30 seconds; Roblox would cut them off here")
	end
	self.running = false
	local i = table.find(self.universe.servers, self)
	if i then
		table.remove(self.universe.servers, i)
	end
	self.universe.finished = self.universe.finished or {}
	table.insert(self.universe.finished, self)
end

return World
