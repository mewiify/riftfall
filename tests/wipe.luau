-- Checks the private-test wipe (src/server/BetaWipe.luau, D-165) with a pretend save store: a tester's save is
-- reset and gets the Founder Frame, nobody else's save is touched, a dry run changes nothing, and the real run
-- is refused without the owner, the confirm words, or (outside Studio) ALLOW_LIVE.
-- Runs with the other rule tests: `lune run tests/lune/rules`.

local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local BetaWipe = require(Server:WaitForChild("BetaWipe"))
local BetaTesters = require(Server:WaitForChild("BetaTesters"))
local Shop = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Shop"))

local TESTER, OTHER, ONLINE, NEVER_PLAYED = 111, 222, 333, 444

local function copy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local new = {}
	for k, v in t do
		new[k] = copy(v)
	end
	return new
end

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- A brand new save, like PlayerData's template (only the entries the wipe looks at).
local function fresh(): any
	return { gold = 500, gems = 0, xp = 0, stage = 1, version = 0, heroes = { Guard = { level = 1, stars = 1 } } }
end

local function played(): any
	return {
		gold = 99999,
		gems = 4321,
		xp = 50000,
		stage = 40,
		version = 1,
		heroes = { Guard = { level = 60, stars = 7 }, Frostbite = { level = 30, stars = 5 } },
		shop = { owned = { frameEmber = true }, equipped = { frame = "frameEmber" }, receipts = { "receipt-1", "receipt-2" } },
	}
end

-- A pretend ProfileStore: read returns a view with .Data and :SetAsync(), like ProfileStore:GetAsync.
local function newStore(): any
	local store = { saved = {} :: { [number]: any }, reads = {} :: { number }, writes = {} :: { number } }
	store.saved[TESTER] = played()
	store.saved[OTHER] = played()
	store.saved[ONLINE] = played()
	function store.read(id: number): any?
		table.insert(store.reads, id)
		if store.saved[id] == nil then
			return nil
		end
		local view = { Data = copy(store.saved[id]) }
		function view.SetAsync(self: any)
			table.insert(store.writes, id)
			store.saved[id] = copy(self.Data)
		end
		return view
	end
	return store
end

local function options(store: any, overrides: any): any
	local o: any = {
		testers = { TESTER, ONLINE, NEVER_PLAYED },
		dryRun = false,
		confirm = BetaWipe.CONFIRM,
		studio = true,
		owner = true,
		read = store.read,
		fresh = fresh,
		online = function(id: number): boolean
			return id == ONLINE
		end,
	}
	for k, v in overrides or {} do
		o[k] = v
	end
	return o
end

local function skipReason(report: any, id: any): string?
	for _, skip in report.skipped do
		if skip.id == id then
			return skip.reason
		end
	end
	return nil
end

-- The Founder Frame is a real cosmetic that is only ever given out, never sold.
local frame = Shop.cosmetic(BetaWipe.FRAME)
assert(frame and frame.kind == "frame" and frame.source == "grant", "the Founder Frame should be a granted frame")

-- The tester list is a list of whole user IDs (it can be empty until the testers are added).
assert(type(BetaTesters) == "table")
for _, id in BetaTesters do
	assert(type(id) == "number" and id > 0 and id % 1 == 0, "BetaTesters should only hold user IDs: " .. tostring(id))
end

-- The real wipe resets a tester's save and gives the frame. Paid Robux receipts are kept.
local store = newStore()
local before = copy(store.saved)
local report, why = BetaWipe.run(options(store))
assert(report, why)
assert(not report.dryRun and #report.wiped == 1 and report.wiped[1] == TESTER)
local wiped = store.saved[TESTER]
assert(wiped.gold == 500 and wiped.gems == 0 and wiped.xp == 0 and wiped.stage == 1, "the save should start fresh")
assert(wiped.heroes.Frostbite == nil and wiped.heroes.Guard.level == 1, "heroes should start fresh")
assert(wiped.shop.owned[BetaWipe.FRAME] == true, "the tester should own the Founder Frame")
assert(wiped.shop.owned.frameEmber == nil and next(wiped.shop.equipped) == nil, "other cosmetics start fresh")
assert(same(wiped.shop.receipts, { "receipt-1", "receipt-2" }), "paid receipts are kept so none pays twice")
for key in Shop.newSave() do
	assert(wiped.shop[key] ~= nil, "the shop entry should be complete: " .. key)
end
assert(BetaWipe.isWiped(wiped, fresh()))

-- Weekly Challenge: this week's score is cleared and finished weeks count as paid, so old scores can't pay the new save.
do
	local weekly = newStore()
	local cleared = {}
	local done = BetaWipe.run(options(weekly, { week = 5, clearScore = function(id: number, week: number)
		cleared[id] = week
	end }))
	assert(done and #done.wiped == 1 and cleared[TESTER] == 5 and weekly.saved[TESTER].weekly.paid == 4)
	weekly = newStore()
	done = BetaWipe.run(options(weekly, { week = 5, clearScore = function()
		error("store down")
	end }))
	assert(done and #done.wiped == 0 and #weekly.writes == 0, "a failed score clear leaves the save alone")
end

-- Non-testers are never read or written, and their saves stay exactly as they were.
assert(not table.find(store.reads, OTHER) and not table.find(store.writes, OTHER), "a non-tester was touched")
assert(same(store.saved[OTHER], before[OTHER]), "a non-tester's save changed")

-- A tester in this server is skipped and left alone; a tester with no save is skipped.
assert(skipReason(report, ONLINE) and same(store.saved[ONLINE], before[ONLINE]), "an online tester should be skipped")
assert(not table.find(store.reads, ONLINE))
assert(skipReason(report, NEVER_PLAYED) and store.saved[NEVER_PLAYED] == nil, "a tester with no save is skipped")

-- A dry run reports the same testers and changes nothing.
store = newStore()
before = copy(store.saved)
report, why = BetaWipe.run(options(store, { dryRun = true, confirm = "nope", studio = false }))
assert(report, why)
assert(report.dryRun and #report.wiped == 1 and report.wiped[1] == TESTER, "the dry run should list who would be wiped")
assert(#store.writes == 0 and same(store.saved, before), "a dry run must change nothing")

-- Bad and repeated list entries: only whole IDs, each once.
store = newStore()
report = BetaWipe.run(options(store, { testers = { TESTER, TESTER, "111", -5, 1.5 } }))
assert(report and #report.wiped == 1 and #store.writes == 1, "a repeated ID is wiped once")
assert(skipReason(report, "111") and skipReason(report, -5) and skipReason(report, 1.5), "bad IDs are skipped")

-- A write that does not stick is reported, not counted.
store = newStore()
local lossy = options(store)
lossy.read = function(id: number): any?
	local view = store.read(id)
	if view then
		view.SetAsync = function() end -- the save never lands
	end
	return view
end
report = BetaWipe.run(lossy)
assert(report and #report.wiped == 0 and skipReason(report, TESTER), "a wipe that did not save must be reported")
assert(same(store.saved[TESTER], played()))

-- The real run is refused without the owner, without the confirm words, and outside Studio unless ALLOW_LIVE.
assert(BetaWipe.ALLOW_LIVE == false, "ALLOW_LIVE must be false in the repo; set it only while running the wipe")
local refusals = {
	function(o: any) o.owner = false end, -- not the owner
	function(o: any) o.owner = false; o.dryRun = true end, -- not even a dry run
	function(o: any) o.confirm = "yes" end, -- wrong confirm words
	function(o: any) o.confirm = nil end, -- no confirm words
	function(o: any) o.studio = false end, -- published game with ALLOW_LIVE off
}
for _, refuse in refusals do
	store = newStore()
	before = copy(store.saved)
	local o = options(store)
	refuse(o)
	local result, message = BetaWipe.run(o)
	assert(result == nil and type(message) == "string", "this run should be refused")
	assert(#store.reads == 0 and #store.writes == 0 and same(store.saved, before), "a refused run must touch nothing")
end

-- With ALLOW_LIVE on, the owner can run it in a published game.
BetaWipe.ALLOW_LIVE = true
store = newStore()
report = BetaWipe.run(options(store, { studio = false }))
BetaWipe.ALLOW_LIVE = false
assert(report and report.wiped[1] == TESTER)

print("Wipe checks passed")
