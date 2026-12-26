--!strict
-- The server side of the shop (Shop.luau): gem packs, the Rift Pass, cosmetics and the free track.
-- The client asks; the server checks everything. Robux purchases are paid out only through Roblox's
-- receipt callback, never because a client says so.
--
-- Studio test mode: products that are not set up on Roblox yet (id 0) can be "bought" in Studio only,
-- for free, so the whole flow can be tested without real Robux.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerData = require(script.Parent.Parent:WaitForChild("PlayerData"))
local RateLimit = require(script.Parent.Parent:WaitForChild("RateLimit"))
local Analytics = require(script.Parent.Parent:WaitForChild("Analytics"))
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Shop"))

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local shopRequest = Instance.new("RemoteFunction")
shopRequest.Name = "ShopRequest"
shopRequest.Parent = remotes

local allow = RateLimit.new(20, 1)

-- Save entry -------------------------------------------------------------------------

local function save(data: any): any
	if typeof(data.shop) ~= "table" then
		data.shop = Shop.newSave()
	end
	local s = data.shop
	for key, value in Shop.newSave() do
		if s[key] == nil then
			s[key] = value
		end
	end
	if s.trackStartXp < 0 then
		s.trackStartXp = data.xp -- the track counts XP earned from the first shop visit on
	end
	-- Studio test purchases write to the real save when Studio has API access on the published place. In the
	-- live game, take back the Rift Pass, Gold Booster and cosmetics that only a Studio test gave.
	if typeof(s.studioTest) == "table" and not RunService:IsStudio() then
		for id in s.studioTest do
			if id == Shop.Pass.id then
				s.pass = false
			elseif id == Shop.GoldBooster.id then
				s.goldPass = false
			elseif typeof(s.owned) == "table" then
				s.owned[id] = nil
			end
		end
		s.studioTest = nil
	end
	return s
end

-- Marks an item as given by a Studio test purchase (see save above). A real purchase later clears the mark.
local function markTest(s: any, id: string)
	s.studioTest = if typeof(s.studioTest) == "table" then s.studioTest else {}
	s.studioTest[id] = true
end

-- Who may buy what -------------------------------------------------------------------

local restricted: { [Player]: boolean } = {}
local function gemsRestricted(player: Player): boolean
	if restricted[player] == nil then
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		-- If Roblox can't answer, play safe and hide gem packs.
		restricted[player] = not ok or (info :: any).ArePaidRandomItemsRestricted == true
	end
	return restricted[player]
end

-- Asks Roblox whether the player owns a game pass and remembers a yes for this visit. Also returns false as the
-- second value when Roblox could not answer.
local function askRoblox(player: Player, passId: number, known: { [Player]: boolean }): (boolean, boolean)
	if known[player] then
		return true, true
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
	end)
	if ok and owns == true and player.Parent then
		known[player] = true
	end
	return ok and owns == true, ok
end

local realPass: { [Player]: boolean } = {}
local function ownsRealPass(player: Player): boolean
	return Shop.Pass.gamePassId ~= 0 and (askRoblox(player, Shop.Pass.gamePassId, realPass))
end

local realGold: { [Player]: boolean } = {}
local function ownsGoldBooster(player: Player, s: any): boolean
	if s.goldPass == true and RunService:IsStudio() then
		return true -- Studio test only (the live game asks Roblox about the game pass)
	end
	return Shop.GoldBooster.gamePassId ~= 0 and (askRoblox(player, Shop.GoldBooster.gamePassId, realGold))
end

local function hasPass(player: Player, s: any): boolean
	return s.pass == true or ownsRealPass(player)
end

-- One look per slot: one frame, one name color, one color per effect, one outfit per hero.
local function slotOf(c: Shop.Cosmetic): string
	return if c.kind == "effect" then "effect" .. (c.effect or "") elseif c.kind == "outfit" then "outfit" .. (c.hero or "") else c.kind
end

-- The battle screen and later the cards read these to draw the pass perks and equipped looks,
-- for example Equipped_frame = "frameEmber" or Equipped_effectBurn = "burnBlue".
local function publish(player: Player, s: any)
	player:SetAttribute("RiftPass", hasPass(player, s))
	player:SetAttribute("GoldBooster", ownsGoldBooster(player, s)) -- GoldBoost.luau reads these three
	player:SetAttribute("GoldBoostUntil", s.goldBoostUntil or 0)
	for name in player:GetAttributes() do
		if string.sub(name, 1, 9) == "Equipped_" and not s.equipped[string.sub(name, 10)] then
			player:SetAttribute(name, nil)
		end
	end
	for slot, id in s.equipped do
		player:SetAttribute("Equipped_" .. slot, id)
	end
end

local function owns(player: Player, s: any, id: string): boolean
	if s.owned[id] then
		return true
	end
	local c = Shop.cosmetic(id)
	if c and c.source == "pass" then
		return hasPass(player, s)
	end
	return false
end

-- What the client sees ---------------------------------------------------------------

local function view(player: Player, data: any): { [string]: any }
	local s = save(data)
	local points = math.max(0, data.xp - s.trackStartXp)
	local cosmetics = {}
	for _, c in Shop.Cosmetics do
		cosmetics[c.id] = { owned = owns(player, s, c.id), equipped = s.equipped[slotOf(c)] == c.id }
	end
	return {
		gems = data.gems,
		gemsRestricted = gemsRestricted(player),
		pass = hasPass(player, s),
		goldBooster = ownsGoldBooster(player, s),
		goldBoostUntil = s.goldBoostUntil or 0,
		now = os.time(),
		cosmetics = cosmetics,
		trackPoints = points,
		trackTier = Shop.tierFor(points),
		trackClaimed = s.trackClaimed,
		studio = RunService:IsStudio(),
	}
end

-- Paying out -------------------------------------------------------------------------

local function grantPack(data: any, pack: Shop.Pack)
	data.gems += pack.gems
end

-- A 24-hour gold boost. Buying another while one runs adds 24 more hours.
local function grantTimedBoost(player: Player, s: any)
	s.goldBoostUntil = math.max(s.goldBoostUntil or 0, os.time()) + Shop.GoldBoost24h.hours * 3600
	publish(player, s)
end

local function grantPass(player: Player, s: any)
	if typeof(s.studioTest) == "table" then
		s.studioTest[Shop.Pass.id] = nil -- bought for real now: keep it
	end
	s.pass = true
	realPass[player] = true
	publish(player, s)
end

-- Roblox calls this for every Developer Product purchase, possibly more than once.
MarketplaceService.ProcessReceipt = function(receipt: any)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	-- Roblox sends an unfinished purchase again as the player joins, often before their save has loaded.
	local data = player and PlayerData.wait(player, 30)
	if not player or not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox tries again on their next visit
	end
	local s = save(data)
	local packs, looks = {}, {}
	for _, pack in Shop.Packs do
		if pack.productId ~= 0 and pack.productId == receipt.ProductId then
			table.insert(packs, pack)
		end
	end
	for _, c in Shop.Cosmetics do
		if c.productId and c.productId ~= 0 and c.productId == receipt.ProductId then
			table.insert(looks, c.id)
		end
	end
	local boost = Shop.GoldBoost24h.productId ~= 0 and Shop.GoldBoost24h.productId == receipt.ProductId
	if #packs == 0 and #looks == 0 and not boost then
		warn("Shop: unknown product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if Shop.markPaid(s, receipt.PurchaseId) then
		for _, pack in packs do
			grantPack(data, pack)
			Analytics:earned(player, data, "gems", pack.gems, "IAP", pack.id)
		end
		for _, id in looks do
			s.owned[id] = true
			if typeof(s.studioTest) == "table" then
				s.studioTest[id] = nil -- bought for real: keep it
			end
		end
		if boost then
			grantTimedBoost(player, s)
		end
	end
	-- Tell Roblox only once the payout is saved. If the save fails, Roblox asks again and markPaid stops a second payout.
	local saved = PlayerData.saveNow(player, function(last: any)
		return typeof(last.shop) == "table" and table.find(last.shop.receipts, receipt.PurchaseId) ~= nil
	end)
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Asks Roblox about a pass until it gets the answer it is waiting for, then turns the perks on. Waits longer after
-- each try. `untilOwned` (just bought): keep asking on a no too, because Roblox can answer from an old copy for a
-- while after a purchase. Otherwise only a failed check is tried again.
local RECHECKS = { 0, 2, 3, 5, 10, 20, 30, 60, 120, 300 }
local checking: { [Player]: { [number]: boolean } } = {}
local function recheck(player: Player, passId: number, known: { [Player]: boolean }, untilOwned: boolean)
	local mine = checking[player] or {}
	checking[player] = mine
	if mine[passId] then
		return
	end
	mine[passId] = true
	for _, seconds in RECHECKS do
		if seconds > 0 then
			task.wait(seconds)
		end
		if not player.Parent then
			break
		end
		local owns, answered = askRoblox(player, passId, known)
		if owns then
			local data = PlayerData.wait(player, 30)
			if data then
				publish(player, save(data))
			end
			break
		elseif answered and not untilOwned then
			break
		end
	end
	mine[passId] = nil
end

-- A cheater can fire this signal themselves, so it only says "ask Roblox now". It never gives the perks.
-- Each new visit asks again, so a refunded pass stops working.
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
	if not bought or passId == 0 then
		return
	elseif passId == Shop.Pass.gamePassId then
		recheck(player, passId, realPass, true)
	elseif passId == Shop.GoldBooster.gamePassId then
		recheck(player, passId, realGold, true)
	end
end)

-- Requests ---------------------------------------------------------------------------

local handlers: { [string]: (Player, any, any) -> (boolean, any) } = {}

function handlers.get(_player, _data, _arg)
	return true, nil
end

-- Pretend purchase of a Robux item that is not set up on Roblox yet. Studio only.
function handlers.testBuy(player, data, arg)
	if not RunService:IsStudio() then
		return false, "Test purchases only work in Studio"
	end
	local s = save(data)
	if arg == Shop.Pass.id then
		if not s.pass then
			markTest(s, arg)
		end
		grantPass(player, s)
		return true, "Rift Pass unlocked (Studio test)"
	elseif arg == Shop.GoldBooster.id then
		if not s.goldPass then
			markTest(s, arg)
		end
		s.goldPass = true
		publish(player, s)
		return true, "Gold Booster unlocked (Studio test)"
	elseif arg == Shop.GoldBoost24h.id then
		grantTimedBoost(player, s)
		return true, "2x gold for 24 hours (Studio test)"
	end
	local pack = if typeof(arg) == "string" then Shop.pack(arg) else nil
	if pack then
		if gemsRestricted(player) then
			return false, "Gem packs aren't sold in your region"
		end
		grantPack(data, pack)
		return true, string.format("+%d gems (Studio test)", pack.gems)
	end
	local c = if typeof(arg) == "string" then Shop.cosmetic(arg) else nil
	if c and c.robux then
		if not s.owned[c.id] then
			markTest(s, c.id)
		end
		s.owned[c.id] = true
		return true, c.name .. " unlocked (Studio test)"
	end
	return false, "Unknown item"
end

-- Cosmetics bought with gems.
function handlers.buyCosmetic(player, data, arg)
	local s = save(data)
	local c = typeof(arg) == "string" and Shop.cosmetic(arg)
	if not c or c.source ~= "shop" or not c.gems then
		return false, "That isn't for sale"
	end
	if not c.ready then
		return false, "Coming soon"
	end
	if owns(player, s, c.id) then
		return false, "You already own it"
	end
	if data.gems < c.gems then
		return false, "Not enough gems"
	end
	data.gems -= c.gems
	Analytics:spent(player, data, "gems", c.gems, "Shop", c.id)
	s.owned[c.id] = true
	return true, c.name .. " unlocked"
end

function handlers.equip(player, data, arg)
	local s = save(data)
	local c = typeof(arg) == "string" and Shop.cosmetic(arg)
	if not c or not owns(player, s, c.id) then
		return false, "You don't own that"
	end
	local slot = slotOf(c)
	s.equipped[slot] = if s.equipped[slot] == c.id then nil else c.id -- tapping again takes it off
	publish(player, s)
	return true, nil
end

function handlers.claimTrack(player, data, _arg)
	local s = save(data)
	local tier = Shop.tierFor(math.max(0, data.xp - s.trackStartXp))
	if s.trackClaimed >= tier then
		return false, "Nothing to claim yet"
	end
	local got = { gems = 0, gold = 0, cores = 0, cosmetics = {} }
	for t = s.trackClaimed + 1, tier do
		local r = Shop.trackReward(t)
		got.gems += r.gems
		got.gold += r.gold
		got.cores += r.cores
		if r.cosmetic then
			s.owned[r.cosmetic] = true
			if typeof(s.studioTest) == "table" then
				s.studioTest[r.cosmetic] = nil -- earned on the track: keep it
			end
			table.insert(got.cosmetics, r.cosmetic)
		end
	end
	data.gems += got.gems
	data.gold += got.gold
	data.cores += got.cores
	Analytics:paid(player, data, got, "Gameplay", "riftPassTrack")
	s.trackClaimed = tier
	return true, got
end

shopRequest.OnServerInvoke = function(player: Player, action: any, arg: any)
	if typeof(action) ~= "string" or not handlers[action] then
		return { ok = false, message = "Unknown request" }
	end
	if not allow(player) then
		return { ok = false, message = "Slow down a little" }
	end
	local data = PlayerData.wait(player)
	if not data then
		return { ok = false, message = "Still loading" }
	end
	local ok, result = handlers[action](player, data, arg)
	return {
		ok = ok,
		message = if typeof(result) == "string" then result else nil,
		result = if ok then result else nil,
		view = view(player, data),
	}
end

local function onPlayer(player: Player)
	local data = nil
	while not data and player.Parent do -- a slow save must not leave the paid perks off for the whole visit
		data = PlayerData.wait(player, 30)
	end
	if not data then
		return
	end
	publish(player, save(data))
	-- One failed check must not either.
	for passId, known in { [Shop.Pass.gamePassId] = realPass, [Shop.GoldBooster.gamePassId] = realGold } do
		if passId ~= 0 and not known[player] then
			task.spawn(recheck, player, passId, known, false)
		end
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	restricted[player] = nil
	realPass[player] = nil
	realGold[player] = nil
	checking[player] = nil
end)
