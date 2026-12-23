-- How the fake game's services and special classes behave. Anything not listed here falls back to the generic
-- Instance (real member names, default values) and, for methods, a "not faked" note in the report.

local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance = require("./Instance")
local Net = require("./Net")
local Signal = require("./Signal")
local Base64 = require("./Base64")
local Layout = require("./Layout")

local Vector2 = roblox.Vector2
local VIEWPORT = Vector2.new(1280, 720)

local function world(inst: any): any
	return Instance.world(inst)
end

local function owner(inst: any): any
	return world(inst).scheduler:owner()
end

-- Pages objects (GetFriendsAsync, GetSortedAsync, ListKeysAsync...): pages is a list of lists.
local PagesMeta = { __type = "Pages" }
PagesMeta.__index = PagesMeta
function PagesMeta.GetCurrentPage(self: any)
	return self.pages[self.index] or {}
end
function PagesMeta.AdvanceToNextPageAsync(self: any)
	self.index += 1
	self.IsFinished = self.index >= #self.pages
end
local function pages(list: { any }, size: number): any
	local out = {}
	for i = 1, #list, size do
		table.insert(out, table.move(list, i, math.min(i + size - 1, #list), 1, {}))
	end
	if #out == 0 then
		out = { {} }
	end
	return setmetatable({ pages = out, index = 1, IsFinished = #out <= 1 }, PagesMeta)
end
local Services = { pages = pages }

-- DataModel ----------------------------------------------------------------------------------------------------------
Instance.define("DataModel", {
	methods = {
		GetService = function(self, name)
			return world(self):service(name)
		end,
		FindService = function(self, name)
			for _, child in self:GetChildren() do
				if Instance.className(child) == name then
					return child
				end
			end
			return nil
		end,
		BindToClose = function(self, f)
			assert(type(f) == "function", "BindToClose needs a function")
			table.insert(world(self).closing, f)
		end,
		IsLoaded = function()
			return true
		end,
	},
	get = {
		JobId = function(self)
			return world(self).jobId
		end,
		PlaceId = function(self)
			return world(self).placeId
		end,
		GameId = function(self)
			return world(self).gameId
		end,
		PrivateServerId = function(self)
			return world(self).privateServerId
		end,
		PrivateServerOwnerId = function(self)
			return world(self).privateServerOwnerId
		end,
		CreatorId = function(self)
			return world(self).universe.creatorId
		end,
		CreatorType = function()
			return roblox.Enum.CreatorType.Group
		end,
		PlaceVersion = function(self)
			return world(self).placeVersion
		end,
	},
})

-- RunService: frame events fire on the fake clock (see Universe.frameStep).
Instance.define("RunService", {
	methods = {
		IsStudio = function(self)
			return world(self).studio
		end,
		IsServer = function(self)
			local o = owner(self)
			return o == nil or o.kind == "server"
		end,
		IsClient = function(self)
			local o = owner(self)
			return o ~= nil and o.kind == "client"
		end,
		IsRunning = function()
			return true
		end,
		IsRunMode = function()
			return false
		end,
		IsEdit = function()
			return false
		end,
		BindToRenderStep = function(self, name, _priority, f)
			local d = Instance.data(self)
			d.renderSteps = d.renderSteps or {}
			d.renderSteps[name] = Instance.signal(self, "RenderStepped"):Connect(f)
		end,
		UnbindFromRenderStep = function(self, name)
			local d = Instance.data(self)
			local c = d.renderSteps and d.renderSteps[name]
			if c then
				c:Disconnect()
				d.renderSteps[name] = nil
			end
		end,
	},
})

-- Players ------------------------------------------------------------------------------------------------------------
Instance.define("Players", {
	methods = {
		GetPlayers = function(self)
			local out = {}
			for _, child in self:GetChildren() do
				if Instance.className(child) == "Player" then
					table.insert(out, child)
				end
			end
			return out
		end,
		GetPlayerByUserId = function(self, userId)
			for _, child in self:GetChildren() do
				if Instance.className(child) == "Player" and child.UserId == userId then
					return child
				end
			end
			return nil
		end,
		GetPlayerFromCharacter = function()
			return nil
		end,
		GetNameFromUserIdAsync = function(self, userId)
			local account = world(self).universe.accounts[userId]
			if not account then
				error("HTTP 400 (Bad Request)", 2)
			end
			return account.name
		end,
		GetUserIdFromNameAsync = function(self, name)
			for id, account in world(self).universe.accounts do
				if string.lower(account.name) == string.lower(name) then
					return id
				end
			end
			error("Failed to get user id: not found", 2)
		end,
		GetUserThumbnailAsync = function(_, userId)
			return "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId) .. "&w=150&h=150", true
		end,
		GetFriendsAsync = function(self, userId)
			local account = world(self).universe.accounts[userId]
			local list = {}
			for _, id in (account and account.friends) or {} do
				local f = world(self).universe.accounts[id]
				table.insert(list, { Id = id, Username = f and f.name or ("User" .. id), DisplayName = f and f.name or ("User" .. id), IsOnline = false })
			end
			return pages(list, 50)
		end,
		GetHumanoidDescriptionFromUserId = function(self)
			return Instance.new(world(self), "HumanoidDescription")
		end,
	},
	get = {
		LocalPlayer = function(self)
			local o = owner(self)
			return if o and o.kind == "client" then o.player else nil
		end,
		MaxPlayers = function(self)
			return world(self).universe.maxPlayers
		end,
	},
})

local function account(player: any): any
	return Instance.data(player).account
end

Instance.define("Player", {
	methods = {
		Kick = function(self, message)
			local client = Instance.data(self).client
			if client then
				client:kicked(message)
			end
		end,
		GetRankInGroup = function(self, groupId)
			local groups = account(self).groups or {}
			local g = groups[groupId]
			return if type(g) == "table" then g.rank or 0 elseif type(g) == "number" then g else 0
		end,
		GetRoleInGroup = function(self, groupId)
			local groups = account(self).groups or {}
			local g = groups[groupId]
			return if type(g) == "table" then g.role or "Member" elseif g then "Member" else "Guest"
		end,
		IsInGroup = function(self, groupId)
			return (account(self).groups or {})[groupId] ~= nil
		end,
		IsFriendsWith = function(self, userId)
			return table.find(account(self).friends or {}, userId) ~= nil
		end,
		GetJoinData = function(self)
			return Instance.data(self).joinData or {}
		end,
		GetRankInGroupAsync = function(self, groupId)
			return self:GetRankInGroup(groupId)
		end,
		GetRoleInGroupAsync = function(self, groupId)
			return self:GetRoleInGroup(groupId)
		end,
		IsInGroupAsync = function(self, groupId)
			return self:IsInGroup(groupId)
		end,
		IsFriendsWithAsync = function(self, userId)
			return self:IsFriendsWith(userId)
		end,
		GetNetworkPing = function()
			return 0.05
		end,
		LoadCharacter = function() end,
		IsVerified = function()
			return false
		end,
		GetFriendsOnline = function()
			return {}
		end,
		GetMouse = function(self)
			return setmetatable({ X = 0, Y = 0, Hit = roblox.CFrame.new() }, { __type = "Mouse" })
		end,
	},
	get = {
		UserId = function(self)
			return account(self).userId
		end,
		DisplayName = function(self)
			return account(self).displayName or account(self).name
		end,
		AccountAge = function(self)
			return account(self).accountAge or 100
		end,
		MembershipType = function(self)
			return if account(self).premium then roblox.Enum.MembershipType.Premium else roblox.Enum.MembershipType.None
		end,
		LocaleId = function(self)
			return account(self).locale or "en-us"
		end,
		FollowUserId = function()
			return 0
		end,
		Character = function()
			return nil
		end,
	},
})

-- Remotes --------------------------------------------------------------------------------------------------------
local function clientOf(o: any): any
	return if o and o.kind == "client" then o else nil
end

local function remoteData(self: any): any
	local d = Instance.data(self)
	d.pending = d.pending or {}
	d.clientInvoke = d.clientInvoke or {}
	return d
end

Instance.define("RemoteEvent", {
	methods = {
		FireServer = function(self, ...)
			local c = clientOf(owner(self))
			if not c then
				error("FireServer can only be called from the client", 2)
			end
			c:record("sent", self.Name, ...)
			local args = Net.send(world(self), self, "client to server", table.pack(...))
			c:traffic(self, args)
			local sig = Instance.signal(self, "OnServerEvent", true)
			sig:FireFiltered(function(o)
				return o == nil or o.kind == "server"
			end, c.player, table.unpack(args, 1, args.n))
		end,
		FireClient = function(self, player, ...)
			if clientOf(owner(self)) then
				error("FireClient can only be called from the server", 2)
			end
			if not Instance.is(player) or Instance.className(player) ~= "Player" then
				error("FireClient: player argument must be a Player object", 2)
			end
			local client = Instance.data(player).client
			if not client or not client.connected then
				return
			end
			local args = Net.send(world(self), self, "server to client", table.pack(...))
			client:record("received", self.Name, table.unpack(args, 1, args.n))
			Instance.signal(self, "OnClientEvent", true):FireFiltered(function(o)
				return o == client
			end, table.unpack(args, 1, args.n))
		end,
		FireAllClients = function(self, ...)
			if clientOf(owner(self)) then
				error("FireAllClients can only be called from the server", 2)
			end
			local args = table.pack(...)
			for _, client in world(self).clients do
				if client.connected then
					self:FireClient(client.player, table.unpack(args, 1, args.n))
				end
			end
		end,
	},
})
do
	-- same as RemoteEvent, plus the size limit unreliable events have
	local base = (Instance :: any).implMethods("RemoteEvent")
	local m = {}
	for _, name in { "FireServer", "FireClient", "FireAllClients" } do
		m[name] = function(self, ...)
			local size = Net.size(table.pack(...))
			if size > 900 then
				Instance.world(self):note(`UnreliableRemoteEvent {self.Name}: {size} bytes, Roblox drops anything over about 900`)
			end
			return base[name](self, ...)
		end
	end
	Instance.define("UnreliableRemoteEvent", { methods = m })
end

local function runInvoke(self: any, d: any, caller: any, args: any)
	local w = world(self)
	w.scheduler:spawnAs(w.owner, function()
		local results = table.pack(pcall(d.serverInvoke, caller.player, table.unpack(args, 1, args.n)))
		if not results[1] then
			w.scheduler:report(w.owner, `{self.Name} OnServerInvoke: {results[2]}`)
			caller:resolve(d, false, results[2])
			return
		end
		local out = Net.send(w, self, "server to client", table.pack(table.unpack(results, 2, results.n)))
		caller:resolve(d, true, out)
	end)
end

Instance.define("RemoteFunction", {
	methods = {
		InvokeServer = function(self, ...)
			local c = clientOf(owner(self))
			if not c then
				error("InvokeServer can only be called from the client", 2)
			end
			c:record("sent", self.Name, ...)
			local d = remoteData(self)
			local args = Net.send(world(self), self, "client to server", table.pack(...))
			c:traffic(self, args)
			local thread = coroutine.running()
			local call = { thread = thread, player = c.player, resolve = nil :: any }
			function call.resolve(_, _d, ok, value)
				world(self).scheduler:wake(thread, ok, value)
			end
			if d.serverInvoke then
				runInvoke(self, d, call, args)
			else
				table.insert(d.pending, { call = call, args = args })
			end
			local ok, value = world(self).scheduler:park(`{self.Name}:InvokeServer()`)
			if not ok then
				error(value, 2)
			end
			c:record("returned", self.Name, table.unpack(value, 1, value.n))
			return table.unpack(value, 1, value.n)
		end,
		InvokeClient = function(self, player, ...)
			local client = Instance.data(player).client
			local d = remoteData(self)
			local f = client and d.clientInvoke[client]
			if not f then
				error("InvokeClient: the client has no OnClientInvoke", 2)
			end
			local args = Net.send(world(self), self, "server to client", table.pack(...))
			local thread = coroutine.running()
			world(self).scheduler:spawnAs(client, function()
				local results = table.pack(pcall(f, table.unpack(args, 1, args.n)))
				world(self).scheduler:wake(thread, results)
			end)
			local results = world(self).scheduler:park(`{self.Name}:InvokeClient()`)
			if not results[1] then
				error(results[2], 2)
			end
			return table.unpack(results, 2, results.n)
		end,
	},
	set = {
		OnServerInvoke = function(self, f)
			local d = remoteData(self)
			d.serverInvoke = f
			if f then
				local pending = d.pending
				d.pending = {}
				for _, item in pending do
					runInvoke(self, d, item.call, item.args)
				end
			end
		end,
		OnClientInvoke = function(self, f)
			local d = remoteData(self)
			d.clientInvoke[owner(self)] = f
		end,
	},
})

-- Bindables copy their arguments like Roblox does (tables lose metatables), but stay on one side.
Instance.define("BindableEvent", {
	methods = {
		Fire = function(self, ...)
			local args = Net.copy(world(self), self, table.pack(...))
			Instance.signal(self, "Event"):Fire(table.unpack(args, 1, args.n))
		end,
	},
})
Instance.define("BindableFunction", {
	methods = {
		Invoke = function(self, ...)
			local f = Instance.data(self).onInvoke
			if not f then
				error("BindableFunction has no OnInvoke", 2)
			end
			local args = Net.copy(world(self), self, table.pack(...))
			return f(table.unpack(args, 1, args.n))
		end,
	},
	set = {
		OnInvoke = function(self, f)
			Instance.data(self).onInvoke = f
		end,
	},
})

-- HttpService ------------------------------------------------------------------------------------------------------
local guidCount = 0
Instance.define("HttpService", {
	methods = {
		JSONEncode = function(self, value)
			Net.check(world(self), value, "JSONEncode")
			return serde.encode("json", value)
		end,
		JSONDecode = function(_, text)
			local ok, value = pcall(serde.decode, "json", text)
			if not ok then
				error("Can't parse JSON", 2)
			end
			return value
		end,
		GenerateGUID = function(self, wrap)
			guidCount += 1
			local seed = world(self).universe:nextSeed()
			local hex = string.format("%08X-%04X-4%03X-A%03X-%012X", seed % 2 ^ 32, guidCount % 65536, seed % 4096, guidCount % 4096, (seed * 7919 + guidCount) % 2 ^ 48)
			return if wrap == false then hex else "{" .. hex .. "}"
		end,
		UrlEncode = function(_, text)
			return (string.gsub(text, "[^%w%-_%.~]", function(c)
				return string.format("%%%02X", string.byte(c))
			end))
		end,
		RequestAsync = function()
			error("Http requests are not enabled. Enable via game settings", 2)
		end,
		GetAsync = function()
			error("Http requests are not enabled. Enable via game settings", 2)
		end,
		PostAsync = function()
			error("Http requests are not enabled. Enable via game settings", 2)
		end,
	},
})

-- Teleports go through the Universe, which moves the player to the other fake server.
Instance.define("TeleportOptions", {
	methods = {
		SetTeleportData = function(self, data)
			Instance.data(self).teleportData = data
		end,
		GetTeleportData = function(self)
			return Instance.data(self).teleportData
		end,
	},
})
Instance.define("TeleportService", {
	methods = {
		TeleportAsync = function(self, placeId, players, options)
			return world(self).universe:teleport(world(self), placeId, players, options)
		end,
		ReserveServer = function(self, placeId)
			return world(self).universe:reserveServer(placeId)
		end,
		Teleport = function(self, placeId, player, data)
			local options = Instance.new(world(self), "TeleportOptions")
			options:SetTeleportData(data)
			return world(self).universe:teleport(world(self), placeId, { player }, options)
		end,
		TeleportToPlaceInstance = function(self, placeId, jobId, player, _spawn, data)
			local options = Instance.new(world(self), "TeleportOptions")
			Instance.rawSet(options, "ServerInstanceId", jobId)
			options:SetTeleportData(data)
			return world(self).universe:teleport(world(self), placeId, { player }, options)
		end,
		TeleportToPrivateServer = function(self, placeId, code, players, _spawn, data)
			local options = Instance.new(world(self), "TeleportOptions")
			Instance.rawSet(options, "ReservedServerAccessCode", code)
			options:SetTeleportData(data)
			return world(self).universe:teleport(world(self), placeId, players, options)
		end,
		GetLocalPlayerTeleportData = function(self)
			local o = owner(self)
			return o and o.kind == "client" and o.teleportData or nil
		end,
	},
})

-- MessagingService: messages reach every fake server that subscribed to the topic, a moment later.
Instance.define("MessagingService", {
	methods = {
		PublishAsync = function(self, topic, message)
			world(self).universe.messaging:publish(world(self), topic, message)
		end,
		SubscribeAsync = function(self, topic, callback)
			return world(self).universe.messaging:subscribe(world(self), topic, callback)
		end,
	},
})

-- MarketplaceService: purchases are made by test players (client:buyProduct / client:buyPass).
Instance.define("MarketplaceService", {
	methods = {
		UserOwnsGamePassAsync = function(self, userId, passId)
			local a = world(self).universe.accounts[userId]
			return a ~= nil and a.passes ~= nil and a.passes[passId] == true
		end,
		PlayerOwnsAsset = function(self, player, assetId)
			local a = account(player)
			return a.assets ~= nil and a.assets[assetId] == true
		end,
		PromptProductPurchase = function(self, player, productId)
			local client = Instance.data(player).client
			if client then
				client:record("prompt", "product", productId)
			end
		end,
		PromptGamePassPurchase = function(self, player, passId)
			local client = Instance.data(player).client
			if client then
				client:record("prompt", "pass", passId)
			end
		end,
		PromptPurchase = function(self, player, assetId)
			local client = Instance.data(player).client
			if client then
				client:record("prompt", "asset", assetId)
			end
		end,
		GetProductInfo = function(self, id, infoType)
			local products = world(self).universe.products
			local info = products[id]
			return {
				Name = info and info.name or ("Product " .. tostring(id)),
				PriceInRobux = info and info.price or 0,
				ProductId = id,
				IsForSale = true,
				Description = "",
				IconImageAssetId = 0,
			}
		end,
		GetDeveloperProductsAsync = function(self)
			local list = {}
			for id, info in world(self).universe.products do
				table.insert(list, { ProductId = id, DeveloperProductId = id, Name = info.name, PriceInRobux = info.price })
			end
			return pages(list, 50)
		end,
	},
	set = {
		ProcessReceipt = function(self, f)
			Instance.data(self).processReceipt = f
		end,
	},
	get = {
		ProcessReceipt = function(self)
			return Instance.data(self).processReceipt
		end,
	},
})

Instance.define("PolicyService", {
	methods = {
		GetPolicyInfoForPlayerAsync = function(_, player)
			local p = account(player).policy or {}
			return {
				ArePaidRandomItemsRestricted = p.ArePaidRandomItemsRestricted or false,
				IsPaidItemTradingAllowed = if p.IsPaidItemTradingAllowed ~= nil then p.IsPaidItemTradingAllowed else true,
				IsSubjectToChinaPolicies = p.IsSubjectToChinaPolicies or false,
				AllowedExternalLinkReferences = p.AllowedExternalLinkReferences or {},
				AreAdsAllowed = if p.AreAdsAllowed ~= nil then p.AreAdsAllowed else true,
				IsEligibleToPurchaseSubscription = true,
			}
		end,
	},
})

-- ConfigService: live config values the test sets with universe.config.
local ConfigMeta = { __type = "ConfigSnapshot" }
ConfigMeta.__index = ConfigMeta
function ConfigMeta.GetValue(self, key)
	return self.values[key]
end
function ConfigMeta.Refresh(self) end
Instance.define("ConfigService", {
	methods = {
		GetConfigAsync = function(self)
			local u = world(self).universe
			if u.configFails then
				error("ConfigService: request failed", 2)
			end
			local snapshot = setmetatable({ values = table.clone(u.config), UpdateAvailable = Signal.new(u.scheduler, "UpdateAvailable") }, ConfigMeta)
			return snapshot
		end,
	},
})

Instance.define("UserService", {
	methods = {
		GetUserInfosByUserIdsAsync = function(self, ids)
			local out = {}
			for _, id in ids do
				local a = world(self).universe.accounts[id]
				if a then
					table.insert(out, { Id = id, Username = a.name, DisplayName = a.displayName or a.name, HasVerifiedBadge = false })
				end
			end
			return out
		end,
	},
})

-- TextService: filtering passes text through unless the universe lists a word to hide.
local FilterMeta = { __type = "TextFilterResult" }
FilterMeta.__index = FilterMeta
function FilterMeta.GetNonChatStringForBroadcastAsync(self)
	return self.text
end
FilterMeta.GetNonChatStringForUserAsync = FilterMeta.GetNonChatStringForBroadcastAsync
FilterMeta.GetChatForUserAsync = FilterMeta.GetNonChatStringForBroadcastAsync
Instance.define("TextService", {
	methods = {
		FilterStringAsync = function(self, text, _userId, _context)
			local out = text
			for _, word in world(self).universe.filteredWords do
				out = string.gsub(out, word, string.rep("#", #word))
			end
			return setmetatable({ text = out }, FilterMeta)
		end,
		GetTextSize = function(_, text, size, _font, frame)
			local w = #tostring(text) * size * 0.5
			local lines = 1
			if frame and frame.X > 0 and w > frame.X then
				lines = math.ceil(w / frame.X)
				w = frame.X
			end
			return Vector2.new(w, size * lines)
		end,
		GetTextBoundsAsync = function(_, params)
			return Vector2.new(#tostring(params.Text or "") * (params.Size or 14) * 0.5, params.Size or 14)
		end,
	},
})

-- Client-side services --------------------------------------------------------------------------------------------

-- Tweens jump to their goal when they finish on the fake clock.
Instance.define("TweenService", {
	methods = {
		Create = function(self, inst, info, goals)
			if not Instance.is(inst) then
				error("TweenService:Create: argument 1 must be an Instance", 2)
			end
			for key in goals do
				local _ = inst[key] -- errors like Roblox when the property doesn't exist
			end
			local tween = Instance.new(world(self), "Tween")
			local d = Instance.data(tween)
			d.target, d.info, d.goals = inst, info, goals
			Instance.rawSet(tween, "PlaybackState", roblox.Enum.PlaybackState.Begin)
			return tween
		end,
		GetValue = function(_, alpha)
			return alpha
		end,
		SmoothDamp = function(_, current, target)
			return target, current * 0
		end,
	},
})

Instance.define("Tween", {
	methods = {
		Play = function(self)
			local d = Instance.data(self)
			local w = world(self)
			local info = d.info or { Time = 1, RepeatCount = 0, Reverses = false, DelayTime = 0 }
			d.playing = (d.playing or 0) + 1
			local token = d.playing
			Instance.rawSet(self, "PlaybackState", roblox.Enum.PlaybackState.Playing)
			local function finish()
				for key, value in d.goals do
					if not Instance.state[d.target].destroyed then
						d.target[key] = value
					end
				end
			end
			if info.RepeatCount < 0 then
				finish() -- loops forever: show the goal now, never complete
				return
			end
			local total = (info.DelayTime or 0) + (info.Time or 0) * (info.RepeatCount + 1) * (if info.Reverses then 2 else 1)
			w.scheduler:delay(total, function()
				if d.playing ~= token then
					return
				end
				if not info.Reverses then
					finish()
				end
				Instance.rawSet(self, "PlaybackState", roblox.Enum.PlaybackState.Completed)
				Instance.fire(self, "Completed", roblox.Enum.PlaybackState.Completed)
			end)
		end,
		Cancel = function(self)
			local d = Instance.data(self)
			d.playing = (d.playing or 0) + 1
			Instance.rawSet(self, "PlaybackState", roblox.Enum.PlaybackState.Cancelled)
			Instance.fire(self, "Completed", roblox.Enum.PlaybackState.Cancelled)
		end,
		Pause = function(self)
			local d = Instance.data(self)
			d.playing = (d.playing or 0) + 1
			Instance.rawSet(self, "PlaybackState", roblox.Enum.PlaybackState.Paused)
		end,
	},
})

Instance.define("Debris", {
	methods = {
		AddItem = function(self, item, lifetime)
			world(self).scheduler:delay(lifetime or 10, function()
				if Instance.is(item) then
					item:Destroy()
				end
			end)
		end,
	},
})

Instance.define("GuiService", {
	methods = {
		GetGuiInset = function()
			return Vector2.new(0, 58), Vector2.new(0, 0)
		end,
	},
	get = {
		TopbarInset = function(self)
			local screen = world(self).universe.screen
			if screen then
				return roblox.Rect.new(screen.menus, 0, screen.width - 2 * screen.notch, screen.topbar)
			end
			return roblox.Rect.new(0, 0, 1280, 58)
		end,
		MenuIsOpen = function()
			return false
		end,
	},
})

Instance.define("UserInputService", {
	methods = {
		GetMouseLocation = function()
			return Vector2.new(640, 360)
		end,
		IsMouseButtonPressed = function()
			return false
		end,
		IsKeyDown = function()
			return false
		end,
		GetKeysPressed = function()
			return {}
		end,
		GetMouseButtonsPressed = function()
			return {}
		end,
		GetLastInputType = function()
			return roblox.Enum.UserInputType.MouseButton1
		end,
		GetFocusedTextBox = function()
			return nil
		end,
	},
	get = {
		TouchEnabled = function(self)
			return world(self).universe.device == "phone"
		end,
		KeyboardEnabled = function(self)
			return world(self).universe.device ~= "phone"
		end,
		MouseEnabled = function(self)
			return world(self).universe.device ~= "phone"
		end,
		GamepadEnabled = function()
			return false
		end,
	},
})

Instance.define("ContentProvider", {
	methods = {
		PreloadAsync = function(_, list, callback)
			if callback then
				for _, item in list do
					callback(if type(item) == "string" then item else "", roblox.Enum.AssetFetchStatus.Success)
				end
			end
		end,
	},
})

Instance.define("CollectionService", {
	methods = {
		GetTagged = function(self, tag)
			local out = {}
			for _, inst in world(self).game:GetDescendants() do
				if inst:HasTag(tag) then
					table.insert(out, inst)
				end
			end
			return out
		end,
		AddTag = function(_, inst, tag)
			inst:AddTag(tag)
		end,
		RemoveTag = function(_, inst, tag)
			inst:RemoveTag(tag)
		end,
		HasTag = function(_, inst, tag)
			return inst:HasTag(tag)
		end,
		GetInstanceAddedSignal = function(self, tag)
			return Instance.signal(self, "Added:" .. tag)
		end,
		GetInstanceRemovedSignal = function(self, tag)
			return Instance.signal(self, "Removed:" .. tag)
		end,
	},
})

-- EditableImage stand-in: remembers its size and takes pixel writes.
local EditableMeta = { __type = "EditableImage" }
EditableMeta.__index = function(self, key)
	if key == "Size" then
		return rawget(self, "_size")
	end
	return function(img, ...)
		if key == "ReadPixelsBuffer" then
			local _, size = ...
			return buffer.create(math.max(0, size.X * size.Y * 4))
		end
		return nil
	end
end
Instance.define("AssetService", {
	methods = {
		CreateEditableImage = function(_, options)
			local size = options and options.Size or Vector2.new(512, 512)
			return setmetatable({ _size = size }, EditableMeta)
		end,
		CreateEditableMesh = function()
			return setmetatable({}, EditableMeta)
		end,
	},
})

local function algorithm(alg: any): string
	local name = tostring(alg)
	return if string.find(name, "Zstd") then "zstd" elseif string.find(name, "Deflate") then "zlib" elseif string.find(name, "Lz4") then "lz4" else "zstd"
end
Instance.define("EncodingService", {
	methods = {
		DecompressBuffer = function(_, buf, alg)
			return buffer.fromstring(serde.decompress(algorithm(alg) :: any, buffer.tostring(buf)))
		end,
		CompressBuffer = function(_, buf, alg)
			return buffer.fromstring(serde.compress(algorithm(alg) :: any, buffer.tostring(buf)))
		end,
		Base64Encode = function(_, buf)
			return buffer.fromstring(Base64.encode(buffer.tostring(buf)))
		end,
		Base64Decode = function(_, buf)
			return buffer.fromstring(Base64.decode(buffer.tostring(buf)))
		end,
	},
})

Instance.define("Sound", {
	methods = {
		Play = function(self)
			Instance.rawSet(self, "Playing", true)
			Instance.fire(self, "Played", self.SoundId)
		end,
		Stop = function(self)
			Instance.rawSet(self, "Playing", false)
			Instance.fire(self, "Stopped", self.SoundId)
		end,
		Pause = function(self)
			Instance.rawSet(self, "Playing", false)
		end,
		Resume = function(self)
			Instance.rawSet(self, "Playing", true)
		end,
	},
	get = {
		IsPlaying = function(self)
			return Instance.state[self].props.Playing == true
		end,
		IsLoaded = function()
			return true
		end,
		TimeLength = function()
			return 1
		end,
	},
})

-- GUI sizes: worked out from Size and the parent's size, on a 1280x720 screen.
-- On a universe with device = "phone" the real layout rules are used instead (Layout.luau).
local function absSize(inst: any): any
	if world(inst).universe.screen then
		return Layout.size(inst)
	end
	local parent = Instance.state[inst].parent
	local ps = VIEWPORT
	if parent and parent:IsA("GuiObject") then
		ps = absSize(parent)
	end
	local size = inst.Size
	return Vector2.new(ps.X * size.X.Scale + size.X.Offset, ps.Y * size.Y.Scale + size.Y.Offset)
end
local function absPos(inst: any): any
	if world(inst).universe.screen then
		return Layout.position(inst)
	end
	local parent = Instance.state[inst].parent
	local pp, ps = Vector2.zero, VIEWPORT
	if parent and parent:IsA("GuiObject") then
		pp, ps = absPos(parent), absSize(parent)
	end
	local pos, size, anchor = inst.Position, absSize(inst), inst.AnchorPoint
	return Vector2.new(
		pp.X + ps.X * pos.X.Scale + pos.X.Offset - size.X * anchor.X,
		pp.Y + ps.Y * pos.Y.Scale + pos.Y.Offset - size.Y * anchor.Y
	)
end
Instance.define("GuiObject", {
	get = {
		AbsoluteSize = absSize,
		AbsolutePosition = absPos,
		GuiState = function()
			return roblox.Enum.GuiState.Idle
		end,
	},
})
Instance.define("LayerCollector", {
	get = {
		AbsoluteSize = function(self)
			return if world(self).universe.screen then Layout.size(self) else VIEWPORT
		end,
		AbsolutePosition = function(self)
			return if world(self).universe.screen then Layout.position(self) else Vector2.zero
		end,
	},
})
for _, c in { "TextLabel", "TextButton", "TextBox" } do
	Instance.define(c, {
		get = {
			TextBounds = function(self)
				return Vector2.new(#self.Text * self.TextSize * 0.5, self.TextSize)
			end,
			TextFits = function()
				return true
			end,
			ContentText = function(self)
				return (string.gsub(self.Text, "<[^>]->", ""))
			end,
		},
	})
end
Instance.define("UIListLayout", {
	get = {
		AbsoluteContentSize = function(self)
			local parent = Instance.state[self].parent
			local total = 0
			if parent then
				for _, child in parent:GetChildren() do
					if child:IsA("GuiObject") then
						local s = absSize(child)
						total += if self.FillDirection == roblox.Enum.FillDirection.Horizontal then s.X else s.Y
					end
				end
			end
			return if self.FillDirection == roblox.Enum.FillDirection.Horizontal then Vector2.new(total, 0) else Vector2.new(0, total)
		end,
	},
})
Instance.define("UIGridLayout", {
	get = {
		AbsoluteContentSize = function()
			return Vector2.new(0, 0)
		end,
	},
})
Instance.define("ScrollingFrame", {
	get = {
		AbsoluteCanvasSize = absSize,
		AbsoluteWindowSize = absSize,
	},
})
Instance.define("Camera", {
	get = {
		ViewportSize = function(self)
			return if world(self).universe.screen then Layout.viewport(self) else VIEWPORT
		end,
	},
	methods = {
		WorldToViewportPoint = function()
			return roblox.Vector3.zero, true
		end,
		ViewportPointToRay = function()
			return roblox.Ray.new(roblox.Vector3.zero, roblox.Vector3.new(0, 0, -1))
		end,
	},
})
Instance.define("Workspace", {
	methods = {
		GetServerTimeNow = function(self)
			return world(self).universe:clock()
		end,
	},
})

-- Scripts are on unless someone turns them off (Lune's default for Enabled is false).
Instance.define("BaseScript", {
	init = function(self)
		Instance.rawSet(self, "Enabled", true)
	end,
})

-- GUI buttons: the screen check "taps" them with client:tap(button).
Instance.define("GuiButton", {})

return Services
