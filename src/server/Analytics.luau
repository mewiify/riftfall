--!strict
-- Sends the game's key numbers to Roblox's AnalyticsService (Creator Hub > Analytics).
--   * Onboarding funnel: Joined > First battle > First summon > Chapter 1 cleared > First Tower floor.
--     Steps go out in that order and once per player. "Done before" is read from existing save entries
--     (tutorialDone, stage, pity, firstTenDone, towerBest), so there is no new save key.
--   * Economy: gold and gems earned (Source) and spent (Sink), with the balance after.
--   * Client performance: an FPS bucket and the device type, which the client reports every few minutes.
--
-- Every call is one line at the place where it happens, for example:
--   Analytics:spent(player, data, "gems", cost, "Shop", "summon10")
--   Analytics:paid(player, data, rewards, "Gameplay", "campaign")
-- AnalyticsService is only ever called inside pcall: a failure there never breaks gameplay.
-- AnalyticsService.server.luau runs the funnel checks and the client reports. tests/analytics.luau checks
-- this module with a fake service: Analytics.new(fake).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StageStars = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("StageStars"))

export type Tracker = {
	service: any,
	sent: { [any]: number },
	warned: boolean,
	[string]: any,
}

local Tracker = {}
Tracker.__index = Tracker

local Analytics = {}

-- Funnel step names, in order. Step numbers are their places in this list. Never reorder or rename a step
-- after launch: the Creator Hub funnel would mix old and new numbers.
Analytics.STEPS = { "Joined", "First battle", "First summon", "Chapter 1 cleared", "First Tower floor" }

-- Currencies that are tracked, by save key, and the name shown on the Creator Hub.
Analytics.CURRENCIES = { gold = "Gold", gems = "Gems" }

-- Roblox's transaction types (Enum.AnalyticsEconomyTransactionType). Anything else is sent as Gameplay.
Analytics.KINDS = { IAP = true, Shop = true, Gameplay = true, ContextualPurchase = true, TimedReward = true, Onboarding = true }

-- Client reports. FPS is clamped to 0..MAX_FPS and sent as a bucket so the dashboard stays readable.
Analytics.MAX_FPS = 240
Analytics.FPS_BUCKETS = { 20, 30, 45, 55 } -- below 20, 20-29, 30-44, 45-54, 55+
Analytics.DEVICES = { Desktop = true, Phone = true, Tablet = true, Console = true, VR = true }

-- How far through the funnel a save is: the number of steps done in a row from the start.
-- First battle: won or skipped the guided first battle, or cleared a stage.
-- First summon: any pity counter moved or the first 10-summon is done. (A first pull that is a Mythic
-- resets every counter, so that rare player counts at their next summon.)
function Analytics.reached(data: any): number
	if typeof(data) ~= "table" then
		return 0
	end
	local stage = if typeof(data.stage) == "number" then data.stage else 1
	local pity = if typeof(data.pity) == "table" then data.pity else {}
	local summoned = data.firstTenDone == true
	for _, count in pity do
		if typeof(count) == "number" and count > 0 then
			summoned = true
		end
	end
	local done = {
		true,
		data.tutorialDone == true or stage > 1,
		summoned,
		stage > StageStars.PER_CHAPTER or data.campaignDone == true,
		typeof(data.towerBest) == "number" and data.towerBest >= 1,
	}
	local reached = 0
	for _, ok in done do
		if not ok then
			break
		end
		reached += 1
	end
	return reached
end

-- The FPS bucket for a client report, and the clamped FPS. nil if it isn't a real number.
function Analytics.fpsBucket(fps: any): (string?, number?)
	if typeof(fps) ~= "number" or fps ~= fps or fps == math.huge or fps == -math.huge then
		return nil, nil
	end
	local clamped = math.clamp(math.floor(fps + 0.5), 0, Analytics.MAX_FPS)
	local buckets = Analytics.FPS_BUCKETS
	if clamped < buckets[1] then
		return "<" .. buckets[1], clamped
	end
	for i = 2, #buckets do
		if clamped < buckets[i] then
			return buckets[i - 1] .. "-" .. (buckets[i] - 1), clamped
		end
	end
	return buckets[#buckets] .. "+", clamped
end

-- The device name from a client report, or nil if it isn't one we know.
function Analytics.device(kind: any): string?
	if typeof(kind) == "string" and Analytics.DEVICES[kind] then
		return kind
	end
	return nil
end

-- A Roblox enum item by name, or the name itself where the enum can't be found (Roblox accepts names too).
local function enumItem(enumName: string, itemName: string): any
	local ok, item = pcall(function()
		return (Enum :: any)[enumName][itemName]
	end)
	return if ok and item ~= nil then item else itemName
end

-- Calls one AnalyticsService method inside pcall. Returns whether it worked. Warns once per tracker.
local function call(self: Tracker, method: string, ...: any): boolean
	local args = table.pack(...)
	local ok, problem = pcall(function()
		local service = self.service
		if service == nil then
			service = game:GetService("AnalyticsService")
			self.service = service
		end
		service[method](service, table.unpack(args, 1, args.n))
	end)
	if not ok and not self.warned then
		self.warned = true
		local report: (...any) -> () = warn or print -- Lune test runs may lack warn
		report("Analytics: " .. method .. " failed (" .. tostring(problem) .. "); later failures are not shown")
	end
	return ok
end

-- service: the AnalyticsService to use; nil means Roblox's own, looked up on first use.
function Analytics.new(service: any?): Tracker
	return (setmetatable({ service = service, sent = {}, warned = false }, Tracker) :: any) :: Tracker
end

-- Funnel -----------------------------------------------------------------------------

local function sendSteps(self: Tracker, player: any, from: number, to: number)
	for step = from, to do
		call(self, "LogOnboardingFunnelStepEvent", player, step, Analytics.STEPS[step])
	end
end

-- Call once when the player's save has loaded. Steps the save already shows are not sent again,
-- except Joined for a player who has not done anything yet.
function Tracker.joined(self: Tracker, player: any, data: any)
	local reached = math.max(Analytics.reached(data), 1)
	if reached == 1 then
		sendSteps(self, player, 1, 1)
	end
	self.sent[player] = reached
end

-- Sends every step the save has newly reached, in order. Safe to call as often as you like.
function Tracker.progress(self: Tracker, player: any, data: any)
	local sent = self.sent[player]
	if sent == nil then
		return -- joined() has not run yet for this player
	end
	local reached = Analytics.reached(data)
	if reached > sent then
		sendSteps(self, player, sent + 1, reached)
		self.sent[player] = reached
	end
end

function Tracker.forget(self: Tracker, player: any)
	self.sent[player] = nil
end

-- Economy ----------------------------------------------------------------------------

local function economy(self: Tracker, flow: string, player: any, data: any, currency: string, amount: any, kind: string?, sku: string?): boolean
	local name = Analytics.CURRENCIES[currency]
	if not name or typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return false
	end
	local balance = if typeof(data) == "table" and typeof(data[currency]) == "number" then data[currency] else 0
	local transaction = if kind and Analytics.KINDS[kind] then kind else "Gameplay"
	local flowType = enumItem("AnalyticsEconomyFlowType", flow)
	return call(self, "LogEconomyEvent", player, flowType, name, amount, balance, transaction, sku)
end

-- Currency earned. Call after it was added, so `data` shows the new balance.
function Tracker.earned(self: Tracker, player: any, data: any, currency: string, amount: any, kind: string?, sku: string?): boolean
	return economy(self, "Source", player, data, currency, amount, kind, sku)
end

-- Currency spent. Call after it was taken, so `data` shows the new balance.
function Tracker.spent(self: Tracker, player: any, data: any, currency: string, amount: any, kind: string?, sku: string?): boolean
	return economy(self, "Sink", player, data, currency, amount, kind, sku)
end

-- A reward table such as { gold = 120, gems = 30, cores = 1 }: logs the gold and the gems in it.
function Tracker.paid(self: Tracker, player: any, data: any, pay: any, kind: string?, sku: string?)
	if typeof(pay) ~= "table" then
		return
	end
	for currency in Analytics.CURRENCIES :: { [string]: string } do
		economy(self, "Source", player, data, currency, pay[currency], kind, sku)
	end
end

-- Client performance -----------------------------------------------------------------

-- A client report. Returns false (and sends nothing) if the FPS or device is not valid.
function Tracker.client(self: Tracker, player: any, fps: any, device: any): boolean
	local bucket, clamped = Analytics.fpsBucket(fps)
	local kind = Analytics.device(device)
	if not bucket or not kind then
		return false
	end
	-- Field keys are the names of Enum.AnalyticsCustomFieldKeys items.
	local fields = { CustomField01 = bucket, CustomField02 = kind }
	return call(self, "LogCustomEvent", player, "ClientPerformance", clamped, fields)
end

-- The tracker the game uses, with Roblox's AnalyticsService. Analytics.new(fake) makes another for tests.
local default: any = Analytics.new(nil)
for key, value in Analytics do
	default[key] = value
end
return default
