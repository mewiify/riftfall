-- Checks src/server/Analytics.luau (AnalyticsService tracking) with a fake AnalyticsService, and the live config
-- numbers in src/shared/Progression/LiveValues.luau. Run: lune run tests/lune/rules
local Analytics = require(game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Analytics"))
local LiveValues = require("../src/shared/Progression/LiveValues")
local Config = require("../src/shared/Progression/Config")
local Dailies = require("../src/shared/Progression/Dailies")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- A stand-in AnalyticsService that writes down every call.
local function fake(): (any, { any })
	local calls = {}
	local service = {}
	for _, method in { "LogOnboardingFunnelStepEvent", "LogEconomyEvent", "LogCustomEvent" } do
		service[method] = function(_self, ...)
			table.insert(calls, { method = method, args = table.pack(...) })
		end
	end
	return service, calls
end

-- "Source" for both the enum item Enum.AnalyticsEconomyFlowType.Source and the plain name.
local function nameOf(value: any): string?
	return string.match(tostring(value), "([^%.]+)$")
end

local function newSave(): any
	return { stage = 1, campaignDone = false, tutorialDone = false, towerBest = 0, firstTenDone = false, pity = { Epic = 0, Legendary = 0, Mythic = 0 }, gold = 500, gems = 1000 }
end

-- Funnel: steps go out once each, in order -------------------------------------------
local service, calls = fake()
local tracker = Analytics.new(service)
local newPlayer = { Name = "New" }
local data = newSave()
check("fresh save is at step 1", Analytics.reached(data) == 1)
tracker:joined(newPlayer, data)
check("joined sends step 1", #calls == 1 and calls[1].method == "LogOnboardingFunnelStepEvent")
check("step 1 args", calls[1].args[1] == newPlayer and calls[1].args[2] == 1 and calls[1].args[3] == "Joined")
tracker:progress(newPlayer, data)
check("nothing new, nothing sent", #calls == 1)

data.pity.Epic = 1 -- summoned before the first battle: step 3 waits for step 2
tracker:progress(newPlayer, data)
check("out-of-order step waits", #calls == 1)

data.tutorialDone = true
tracker:progress(newPlayer, data)
check("steps 2 and 3 together", #calls == 3 and calls[2].args[2] == 2 and calls[3].args[2] == 3)
check("step names", calls[2].args[3] == "First battle" and calls[3].args[3] == "First summon")
tracker:progress(newPlayer, data)
tracker:progress(newPlayer, data)
check("each step once", #calls == 3)

data.stage = 11 -- stage 10 cleared
tracker:progress(newPlayer, data)
check("chapter 1 cleared", #calls == 4 and calls[4].args[2] == 4 and calls[4].args[3] == "Chapter 1 cleared")
data.towerBest = 1
tracker:progress(newPlayer, data)
check("first Tower floor", #calls == 5 and calls[5].args[2] == 5 and calls[5].args[3] == "First Tower floor")
tracker:progress(newPlayer, data)
check("last step once", #calls == 5)
check("every step in order", (function()
	for i, call in calls do
		if call.args[2] ~= i then
			return false
		end
	end
	return true
end)())

-- A returning player: steps the save already shows are not sent again, later ones are.
local back = { Name = "Back" }
local old = newSave()
old.tutorialDone, old.firstTenDone, old.stage = true, true, 14
service, calls = fake()
tracker = Analytics.new(service)
tracker:joined(back, old)
check("returning save sends nothing on join", #calls == 0)
old.towerBest = 3
tracker:progress(back, old)
check("returning save sends the new step", #calls == 1 and calls[1].args[2] == 5)

-- Before joined() and after forget(), nothing is sent.
local stranger = { Name = "Stranger" }
tracker:progress(stranger, old)
check("no join, no steps", #calls == 1)
tracker:forget(back)
old.towerBest = 9
tracker:progress(back, old)
check("forgotten player sends nothing", #calls == 1)

-- Other ways a step counts.
local done = newSave()
done.stage = 2 -- skipped the tutorial and cleared stage 1
done.firstTenDone = true
done.campaignDone = true
done.towerBest = 0
check("stage and campaignDone count", Analytics.reached(done) == 4)
check("not a save", Analytics.reached(nil) == 0 and Analytics.reached("x") == 0)

-- Economy: the right flow, currency, amount and balance ----------------------------
service, calls = fake()
tracker = Analytics.new(service)
local p = { Name = "Spender" }
local wallet = newSave()
wallet.gold = 620
check("earned returns true", tracker:earned(p, wallet, "gold", 120, "Gameplay", "campaign"))
local a = calls[1].args
check("earned is a Source", calls[1].method == "LogEconomyEvent" and nameOf(a[2]) == "Source")
check("earned fields", a[1] == p and a[3] == "Gold" and a[4] == 120 and a[5] == 620 and a[6] == "Gameplay" and a[7] == "campaign")

wallet.gems = 900
tracker:spent(p, wallet, "gems", 100, "Shop", "summon1")
a = calls[2].args
check("spent is a Sink", nameOf(a[2]) == "Sink" and a[3] == "Gems" and a[4] == 100 and a[5] == 900 and a[6] == "Shop" and a[7] == "summon1")

tracker:paid(p, wallet, { gold = 50, gems = 0, cores = 3, xp = 10 }, "TimedReward", "expedition")
check("paid logs only gold here", #calls == 3 and calls[3].args[3] == "Gold" and calls[3].args[4] == 50 and nameOf(calls[3].args[2]) == "Source")
tracker:paid(p, wallet, { gold = 5, gems = 7 }, "Gameplay", "chest")
check("paid logs gold and gems", #calls == 5)
tracker:paid(p, wallet, nil, "Gameplay", "nothing")
tracker:paid(p, wallet, "lots", "Gameplay", "nothing")
check("paid ignores a missing table", #calls == 5)

tracker:earned(p, wallet, "gold", 10, "Robbery", nil)
check("unknown kind becomes Gameplay", calls[6].args[6] == "Gameplay" and calls[6].args[7] == nil)
for _, bad in { 0, -5, 0 / 0, math.huge, "10", {} } do
	check("bad amount " .. tostring(bad), tracker:earned(p, wallet, "gold", bad, "Gameplay") == false)
end
check("no amount", tracker:earned(p, wallet, "gold", nil, "Gameplay") == false)
check("untracked currency", tracker:earned(p, wallet, "cores", 5, "Gameplay") == false)
check("bad amounts send nothing", #calls == 6)

-- Client FPS and device: clamped, bucketed, bad input dropped ----------------------
service, calls = fake()
tracker = Analytics.new(service)
check("good report", tracker:client(p, 58.7, "Phone"))
a = calls[1].args
check("report fields", calls[1].method == "LogCustomEvent" and a[1] == p and a[2] == "ClientPerformance" and a[3] == 59)
check("report buckets", a[4].CustomField01 == "55+" and a[4].CustomField02 == "Phone")
tracker:client(p, 10000, "Desktop")
check("huge FPS is clamped", calls[2].args[3] == Analytics.MAX_FPS and calls[2].args[4].CustomField01 == "55+")
tracker:client(p, -30, "Console")
check("negative FPS is clamped to 0", calls[3].args[3] == 0 and calls[3].args[4].CustomField01 == "<20")
check("bucket 20-29", Analytics.fpsBucket(25) == "20-29")
check("bucket 30-44", Analytics.fpsBucket(30) == "30-44" and Analytics.fpsBucket(44.4) == "30-44")
check("bucket 45-54", Analytics.fpsBucket(54) == "45-54")
for _, bad in { 0 / 0, math.huge, -math.huge, "60", {} } do
	check("bad fps " .. tostring(bad), tracker:client(p, bad, "Desktop") == false)
end
for _, bad in { "Toaster", "desktop", 5, {} } do
	check("bad device " .. tostring(bad), tracker:client(p, 60, bad) == false)
end
check("no fps or device", tracker:client(p, nil, "Desktop") == false and tracker:client(p, 60, nil) == false)
check("bad reports send nothing", #calls == 3)

-- A broken AnalyticsService never breaks the game ------------------------------------
local throwing = {}
for _, method in { "LogOnboardingFunnelStepEvent", "LogEconomyEvent", "LogCustomEvent" } do
	throwing[method] = function()
		error("AnalyticsService is down")
	end
end
local broken = setmetatable({}, { __index = function()
	error("no such service")
end })
for _, bad in { throwing, broken, {} } do
	local t = Analytics.new(bad)
	local ok = pcall(function()
		local save = newSave()
		t:joined(p, save)
		save.tutorialDone = true
		t:progress(p, save)
		check("failed earn returns false", t:earned(p, save, "gold", 10, "Gameplay") == false)
		check("failed spend returns false", t:spent(p, save, "gems", 10, "Shop") == false)
		t:paid(p, save, { gold = 1, gems = 1 }, "Gameplay")
		check("failed report returns false", t:client(p, 60, "Desktop") == false)
	end)
	check("a throwing service does not error", ok)
end

-- Live config: numbers fall back to the game's own ---------------------------------
for _, entry in LiveValues.LIST do
	check("default is the game's number " .. entry.key, entry.holder[entry.field] == entry.default)
	check("default is in range " .. entry.key, typeof(entry.default) == "number" and entry.default >= entry.min and entry.default <= entry.max)
end
local function entry(key: string): any
	for _, e in LiveValues.LIST do
		if e.key == key then
			return e
		end
	end
	error("no live value " .. key)
end
local summonDefault, taskDefault, replayDefault = entry("summonCost").default, entry("dailyTaskGems").default, entry("replayGems").default

local used = LiveValues.apply(function()
	return nil
end)
check("nothing live keeps the defaults", Config.SummonCost == summonDefault and used.summonCost == summonDefault and Dailies.TASK_GEMS == taskDefault)

local live = { summonCost = summonDefault + 7, dailyTaskGems = tostring(taskDefault + 3), replayGems = -1, afkCapSeconds = 1e12, comboGems = 12.5, giftGold = 0 / 0 }
used = LiveValues.apply(function(key)
	return live[key]
end)
check("a good live number is used", Config.SummonCost == summonDefault + 7 and used.summonCost == summonDefault + 7)
check("numeric text is used", Dailies.TASK_GEMS == taskDefault + 3)
check("below min falls back", Config.ReplayGems == replayDefault)
check("above max falls back", Config.AfkCapSeconds == entry("afkCapSeconds").default)
check("fractions fall back", entry("comboGems").holder.COMBO_GEMS == entry("comboGems").default)
check("NaN falls back", entry("giftGold").holder.GiftGold == entry("giftGold").default)
check("untouched keys stay default", Config.SummonTenCost == entry("summonTenCost").default)

LiveValues.apply(function()
	error("config service down")
end)
check("an erroring config gives the defaults", Config.SummonCost == summonDefault and Dailies.TASK_GEMS == taskDefault)

LiveValues.apply(function(key)
	return live[key]
end)
LiveValues.reset()
check("reset gives the defaults", Config.SummonCost == summonDefault and Dailies.TASK_GEMS == taskDefault)

assert(fails == 0, fails .. " analytics check(s) failed")
print("analytics: all checks passed")
