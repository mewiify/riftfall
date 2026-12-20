-- A fake player on one fake server: their Player object, their own copy of every client module (like a real
-- device), and helpers a test uses to act as them: call remotes, buy things, run the screen scripts, tap buttons.
--
--   local alice = server:join(universe:account(1001, "Alice"))
--   local ok, data = alice:invoke("GetProfile")          -- like the client calling InvokeServer
--   alice:fire("Ready")                                  -- like FireServer
--   alice:received("ProfileChanged")                     -- every OnClientEvent this player got, oldest first
--   alice:loadScreens()                                  -- runs the real LocalScripts as Alice
--   alice:leave()

local Instance = require("./Instance")
local Net = require("./Net")
local roblox = require("@lune/roblox")

local Client = {}
Client.__index = Client

local nextLabel = 0

function Client.new(world: any, account: any, joinData: any?): any
	nextLabel += 1
	local self = setmetatable({}, Client)
	-- The client is also the "owner" of every thread that runs on this player's device.
	self.kind = "client"
	self.label = `{account.name} on {world.name}`
	self.world = world
	self.universe = world.universe
	self.scheduler = world.scheduler
	self.modules = {}
	self.loading = {}
	self.G = {}
	self.shared = {}
	self.account = account
	self.connected = true
	self.events = {} -- everything this player sent and got, in order
	self.sent = {} -- [remote name] = { count, bytes }
	self.joinedAt = world.scheduler.now
	joinData = joinData or {}
	self.teleportData = joinData.TeleportData

	local player = Instance.new(world, "Player")
	local d = Instance.data(player)
	d.account = account
	d.client = self
	d.joinData = joinData
	Instance.rawSet(player, "Name", account.name)
	self.player = player
	for _, class in { "Backpack", "StarterGear", "PlayerGui", "PlayerScripts" } do
		local child = Instance.new(world, class)
		Instance.rawSet(child, "Name", class)
		child.Parent = player
	end
	self.gui = player:FindFirstChild("PlayerGui")
	self.playerScripts = player:FindFirstChild("PlayerScripts")
	player.Parent = world:service("Players")
	Instance.fire(world:service("Players"), "PlayerAdded", player)
	world.scheduler:flush()
	return self
end

function Client.__tostring(self: any): string
	return self.label
end

function Client.record(self: any, kind: string, name: string, ...: any)
	table.insert(self.events, { kind = kind, name = name, args = table.pack(...), at = self.scheduler.now })
end

function Client.traffic(self: any, remote: any, args: any)
	local entry = self.sent[remote.Name] or { count = 0, bytes = 0 }
	entry.count += 1
	entry.bytes += Net.size(args)
	self.sent[remote.Name] = entry
end

-- Every message the server sent this player on a RemoteEvent, as packed argument lists, oldest first.
function Client.received(self: any, remoteName: string?): { any }
	local out = {}
	for _, e in self.events do
		if e.kind == "received" and (remoteName == nil or e.name == remoteName) then
			table.insert(out, e.args)
		end
	end
	return out
end

function Client.last(self: any, remoteName: string): any
	local list = self:received(remoteName)
	local e = list[#list]
	return if e then table.unpack(e, 1, e.n) else nil
end

function Client.prompts(self: any): { any }
	local out = {}
	for _, e in self.events do
		if e.kind == "prompt" then
			table.insert(out, { kind = e.args[1], id = e.args[2] })
		end
	end
	return out
end

function Client.kicked(self: any, message: string?)
	self.kickMessage = message or ""
	self:record("kicked", "Kick", message)
	self.scheduler:defer(function()
		self:leave("kicked")
	end)
end

-- The player leaves. Their device's threads stop, like closing the app.
function Client.leave(self: any, reason: string?)
	if not self.connected then
		return
	end
	self.connected = false
	self.leftBecause = reason or "left"
	local world = self.world
	local players = world:service("Players")
	Instance.fire(players, "PlayerRemoving", self.player)
	for thread, owner in self.scheduler.owners do
		if owner == self and thread ~= coroutine.running() then
			self.scheduler:cancel(thread)
		end
	end
	self.player.Parent = nil
	local i = table.find(world.clients, self)
	if i then
		table.remove(world.clients, i)
	end
	self.scheduler:flush()
end

local function findRemote(self: any, name: string): any
	local remote = self.world:remotes()[name]
	if not remote then
		error(`no remote named "{name}" exists on {self.world.name}`, 3)
	end
	return remote
end

-- Runs f as this player's device and keeps the game going until it finishes (default limit 30 game seconds).
-- Returns true and f's results, or false and the error.
function Client.run(self: any, f: (...any) -> ...any, limit: number?): (boolean, ...any)
	local done, result = false, nil
	self.scheduler:spawnAs(self, function()
		result = table.pack(pcall(f))
		done = true
	end)
	local ok, err = pcall(function()
		self.scheduler:runUntil(function()
			return done
		end, limit or 30, `{self.label}: call`)
	end)
	if not ok then
		return false, err
	end
	return table.unpack(result, 1, result.n)
end

-- require() a module as this player's device, by its path in the game: client:require("ReplicatedStorage.Shared.Progression.Config")
function Client.require(self: any, path: string): any
	local node = self.world.game
	for part in path:gmatch("[^%.]+") do
		node = if node == self.world.game then self.world:service(part) else node:FindFirstChild(part)
		if not node then
			error(`no {path} in the game`, 2)
		end
	end
	local ok, value = self:run(function()
		return self.world:require(node)
	end)
	if not ok then
		error(value, 2)
	end
	return value
end

-- RemoteFunction:InvokeServer as this player. Returns true and the server's answer, or false and the error.
function Client.invoke(self: any, remoteName: string, ...: any): (boolean, ...any)
	local remote = findRemote(self, remoteName)
	local args = table.pack(...)
	return self:run(function()
		return remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
end

-- RemoteEvent:FireServer as this player, then lets the server handle it.
function Client.fire(self: any, remoteName: string, ...: any)
	local remote = findRemote(self, remoteName)
	local args = table.pack(...)
	local ok, err = self:run(function()
		remote:FireServer(table.unpack(args, 1, args.n))
	end)
	if not ok then
		error(err, 2)
	end
	self.scheduler:flush()
end

-- A developer product purchase. Roblox calls the server's ProcessReceipt and keeps trying (on every join) until it
-- answers PurchaseGranted. Returns the decision name ("PurchaseGranted", "NotProcessedYet", "no ProcessReceipt",
-- or "error: ...").
function Client.buyProduct(self: any, productId: number): string
	self.universe.purchaseCount = (self.universe.purchaseCount or 0) + 1
	local receipt = {
		PlayerId = self.player.UserId,
		PlaceIdWherePurchased = self.world.placeId,
		PurchaseId = string.format("purchase-%06d", self.universe.purchaseCount),
		ProductId = productId,
		CurrencyType = "Robux",
		CurrencySpent = (self.universe.products[productId] or {}).price or 0,
	}
	table.insert(self.universe.receipts, receipt)
	local market = self.world:service("MarketplaceService")
	Instance.fire(market, "PromptProductPurchaseFinished", receipt.PlayerId, productId, true)
	return self:deliver(receipt)
end

-- Hands a receipt to the server's ProcessReceipt in a server thread; `done(decisionName)` runs when it answers.
function Client.deliverAsync(self: any, receipt: any, done: ((string) -> ())?)
	local market = self.world:service("MarketplaceService")
	local f = Instance.data(market).processReceipt
	if not f then
		if done then
			done("no ProcessReceipt")
		end
		return
	end
	receipt.inFlight = true
	self.scheduler:spawnAs(self.world.owner, function()
		local copy = table.clone(receipt)
		copy.inFlight = nil
		local ok, decision = pcall(f, copy)
		receipt.inFlight = nil
		local name
		if not ok then
			self.scheduler:report(self.world.owner, `ProcessReceipt: {decision}`)
			name = "error: " .. tostring(decision)
		else
			name = if typeof(decision) == "EnumItem" then decision.Name else tostring(decision)
		end
		if name == "PurchaseGranted" then
			local i = table.find(self.universe.receipts, receipt)
			if i then
				table.remove(self.universe.receipts, i)
			end
		end
		if done then
			done(name)
		end
	end)
end

-- Delivers a receipt and waits (up to 30 game seconds) for the server's answer.
function Client.deliver(self: any, receipt: any): string
	local result
	self:deliverAsync(receipt, function(name)
		result = name
	end)
	local finished = pcall(function()
		self.scheduler:runUntil(function()
			return result ~= nil
		end, 30, "ProcessReceipt")
	end)
	return result or "error: ProcessReceipt did not answer within 30 game seconds"
end

-- A game pass purchase: the account owns it from now on, and the server hears about it.
function Client.buyPass(self: any, passId: number)
	self.account.passes[passId] = true
	local market = self.world:service("MarketplaceService")
	Instance.fire(market, "PromptGamePassPurchaseFinished", self.player, passId, true)
	self.scheduler:flush()
end

-- Starts this player's screens: LocalScripts in ReplicatedFirst, then StarterPlayerScripts (copied into
-- PlayerScripts, as Roblox does), and any in StarterGui (copied into PlayerGui).
function Client.loadScreens(self: any)
	local world = self.world
	local run = {}
	for _, inst in world.scriptsUnder(world:service("ReplicatedFirst"), "LocalScript") do
		table.insert(run, inst)
	end
	local starterPlayer = world:service("StarterPlayer")
	local sps = starterPlayer:FindFirstChildOfClass("StarterPlayerScripts")
	if sps then
		for _, child in sps:GetChildren() do
			local copy = child:Clone()
			if copy then
				copy.Parent = self.playerScripts
			end
		end
	end
	for _, child in world:service("StarterGui"):GetChildren() do
		local copy = child:Clone()
		if copy then
			copy.Parent = self.gui
		end
	end
	for _, root in { self.playerScripts, self.gui } do
		for _, inst in world.scriptsUnder(root, "LocalScript") do
			table.insert(run, inst)
		end
	end
	for _, inst in run do
		world:runScript(inst, self)
	end
	self.scheduler:flush()
	return #run
end

local function visible(gui: any): boolean
	local node = gui
	while node and Instance.is(node) do
		local class = Instance.className(node)
		if class == "PlayerGui" then
			return true
		end
		if node:IsA("GuiObject") and node.Visible == false then
			return false
		end
		if node:IsA("LayerCollector") and node.Enabled == false then
			return false
		end
		node = node.Parent
	end
	return false
end
Client.visible = visible

-- Buttons on this player's screen right now. visibleOnly (default true) skips hidden ones.
function Client.buttons(self: any, visibleOnly: boolean?): { any }
	local out = {}
	for _, inst in self.gui:GetDescendants() do
		if inst:IsA("GuiButton") and (visibleOnly == false or visible(inst)) then
			table.insert(out, inst)
		end
	end
	return out
end

-- Finds a button by Name (or by its Text) on this player's screen.
function Client.button(self: any, name: string): any
	for _, b in self:buttons(false) do
		if b.Name == name or (b:IsA("TextButton") and b.Text == name) then
			return b
		end
	end
	return nil
end

-- Taps a button like a mouse click or touch does, then lets the game react.
function Client.tap(self: any, button: any)
	-- A plain table stands in for Roblox's InputObject, with the fields screen code reads.
	local function input(state: string)
		return {
			UserInputType = roblox.Enum.UserInputType.MouseButton1,
			UserInputState = (roblox.Enum.UserInputState :: any)[state],
			Position = roblox.Vector3.new(0, 0, 0),
			Delta = roblox.Vector3.new(0, 0, 0),
		}
	end
	local ok, err = self:run(function()
		Instance.fire(button, "MouseButton1Down", 0, 0)
		Instance.fire(button, "InputBegan", input("Begin"))
		Instance.fire(button, "MouseButton1Up", 0, 0)
		Instance.fire(button, "MouseButton1Click")
		Instance.fire(button, "Activated", input("End"), 1)
		Instance.fire(button, "InputEnded", input("End"))
	end)
	if not ok then
		error(err, 2)
	end
	self.scheduler:flush()
end

return Client
