-- A Universe is one game with everything shared between its servers: data stores, memory stores, messaging,
-- player accounts, the clock. A test makes one, starts servers in it, and has fake players join them.
--
--   local Universe = require("../lib/Universe")
--   local u = Universe.new({ studio = false })      -- a live game (true = Studio, API access on by default)
--   local server = u:server()                       -- boots every real server script from src/
--   local alice = server:join(u:account(1001, "Alice"))
--   local ok, result = alice:invoke("HubRequest", "summon", 1)
--   u:advance(60)                                   -- 60 game seconds pass (instantly)

local Scheduler = require("./Scheduler")
local World = require("./World")
local Instance = require("./Instance")
require("./Services")
local Stores = require("./Stores")

local Universe = {}
Universe.__index = Universe

-- opts: studio (default false), apiAccess (default true; Studio only), epoch (Unix time at the start; default now),
-- placeId, placeVersion, products ({ [id] = { name, price } }), config (ConfigService values), frames (default true),
-- verbose (print game output), device ("pc" or "phone"), screen (phone only: its size, see SCREEN).
-- An iPhone 16 held sideways. notch = unusable strip at each end, home = the bar at the bottom, topbar = height of
-- Roblox's own buttons, menus = how far they reach from the left.
local SCREEN = { width = 852, height = 393, notch = 59, home = 21, topbar = 58, menus = 104 }
function Universe.new(opts: any?): any
	opts = opts or {}
	require("./Files").preload()
	local self = setmetatable({}, Universe)
	self.scheduler = Scheduler.new()
	self.epoch = opts.epoch or os.time()
	self.studio = opts.studio == true
	self.apiAccess = opts.apiAccess ~= false
	self.placeId = opts.placeId or 133210415075813
	self.gameId = opts.gameId or 9000001
	self.placeVersion = opts.placeVersion or 1 -- new servers start on this; older ones can be made with server({ placeVersion })
	self.creatorId = opts.creatorId or 1
	self.maxPlayers = opts.maxPlayers or 12
	self.device = opts.device or "pc"
	self.screen = if self.device == "phone" then opts.screen or SCREEN else nil
	self.verbose = opts.verbose == true
	self.products = opts.products or {}
	self.config = opts.config or {}
	self.configFails = false
	self.filteredWords = opts.filteredWords or {}
	self.accounts = {}
	self.servers = {}
	self.reserved = {}
	self.receipts = {} -- product purchases Roblox still has to deliver
	self.seed = opts.seed or 12345
	self.jobCount = 0
	self.frameStep = opts.frameStep or 0.1
	self.stores = Stores.new(self)
	self.messaging = Stores.messaging(self)
	if opts.frames ~= false then
		self:startFrames()
	end
	self.scheduler:spawnAs({ kind = "universe", label = "receipts" }, function()
		while true do
			self.scheduler:wait(10)
			self:retryReceipts()
		end
	end)
	return self
end

function Universe.clock(self: any): number
	return self.epoch + self.scheduler.now
end

function Universe.nextSeed(self: any): number
	self.seed = (self.seed * 1103515245 + 12345) % 2 ^ 31
	return self.seed
end

function Universe.newJobId(self: any): string
	self.jobCount += 1
	return string.format("job-%04d-%08x", self.jobCount, self:nextSeed())
end

-- Frame events (Heartbeat, Stepped, RenderStepped...) every frameStep game seconds.
function Universe.startFrames(self: any)
	local owner = { kind = "universe", label = "frames" }
	self.framesOwner = owner
	self.scheduler:spawnAs(owner, function()
		while true do
			local dt = self.scheduler:wait(self.frameStep)
			if self.framesPaused then
				self.framesThread = coroutine.running()
				self.scheduler:park("frames paused")
				dt = self.frameStep
			end
			for _, world in table.clone(self.servers) do
				if world.running then
					local rs = world:service("RunService")
					Instance.fire(rs, "Stepped", self.scheduler.now, dt)
					Instance.fire(rs, "PreRender", dt)
					Instance.fire(rs, "RenderStepped", dt)
					Instance.fire(rs, "PreSimulation", dt)
					Instance.fire(rs, "PostSimulation", dt)
					Instance.fire(rs, "Heartbeat", dt)
				end
			end
		end
	end)
end

-- Game time passes. Frame events keep firing on the way.
function Universe.advance(self: any, seconds: number)
	self.scheduler:advance(seconds)
end

-- A long stretch of game time (hours, days) without frame events, which would take a long time to run.
function Universe.skip(self: any, seconds: number)
	self.framesPaused = true
	self.scheduler:advance(seconds)
	self.framesPaused = false
	if self.framesThread then
		local t = self.framesThread
		self.framesThread = nil
		self.scheduler:wake(t)
	end
	self.scheduler:flush()
end

-- A Roblox account a fake player plays as. opts: passes ({ [passId] = true }), groups ({ [groupId] = rank }),
-- friends ({ userId }), premium, policy (PolicyService values), displayName.
function Universe.account(self: any, userId: number, name: string?, opts: any?): any
	local a = self.accounts[userId]
	if not a then
		a = { userId = userId, name = name or ("Player" .. tostring(userId)), passes = {}, groups = {}, friends = {}, assets = {} }
		self.accounts[userId] = a
	end
	for k, v in opts or {} do
		a[k] = v
	end
	return a
end

-- Starts a server and runs every server script. opts: studio (overrides the universe), name, privateServerId.
function Universe.server(self: any, opts: any?): any
	local world = World.new(self, opts or {})
	table.insert(self.servers, world)
	world:boot()
	return world
end

-- The client a user is on right now (after teleports it is a new client on another server).
function Universe.clientFor(self: any, userId: number): any
	for _, world in self.servers do
		for _, client in world.clients do
			if client.player.UserId == userId and client.connected then
				return client
			end
		end
	end
	return nil
end

-- Stores fail on purpose. rule: { service = "DataStore"|"MemoryStore"|"Messaging", kind = "get"|"set"|"update"|
-- "remove"|"increment"|"sorted"|..., store = name, times = n, message = error text }. All fields optional.
function Universe.failStores(self: any, rule: any)
	table.insert(self.stores.failures, rule or {})
end

function Universe.clearFailures(self: any)
	table.clear(self.stores.failures)
end

function Universe.reserveServer(self: any, placeId: number): (string, string)
	local seed = self:nextSeed()
	local code = string.format("reserved-%08x", seed)
	local privateId = string.format("private-%08x", seed)
	self.reserved[code] = { placeId = placeId, privateServerId = privateId, world = nil }
	return code, privateId
end

local function playerList(players: any): { any }
	if Instance.is(players) then
		return { players }
	end
	return players
end

-- Moves players to another fake server, like TeleportService does. Errors in Studio, as Roblox does.
function Universe.teleport(self: any, from: any, placeId: number, players: any, options: any?): any
	if from.studio then
		error("Teleport failed: teleports are not available in Roblox Studio", 0)
	end
	local list = playerList(players)
	if #list == 0 then
		error("TeleportAsync: no players given", 0)
	end
	local data = options and Instance.data(options).teleportData
	local jobId = options and options.ServerInstanceId or ""
	local code = options and options.ReservedServerAccessCode or ""
	local reserve = options and options.ShouldReserveServer or false
	local vip = options and options.VipServerId or ""
	local target
	local result = { PrivateServerId = "", ReservedServerAccessCode = "" }
	if code ~= "" then
		local r = self.reserved[code]
		if not r then
			error("Teleport failed: invalid reserved server access code", 0)
		end
		if not r.world or not r.world.running then
			r.world = self:server({ privateServerId = r.privateServerId, reservedCode = code, placeId = placeId })
		end
		target = r.world
		result.PrivateServerId, result.ReservedServerAccessCode = r.privateServerId, code
	elseif vip ~= "" then
		for _, w in self.servers do
			if w.privateServerId == vip and w.running then
				target = w
			end
		end
		target = target or self:server({ privateServerId = vip, privateServerOwnerId = from.privateServerOwnerId, placeId = placeId })
	elseif jobId ~= "" then
		for _, w in self.servers do
			if w.jobId == jobId and w.running then
				target = w
			end
		end
		if not target then
			error("Teleport failed: the server " .. jobId .. " is not running (GameEnded)", 0)
		end
	elseif reserve then
		local c = self:reserveServer(placeId)
		local r = self.reserved[c]
		r.world = self:server({ privateServerId = r.privateServerId, reservedCode = c, placeId = placeId })
		target = r.world
		result.PrivateServerId, result.ReservedServerAccessCode = r.privateServerId, c
	else
		for _, w in self.servers do
			if w ~= from and w.running and w.privateServerId == "" and #w.clients + #list <= self.maxPlayers then
				target = w
				break
			end
		end
		target = target or self:server({ placeId = placeId })
	end
	if #target.clients + #list > self.maxPlayers then
		error("Teleport failed: the server is full (GameFull)", 0)
	end
	self.scheduler:wait(1)
	for _, player in list do
		local client = Instance.data(player).client
		if client and client.connected then
			local account = Instance.data(player).account
			client:leave("teleported")
			local moved = target:join(account, { TeleportData = data, SourcePlaceId = from.placeId, SourceGameId = self.gameId })
			client.movedTo = moved
		end
	end
	return setmetatable(result, { __type = "TeleportAsyncResult" })
end

-- Product purchases Roblox hasn't delivered yet are tried again while the buyer is on a server (every 10 game
-- seconds here; Roblox retries on its own schedule, including when they join).
function Universe.retryReceipts(self: any)
	for _, receipt in table.clone(self.receipts) do
		local client = self:clientFor(receipt.PlayerId)
		if client and not receipt.inFlight and client.scheduler.now - client.joinedAt >= 1 then
			client:deliverAsync(receipt)
		end
	end
end

-- Everything that went wrong anywhere: script errors, store and network warnings, members the fake can't do.
function Universe.report(self: any): any
	local out = { errors = {}, warnings = {}, notes = {} }
	for _, e in self.scheduler.errors do
		table.insert(out.errors, `[{World.describe(e.owner)}] {e.message}`)
	end
	local warnings, notes = {}, {}
	local function add(into, map, prefix)
		for text, n in map or {} do
			into[prefix .. text] = (into[prefix .. text] or 0) + n
		end
	end
	local all = table.clone(self.servers)
	for _, w in self.finished or {} do
		table.insert(all, w)
	end
	for _, w in all do
		add(warnings, w.netWarnings, "network: ")
		add(warnings, w.storeWarnings, "stores: ")
		add(notes, w.notes, "")
	end
	for text, n in warnings do
		table.insert(out.warnings, `{text}{if n > 1 then " (x" .. n .. ")" else ""}`)
	end
	for text, n in notes do
		table.insert(out.notes, `{text}{if n > 1 then " (x" .. n .. ")" else ""}`)
	end
	table.sort(out.warnings)
	table.sort(out.notes)
	return out
end

return Universe
