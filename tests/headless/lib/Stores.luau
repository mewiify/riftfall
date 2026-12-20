-- Live-like DataStore, OrderedDataStore, MemoryStore (sorted maps, queues, hash maps) and MessagingService.
-- One copy is shared by every fake server in a Universe, so two servers can race on the same key. Each call
-- yields like the real thing, the per-server request budgets and the 6-second same-key write limit apply,
-- values are checked the way Roblox checks them, and tests can make stores fail on purpose.
--
-- Studio vs live: in Studio with API access off every DataStore call fails with Roblox's 403 error (that is when
-- the game's "memory only" fallbacks kick in); MemoryStore and MessagingService in Studio only reach this one
-- server. Live servers share everything.

local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance = require("./Instance")
local Net = require("./Net")
local Services = require("./Services")

local Stores = {}

local MAX_KEY = 50
local MAX_NAME = 50
local MAX_VALUE = 4194304
local WRITE_COOLDOWN = 6
local MS_MAX_EXPIRY = 3888000
local MS_MAX_VALUE = 32 * 1024
local MS_MAX_KEY = 128

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

local function sizeOf(value: any): number
	local ok, text = pcall(serde.encode, "json", value)
	return if ok then #text else math.huge
end

local function storeWarn(world: any, text: string)
	world.storeWarnings = world.storeWarnings or {}
	world.storeWarnings[text] = (world.storeWarnings[text] or 0) + 1
end

-- Universe-level state ---------------------------------------------------------------------------------------------

function Stores.new(universe: any): any
	return {
		universe = universe,
		data = {}, -- [partition][store/scope] = { [key] = entry }
		ordered = {},
		memory = {}, -- [partition][kind:name] = map
		topics = {}, -- [partition][topic] = { {world, callback} }
		failures = {}, -- active failure rules (see Universe:failStores)
		calls = {}, -- [kind] = count
		latency = 0.1,
	}
end

local function partition(world: any): string
	return if world.studio then "studio" else "live"
end

local function count(stores: any, kind: string)
	stores.calls[kind] = (stores.calls[kind] or 0) + 1
end

-- A failure rule matches this call? Rules: { service = "DataStore"|"MemoryStore"|"Messaging", kind = "get"|"set"|...,
-- store = name, times = n (nil = until removed), message = text }.
local function failing(stores: any, service: string, kind: string, name: string?): string?
	for i, rule in stores.failures do
		if (rule.service == nil or rule.service == service) and (rule.kind == nil or rule.kind == kind) and (rule.store == nil or rule.store == name) then
			if rule.times then
				rule.times -= 1
				if rule.times <= 0 then
					table.remove(stores.failures, i)
				end
			end
			return rule.message or "502: API Services rejected request with error. HTTP 500 (Internal Server Error)"
		end
	end
	return nil
end

-- Request budgets, per server and request type, refilling over time like Roblox's.
local BUDGET = {
	get = { base = 60, perPlayer = 10 },
	set = { base = 60, perPlayer = 10 },
	sorted = { base = 5, perPlayer = 2 },
	remove = { base = 60, perPlayer = 10 },
	list = { base = 5, perPlayer = 2 },
	version = { base = 5, perPlayer = 2 },
}
local KIND_TO_BUDGET = { get = "get", set = "set", update = "set", increment = "set", remove = "remove", sorted = "sorted", listKeys = "list", listVersions = "version", getVersion = "version" }

local function players(world: any): number
	return #world.clients
end

local function budget(world: any, kind: string): any
	world.budgets = world.budgets or {}
	local key = KIND_TO_BUDGET[kind] or "get"
	local b = world.budgets[key]
	local rule = BUDGET[key]
	local perMinute = rule.base + rule.perPlayer * players(world)
	local now = world.scheduler.now
	if not b then
		b = { tokens = perMinute, at = now }
		world.budgets[key] = b
	end
	b.tokens = math.min(perMinute * 3, b.tokens + (now - b.at) * perMinute / 60)
	b.at = now
	b.perMinute = perMinute
	return b
end

local function takeBudget(world: any, kind: string, label: string)
	local b = budget(world, kind)
	if b.tokens >= 1 then
		b.tokens -= 1
		return
	end
	world.queued = (world.queued or 0) + 1
	if world.queued > 30 then
		world.queued -= 1
		error("DataStore request was dropped: the request queue is full (" .. label .. ")", 0)
	end
	storeWarn(world, `DataStore request was added to the queue (out of {kind} budget). If the queue fills, requests are dropped. Seen at: {label}`)
	while b.tokens < 1 do
		world.scheduler:wait(60 / b.perMinute)
		b = budget(world, kind)
	end
	b.tokens -= 1
	world.queued -= 1
end

local function yieldCall(stores: any, world: any)
	world.scheduler:wait(stores.latency)
end

local function checkName(text: any, what: string)
	if type(text) ~= "string" or #text == 0 then
		error(`{what} must be a non-empty string`, 0)
	end
	if #text > MAX_NAME then
		error(`{what} is too long ({#text} characters, the limit is {MAX_NAME})`, 0)
	end
end

-- DataStore ----------------------------------------------------------------------------------------------------------

local KeyInfoMeta = { __type = "DataStoreKeyInfo" }
KeyInfoMeta.__index = KeyInfoMeta
function KeyInfoMeta.GetUserIds(self)
	return table.clone(self._userIds)
end
function KeyInfoMeta.GetMetadata(self)
	return deepCopy(self._metadata)
end
local function keyInfo(entry: any): any
	return setmetatable({
		Version = entry.version,
		CreatedTime = entry.created,
		UpdatedTime = entry.updated,
		_userIds = entry.userIds or {},
		_metadata = entry.metadata or {},
	}, KeyInfoMeta)
end

local StoreMeta = { __type = "DataStore" }
StoreMeta.__index = StoreMeta

local function entries(self: any): { [string]: any }
	local stores = self._stores
	local p = partition(self._world)
	stores.data[p] = stores.data[p] or {}
	local id = self._name .. "/" .. self._scope
	stores.data[p][id] = stores.data[p][id] or {}
	return stores.data[p][id]
end

local function begin(self: any, kind: string, key: string?): any
	local world = self._world
	local stores = self._stores
	local u = stores.universe
	count(stores, kind)
	if world.studio and not u.apiAccess then
		yieldCall(stores, world)
		error("403: Cannot write to DataStore from studio if API access is not enabled.", 0)
	end
	if key ~= nil then
		if type(key) ~= "string" then
			error(`Argument 1 missing or nil (key must be a string, got {typeof(key)})`, 0)
		end
		if #key == 0 or #key > MAX_KEY then
			error(`104: Cannot store key "{key}": keys must be 1 to {MAX_KEY} characters`, 0)
		end
	end
	takeBudget(world, kind, `{self._name}:{kind}({key or ""})`)
	yieldCall(stores, world)
	local problem = failing(stores, "DataStore", kind, self._name)
	if problem then
		error(problem, 0)
	end
	return entries(self)
end

local function writeCooldown(self: any, entry: any, key: string)
	local world = self._world
	if entry and entry.lastWrite and world.scheduler.now - entry.lastWrite < WRITE_COOLDOWN then
		storeWarn(world, `DataStore {self._name}: key "{key}" written again within {WRITE_COOLDOWN} seconds; Roblox queues the write (throttled)`)
		world.scheduler:wait(WRITE_COOLDOWN - (world.scheduler.now - entry.lastWrite))
	end
end

local function validate(self: any, value: any, key: string)
	local problem = Net.storeProblem(value)
	if problem then
		error(`104: Cannot store {problem} in data store {self._name} (key "{key}")`, 0)
	end
	if self._ordered and value ~= nil and (type(value) ~= "number" or value % 1 ~= 0) then
		error(`Cannot store {typeof(value)} in OrderedDataStore {self._name}: only whole numbers are allowed`, 0)
	end
	local size = sizeOf(value)
	if size > MAX_VALUE then
		error(`105: Serialized value of key "{key}" is {size} characters, over the {MAX_VALUE} limit`, 0)
	end
	local u = self._stores.universe
	u.biggestValue = u.biggestValue or {}
	local label = self._name
	if size > (u.biggestValue[label] or 0) then
		u.biggestValue[label] = size
	end
end

local function write(self: any, map: any, key: string, value: any, userIds: any?, metadata: any?)
	local now = math.floor(self._stores.universe:clock() * 1000)
	local entry = map[key]
	if not entry then
		entry = { created = now, versions = {}, version = "" }
		map[key] = entry
	end
	entry.value = deepCopy(value)
	entry.updated = now
	entry.userIds = userIds and table.clone(userIds) or entry.userIds or {}
	entry.metadata = metadata and deepCopy(metadata) or entry.metadata or {}
	entry.deleted = false
	entry.lastWrite = self._world.scheduler.now
	entry.version = string.format("%016d", #entry.versions + 1)
	table.insert(entry.versions, { version = entry.version, value = deepCopy(value), created = now, deleted = false })
	return entry
end

function StoreMeta.GetAsync(self: any, key: string, _options: any?)
	local map = begin(self, "get", key)
	local entry = map[key]
	if not entry or entry.deleted then
		return nil, nil
	end
	return deepCopy(entry.value), keyInfo(entry)
end

function StoreMeta.SetAsync(self: any, key: string, value: any, userIds: any?, options: any?)
	local map = begin(self, "set", key)
	validate(self, value, key)
	writeCooldown(self, map[key], key)
	local metadata = options and Instance.is(options) and Instance.data(options).metadata or nil
	local entry = write(self, map, key, value, userIds, metadata)
	return entry.version
end

function StoreMeta.UpdateAsync(self: any, key: string, transform: (any, any) -> ...any)
	assert(type(transform) == "function", "UpdateAsync needs a transform function")
	local map = begin(self, "update", key)
	-- A throttled request waits its turn first; then read, transform and write happen as one step, so another
	-- server's write can't slip in between (Roblox's UpdateAsync is atomic).
	writeCooldown(self, map[key], key)
	local entry = map[key]
	local current = if entry and not entry.deleted then deepCopy(entry.value) else nil
	local info = if entry and not entry.deleted then keyInfo(entry) else nil
	local ok, newValue, userIds, metadata = pcall(transform, current, info)
	if not ok then
		error(newValue, 0)
	end
	if newValue == nil then
		return nil, nil -- the transform cancelled the write
	end
	validate(self, newValue, key)
	local written = write(self, map, key, newValue, userIds, metadata)
	return deepCopy(written.value), keyInfo(written)
end

function StoreMeta.IncrementAsync(self: any, key: string, delta: number?, userIds: any?, _options: any?)
	local map = begin(self, "increment", key)
	writeCooldown(self, map[key], key)
	local entry = map[key]
	local current = if entry and not entry.deleted then entry.value else 0
	if type(current) ~= "number" then
		error(`IncrementAsync: the value of key "{key}" is not a number`, 0)
	end
	local written = write(self, map, key, current + math.floor(delta or 1), userIds, nil)
	return written.value, keyInfo(written)
end

function StoreMeta.RemoveAsync(self: any, key: string)
	local map = begin(self, "remove", key)
	local entry = map[key]
	if not entry or entry.deleted then
		return nil, nil
	end
	local old = deepCopy(entry.value)
	local info = keyInfo(entry)
	entry.deleted = true
	entry.value = nil
	entry.lastWrite = self._world.scheduler.now
	table.insert(entry.versions, { version = string.format("%016d", #entry.versions + 1), created = math.floor(self._stores.universe:clock() * 1000), deleted = true })
	return old, info
end

function StoreMeta.GetVersionAsync(self: any, key: string, version: string)
	local map = begin(self, "getVersion", key)
	local entry = map[key]
	for _, v in (entry and entry.versions) or {} do
		if v.version == version then
			return deepCopy(v.value), setmetatable({ Version = v.version, CreatedTime = v.created, UpdatedTime = v.created, _userIds = {}, _metadata = {} }, KeyInfoMeta)
		end
	end
	return nil, nil
end

function StoreMeta.ListVersionsAsync(self: any, key: string, sortDirection: any?, minDate: number?, maxDate: number?, pageSize: number?)
	local map = begin(self, "listVersions", key)
	local entry = map[key]
	local list = {}
	for _, v in (entry and entry.versions) or {} do
		if (not minDate or v.created >= minDate) and (not maxDate or v.created <= maxDate) then
			table.insert(list, { Version = v.version, CreatedTime = v.created, IsDeleted = v.deleted })
		end
	end
	if sortDirection and tostring(sortDirection):find("Descending") then
		table.sort(list, function(a, b)
			return a.Version > b.Version
		end)
	end
	return Services.pages(list, pageSize or 50)
end

function StoreMeta.ListKeysAsync(self: any, prefix: string?, pageSize: number?)
	local map = begin(self, "listKeys", nil)
	local list = {}
	for key, entry in map do
		if not entry.deleted and (not prefix or string.sub(key, 1, #prefix) == prefix) then
			table.insert(list, { KeyName = key })
		end
	end
	table.sort(list, function(a, b)
		return a.KeyName < b.KeyName
	end)
	return Services.pages(list, pageSize or 50)
end

function StoreMeta.GetSortedAsync(self: any, ascending: boolean, pageSize: number, minValue: number?, maxValue: number?)
	if not self._ordered then
		error("GetSortedAsync is only on OrderedDataStore", 2)
	end
	if type(pageSize) ~= "number" or pageSize < 1 or pageSize > 100 then
		error("GetSortedAsync: pageSize must be 1 to 100", 0)
	end
	local map = begin(self, "sorted", nil)
	local list = {}
	for key, entry in map do
		if not entry.deleted and (not minValue or entry.value >= minValue) and (not maxValue or entry.value <= maxValue) then
			table.insert(list, { key = key, value = entry.value })
		end
	end
	table.sort(list, function(a, b)
		if a.value == b.value then
			return a.key < b.key
		end
		return if ascending then a.value < b.value else a.value > b.value
	end)
	return Services.pages(list, pageSize)
end

function StoreMeta.__tostring(self: any)
	return self._name
end

-- DataStoreOptions and DataStoreSetOptions just remember what was set on them.
Instance.define("DataStoreOptions", {
	methods = {
		SetExperimentalFeatures = function(self, features)
			Instance.data(self).features = features
		end,
	},
})
Instance.define("DataStoreSetOptions", {
	methods = {
		SetMetadata = function(self, metadata)
			Instance.data(self).metadata = metadata
		end,
		GetMetadata = function(self)
			return Instance.data(self).metadata or {}
		end,
	},
})

local REQUEST_TYPE = {
	GetAsync = "get",
	SetIncrementAsync = "set",
	UpdateAsync = "set",
	GetSortedAsync = "sorted",
	SetIncrementSortedAsync = "set",
	OnUpdate = "get",
	ListAsync = "list",
	GetVersionAsync = "version",
	RemoveVersionAsync = "remove",
}

Instance.define("DataStoreService", {
	methods = {
		GetDataStore = function(self, name, scope, _options)
			checkName(name, "DataStore name")
			if scope ~= nil then
				checkName(scope, "DataStore scope")
			end
			local w = Instance.world(self)
			return setmetatable({ _name = name, _scope = scope or "global", _world = w, _stores = w.universe.stores }, StoreMeta)
		end,
		GetGlobalDataStore = function(self)
			local w = Instance.world(self)
			return setmetatable({ _name = "GlobalDataStore", _scope = "global", _world = w, _stores = w.universe.stores }, StoreMeta)
		end,
		GetOrderedDataStore = function(self, name, scope)
			checkName(name, "OrderedDataStore name")
			local w = Instance.world(self)
			return setmetatable({ _name = name, _scope = (scope or "global") .. "#ordered", _world = w, _stores = w.universe.stores, _ordered = true }, StoreMeta)
		end,
		GetRequestBudgetForRequestType = function(self, requestType)
			local w = Instance.world(self)
			local name = tostring(requestType):match("([%w]+)$") or "GetAsync"
			return math.floor(budget(w, REQUEST_TYPE[name] or "get").tokens)
		end,
	},
})

-- MemoryStore ----------------------------------------------------------------------------------------------------

local function memoryStore(world: any, kind: string, name: string): any
	local stores = world.universe.stores
	local p = if world.studio then "studio:" .. world.jobId else "live"
	stores.memory[p] = stores.memory[p] or {}
	local id = kind .. ":" .. name
	stores.memory[p][id] = stores.memory[p][id] or { items = {}, kind = kind, name = name, queue = {}, nextId = 0 }
	return stores.memory[p][id]
end

local function msBegin(world: any, kind: string, name: string)
	local stores = world.universe.stores
	count(stores, "memory:" .. kind)
	world.scheduler:wait(stores.latency / 2)
	local problem = failing(stores, "MemoryStore", kind, name)
	if problem then
		error(problem, 0)
	end
end

local function msCheck(key: any, value: any, expiration: any)
	if key ~= nil and (type(key) ~= "string" or #key == 0 or #key > MS_MAX_KEY) then
		error(`MemoryStore key must be a string of 1 to {MS_MAX_KEY} characters`, 0)
	end
	if type(expiration) ~= "number" then
		error("MemoryStore expiration is required", 0)
	end
	if expiration <= 0 or expiration > MS_MAX_EXPIRY then
		error(`MemoryStore expiration must be from 1 to {MS_MAX_EXPIRY} seconds (45 days), got {expiration}`, 0)
	end
	local problem = Net.storeProblem(value)
	if problem then
		error("MemoryStore can't hold this value: " .. problem, 0)
	end
	if sizeOf(value) > MS_MAX_VALUE then
		error(`MemoryStore value is over {MS_MAX_VALUE} bytes`, 0)
	end
end

local function alive(world: any, item: any): boolean
	return item ~= nil and item.expires > world.scheduler.now
end

local function sortCompare(a: any, b: any): boolean
	-- Roblox orders by sort key (numbers before strings, none last within... simplified), then by key
	local sa, sb = a.sortKey, b.sortKey
	if sa ~= sb then
		if sa == nil then
			return false
		elseif sb == nil then
			return true
		elseif type(sa) ~= type(sb) then
			return type(sa) == "number"
		end
		return sa < sb
	end
	return a.key < b.key
end

local SortedMeta = { __type = "MemoryStoreSortedMap" }
SortedMeta.__index = SortedMeta

function SortedMeta.GetAsync(self: any, key: string)
	msBegin(self._world, "get", self._name)
	local item = self._map.items[key]
	if not alive(self._world, item) then
		return nil
	end
	return deepCopy(item.value), item.sortKey
end

function SortedMeta.SetAsync(self: any, key: string, value: any, expiration: number, sortKey: any?)
	msCheck(key, value, expiration)
	msBegin(self._world, "set", self._name)
	local isNew = not alive(self._world, self._map.items[key])
	self._map.items[key] = { key = key, value = deepCopy(value), sortKey = sortKey, expires = self._world.scheduler.now + expiration }
	return isNew
end

function SortedMeta.UpdateAsync(self: any, key: string, transform: (any, any) -> (any, any), expiration: number)
	msCheck(key, nil, expiration)
	msBegin(self._world, "update", self._name)
	local item = self._map.items[key]
	local cur, curSort = nil, nil
	if alive(self._world, item) then
		cur, curSort = deepCopy(item.value), item.sortKey
	end
	local newValue, newSort = transform(cur, curSort)
	if newValue == nil then
		return nil
	end
	msCheck(key, newValue, expiration)
	self._map.items[key] = { key = key, value = deepCopy(newValue), sortKey = newSort, expires = self._world.scheduler.now + expiration }
	return deepCopy(newValue), newSort
end

function SortedMeta.RemoveAsync(self: any, key: string)
	msBegin(self._world, "remove", self._name)
	self._map.items[key] = nil
end

function SortedMeta.GetRangeAsync(self: any, direction: any, count: number, lower: any?, upper: any?)
	if type(count) ~= "number" or count < 1 or count > 200 then
		error("GetRangeAsync: count must be 1 to 200", 0)
	end
	msBegin(self._world, "range", self._name)
	local list = {}
	for _, item in self._map.items do
		if alive(self._world, item) then
			table.insert(list, item)
		end
	end
	table.sort(list, sortCompare)
	if tostring(direction):find("Descending") then
		local rev = {}
		for i = #list, 1, -1 do
			table.insert(rev, list[i])
		end
		list = rev
	end
	local function bound(b: any): any
		if b == nil then
			return nil
		end
		if type(b) == "table" then
			return b
		end
		return { key = b }
	end
	local lo, hi = bound(lower), bound(upper)
	local out = {}
	for _, item in list do
		local above = lo == nil or sortCompare({ key = lo.key or "", sortKey = lo.sortKey }, item)
		local below = hi == nil or sortCompare(item, { key = hi.key or "\255", sortKey = hi.sortKey })
		if above and below then
			table.insert(out, { key = item.key, value = deepCopy(item.value), sortKey = item.sortKey })
			if #out >= count then
				break
			end
		end
	end
	return out
end

function SortedMeta.GetSizeAsync(self: any)
	msBegin(self._world, "size", self._name)
	local n = 0
	for _, item in self._map.items do
		if alive(self._world, item) then
			n += 1
		end
	end
	return n
end

local HashMeta = { __type = "MemoryStoreHashMap" }
HashMeta.__index = HashMeta
HashMeta.GetAsync = function(self: any, key: string)
	return (SortedMeta.GetAsync(self, key))
end
HashMeta.SetAsync = function(self: any, key: string, value: any, expiration: number)
	return SortedMeta.SetAsync(self, key, value, expiration)
end
HashMeta.UpdateAsync = function(self: any, key: string, transform: (any) -> any, expiration: number)
	return (SortedMeta.UpdateAsync(self, key, function(v)
		return transform(v)
	end, expiration))
end
HashMeta.RemoveAsync = SortedMeta.RemoveAsync
HashMeta.GetSizeAsync = SortedMeta.GetSizeAsync
HashMeta.ListItemsAsync = function(self: any, count: number)
	msBegin(self._world, "list", self._name)
	local list = {}
	for _, item in self._map.items do
		if alive(self._world, item) then
			table.insert(list, { key = item.key, value = deepCopy(item.value) })
		end
	end
	table.sort(list, function(a, b)
		return a.key < b.key
	end)
	return Services.pages(list, count or 50)
end

local QueueMeta = { __type = "MemoryStoreQueue" }
QueueMeta.__index = QueueMeta
function QueueMeta.AddAsync(self: any, value: any, expiration: number, priority: number?)
	msCheck(nil, value, expiration)
	msBegin(self._world, "add", self._name)
	self._map.nextId += 1
	table.insert(self._map.queue, { id = self._map.nextId, value = deepCopy(value), priority = priority or 0, expires = self._world.scheduler.now + expiration, hiddenUntil = 0 })
	table.sort(self._map.queue, function(a, b)
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		return a.id < b.id
	end)
end
function QueueMeta.ReadAsync(self: any, count: number, allOrNothing: boolean?, waitTimeout: number?)
	msBegin(self._world, "read", self._name)
	local function take()
		local now = self._world.scheduler.now
		local got = {}
		for _, item in self._map.queue do
			if item.expires > now and item.hiddenUntil <= now then
				table.insert(got, item)
				if #got >= count then
					break
				end
			end
		end
		return got
	end
	local deadline = self._world.scheduler.now + (if waitTimeout == nil or waitTimeout < 0 then 30 else waitTimeout)
	local got = take()
	while (#got == 0 or (allOrNothing and #got < count)) and self._world.scheduler.now < deadline do
		self._world.scheduler:wait(1)
		got = take()
	end
	if #got == 0 or (allOrNothing and #got < count) then
		return nil, nil
	end
	self._map.nextId += 1
	local readId = "read" .. self._map.nextId
	local values = {}
	for _, item in got do
		item.hiddenUntil = self._world.scheduler.now + self._invisibility
		item.readId = readId
		table.insert(values, deepCopy(item.value))
	end
	return values, readId
end
function QueueMeta.RemoveAsync(self: any, readId: string)
	msBegin(self._world, "remove", self._name)
	for i = #self._map.queue, 1, -1 do
		if self._map.queue[i].readId == readId then
			table.remove(self._map.queue, i)
		end
	end
end
function QueueMeta.GetSizeAsync(self: any)
	msBegin(self._world, "size", self._name)
	return #self._map.queue
end

Instance.define("MemoryStoreService", {
	methods = {
		GetSortedMap = function(self, name)
			local w = Instance.world(self)
			return setmetatable({ _world = w, _name = name, _map = memoryStore(w, "sorted", name) }, SortedMeta)
		end,
		GetHashMap = function(self, name)
			local w = Instance.world(self)
			return setmetatable({ _world = w, _name = name, _map = memoryStore(w, "hash", name) }, HashMeta)
		end,
		GetQueue = function(self, name, invisibility)
			local w = Instance.world(self)
			return setmetatable({ _world = w, _name = name, _map = memoryStore(w, "queue", name), _invisibility = invisibility or 30 }, QueueMeta)
		end,
		GetUsage = function()
			return 0
		end,
	},
})

-- MessagingService -------------------------------------------------------------------------------------------------

local Messaging = {}
Messaging.__index = Messaging

function Stores.messaging(universe: any): any
	return setmetatable({ universe = universe, subscriptions = {}, published = {} }, Messaging)
end

function Messaging.publish(self: any, world: any, topic: string, message: any)
	if type(topic) ~= "string" or #topic == 0 or #topic > 80 then
		error("MessagingService topic must be 1 to 80 characters", 0)
	end
	local problem = Net.storeProblem(message)
	if problem then
		error("MessagingService can't send this message: " .. problem, 0)
	end
	local size = sizeOf(message)
	if size > 1024 then
		error(`MessagingService message is {size} bytes, the limit is 1 kB`, 0)
	end
	world.scheduler:wait(0.05)
	local fail = failing(self.universe.stores, "Messaging", "publish", topic)
	if fail then
		error(fail, 0)
	end
	table.insert(self.published, { topic = topic, from = world.name, message = deepCopy(message) })
	local sent = self.universe:clock()
	for _, sub in table.clone(self.subscriptions) do
		local reach = sub.topic == topic and sub.world.running and (not world.studio and not sub.world.studio or sub.world == world)
		if reach then
			local data = deepCopy(message)
			self.universe.scheduler:deferAs(sub.world.owner, function()
				world.scheduler:wait(0.2)
				if sub.connected then
					sub.callback({ Data = data, Sent = sent })
				end
			end)
		end
	end
end

local SubMeta = { __type = "RBXScriptConnection" }
SubMeta.__index = SubMeta
function SubMeta.Disconnect(self: any)
	self.connected = false
	self.Connected = false
end

function Messaging.subscribe(self: any, world: any, topic: string, callback: (any) -> ()): any
	world.scheduler:wait(0.05)
	local n = 0
	for _, sub in self.subscriptions do
		if sub.world == world and sub.connected then
			n += 1
		end
	end
	-- Roblox's limit: 20 + 8 per player (create.roblox.com/docs/cloud/guides/usage-messaging).
	if n >= 20 + 8 * #world.clients then
		storeWarn(world, `MessagingService: {n + 1} subscriptions on one server, over the limit of 20 + 8 per player`)
	end
	local sub = setmetatable({ world = world, topic = topic, callback = callback, connected = true, Connected = true }, SubMeta)
	table.insert(self.subscriptions, sub)
	return sub
end

local _ = roblox
return Stores
