--!strict
-- The data stores behind friends and guilds, with a memory fallback.
-- Social data lives outside the player's ProfileStore save, because other servers must be able to
-- write to it (a friend request or gift from another server, a guild kick). Every write uses
-- UpdateAsync so two servers never overwrite each other.
-- In Studio with API access off, everything is kept in memory for this server only.

local DataStoreService = game:GetService("DataStoreService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local RunService = game:GetService("RunService")

local Stores = {}

local SOCIAL = "RiftfallSocial_v1" -- one record per player: "S_<userId>"
local GUILDS = "RiftfallGuilds_v1" -- one record per guild: "G_<guildId>"
local NAMES = "RiftfallGuildNames_v1" -- lower-case guild name -> guild id
local PRESENCE = "RiftfallPresence_v1" -- MemoryStore: userId -> { job, place, at }
local CHAT = "RiftfallGuildChat_v1" -- MemoryStore: guildId -> last messages
local INDEX = "RiftfallGuildIndex_v1" -- MemoryStore sorted map: guild list for browsing
local TOPIC = "RiftfallSocial"

local PRESENCE_SECONDS = 150
local CHAT_SECONDS = 30 * 86400
local INDEX_SECONDS = 45 * 86400 -- the longest MemoryStore allows
local PARTY = "RiftfallParty_v1" -- MemoryStore: "P_<partyId>" party, "U_<userId>" party id, "I_<userId>" invites
local PARTY_SECONDS = 3 * 3600 -- parties are for one session; the leader's server keeps them alive

local live = true -- false = memory only
local memory: { [string]: { [string]: any } } = {}
local stores: { [string]: DataStore } = {}

local function mem(name: string): { [string]: any }
	memory[name] = memory[name] or {}
	return memory[name]
end

-- One quick read decides whether real stores work here.
do
	local ok, err = pcall(function()
		DataStoreService:GetDataStore(SOCIAL):GetAsync("probe")
	end)
	if not ok then
		live = false
		if RunService:IsStudio() then
			print("Social: data stores are off in this place, friends and guilds stay in memory", err)
		else
			warn("Social: data stores failed, friends and guilds stay in memory", err)
		end
	end
end

function Stores.live(): boolean
	return live
end

local function store(name: string): DataStore
	if not stores[name] then
		stores[name] = DataStoreService:GetDataStore(name)
	end
	return stores[name]
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

-- Reads a record. Returns nil if it does not exist; errors only when the store fails.
local function get(name: string, key: string): any
	if not live then
		return deepCopy(mem(name)[key])
	end
	return store(name):GetAsync(key)
end

-- Changes a record. `change` gets the current value (or nil) and returns the new one, or nil to
-- leave it alone. It may run more than once, so it must not have side effects.
-- Returns the stored value after the change (nil if the change was cancelled), or errors.
local function update(name: string, key: string, change: (any) -> any): any
	if not live then
		local result = change(deepCopy(mem(name)[key]))
		if result ~= nil then
			mem(name)[key] = deepCopy(result)
		end
		return result
	end
	local result = nil
	store(name):UpdateAsync(key, function(old)
		result = change(old)
		return result
	end)
	return result
end

local function remove(name: string, key: string)
	if not live then
		mem(name)[key] = nil
		return
	end
	store(name):RemoveAsync(key)
end

-- Social records --------------------------------------------------------------------

function Stores.getSocial(userId: number): any
	return get(SOCIAL, "S_" .. userId)
end

function Stores.updateSocial(userId: number, change: (any) -> any): any
	return update(SOCIAL, "S_" .. userId, change)
end

-- Guilds -----------------------------------------------------------------------------

function Stores.getGuild(id: string): any
	return get(GUILDS, "G_" .. id)
end

function Stores.updateGuild(id: string, change: (any) -> any): any
	return update(GUILDS, "G_" .. id, change)
end

function Stores.removeGuild(id: string)
	remove(GUILDS, "G_" .. id)
end

-- Claims a guild name for an id. Returns false if another guild has it.
function Stores.claimName(name: string, id: string): boolean
	local key = string.lower(name)
	local got = update(NAMES, key, function(old)
		if old ~= nil and old ~= id then
			return nil
		end
		return id
	end)
	return got == id
end

function Stores.freeName(name: string)
	remove(NAMES, string.lower(name))
end

function Stores.findName(name: string): string?
	return get(NAMES, string.lower(name))
end

-- MemoryStore: presence, chat, guild index ---------------------------------------------

local presenceMap = if live then MemoryStoreService:GetHashMap(PRESENCE) else nil
local chatMap = if live then MemoryStoreService:GetHashMap(CHAT) else nil
local indexMap = if live then MemoryStoreService:GetSortedMap(INDEX) else nil
local partyMap = if live then MemoryStoreService:GetHashMap(PARTY) else nil

function Stores.setPresence(userId: number, value: any?)
	if not presenceMap then
		mem(PRESENCE)[tostring(userId)] = value
		return
	end
	if value then
		presenceMap:SetAsync(tostring(userId), value, PRESENCE_SECONDS)
	else
		presenceMap:RemoveAsync(tostring(userId))
	end
end

function Stores.getPresence(userId: number): any
	if not presenceMap then
		return mem(PRESENCE)[tostring(userId)]
	end
	return presenceMap:GetAsync(tostring(userId))
end

-- Adds a chat message and keeps the newest `keep`. Returns nothing.
function Stores.addChat(guildId: string, message: any, keep: number)
	local function add(old: any): any
		local list = if type(old) == "table" then old else {}
		table.insert(list, message)
		while #list > keep do
			table.remove(list, 1)
		end
		return list
	end
	if not chatMap then
		mem(CHAT)[guildId] = add(mem(CHAT)[guildId])
		return
	end
	chatMap:UpdateAsync(guildId, add, CHAT_SECONDS)
end

function Stores.getChat(guildId: string): { any }
	if not chatMap then
		return mem(CHAT)[guildId] or {}
	end
	return chatMap:GetAsync(guildId) or {}
end

function Stores.clearChat(guildId: string)
	if not chatMap then
		mem(CHAT)[guildId] = nil
		return
	end
	chatMap:RemoveAsync(guildId)
end

-- The browse list: guilds sorted by XP, each with a small summary.
function Stores.indexGuild(id: string, summary: any?, xp: number)
	if not indexMap then
		mem(INDEX)[id] = if summary then { summary = summary, xp = xp } else nil
		return
	end
	if summary then
		indexMap:SetAsync(id, summary, INDEX_SECONDS, xp)
	else
		indexMap:RemoveAsync(id)
	end
end

function Stores.topGuilds(count: number): { any }
	if not indexMap then
		local list = {}
		for id, entry in mem(INDEX) do
			table.insert(list, { id = id, summary = entry.summary, xp = entry.xp })
		end
		table.sort(list, function(a, b)
			return a.xp > b.xp
		end)
		local result = {}
		for i = 1, math.min(count, #list) do
			table.insert(result, list[i].summary)
		end
		return result
	end
	local result = {}
	for _, item in indexMap:GetRangeAsync(Enum.SortDirection.Descending, count) do
		table.insert(result, item.value)
	end
	return result
end

-- Parties (session only, nothing saved: approved by Earl 2026-12-19) -----------------------------

-- Reads one party entry. kind = "P" (a party by id), "U" (the party id of a user), "I" (a user's invites).
function Stores.getParty(kind: string, id: string): any
	local key = kind .. "_" .. id
	if not partyMap then
		return deepCopy(mem(PARTY)[key])
	end
	return partyMap:GetAsync(key)
end

-- Changes one party entry like `update` (return nil to leave it alone, false to delete it).
function Stores.updateParty(kind: string, id: string, change: (any) -> any): any
	local key = kind .. "_" .. id
	if not partyMap then
		local result = change(deepCopy(mem(PARTY)[key]))
		if result == false then
			mem(PARTY)[key] = nil
			return nil
		elseif result ~= nil then
			mem(PARTY)[key] = deepCopy(result)
		end
		return result
	end
	local result = nil
	local removeIt = false
	partyMap:UpdateAsync(key, function(old)
		result = change(old)
		removeIt = result == false
		if removeIt then
			return nil
		end
		return result
	end, PARTY_SECONDS)
	if removeIt then
		partyMap:RemoveAsync(key)
		return nil
	end
	return result
end

-- Cross-server messages ------------------------------------------------------------------

local handlers: { (any) -> () } = {}
local subscribed = false

function Stores.onMessage(handler: (any) -> ())
	table.insert(handlers, handler)
end

local function deliver(data: any)
	for _, handler in handlers do
		task.spawn(handler, data)
	end
end

-- Sends a message to every server, this one included.
function Stores.broadcast(data: any)
	if subscribed then
		local ok = pcall(function()
			MessagingService:PublishAsync(TOPIC, data)
		end)
		if ok then
			return -- this server hears its own message through the subscription
		end
	end
	deliver(data)
end

if live then
	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(TOPIC, function(message)
				deliver(message.Data)
			end)
		end)
		subscribed = ok
		if not ok then
			warn("Social: could not listen for other servers", err)
		end
	end)
end

return Stores
