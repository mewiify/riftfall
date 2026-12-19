-- Checks for src/shared/Combat/StatLines.luau (battle log window), on a real fight. Run: lune run tests/lune/rules
local BattleEngine = require("../src/shared/Combat/BattleEngine")
local BattleStats = require("../src/shared/Combat/BattleStats")
local StatLines = require("../src/shared/Combat/StatLines")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- A real fight: Pyre and Stoker Burn, Herbalist heals and Poisons, Guard Shields
local battle = BattleEngine.new({ Front = { "Guard" }, Back = { "Pyre", "Stoker", "Herbalist" } }, { Front = { "Grunt", "Grunt" }, Back = { "Slinger" } }, {})
local stats = BattleStats.new(battle)
for _ = 1, 400 do
	local events, canAct = battle:startTurn()
	stats:record(events)
	if canAct then
		stats:record(battle:resolveAction(nil))
	end
	if battle:endTurn() then
		break
	end
end
local rows = stats:summary()

-- Every line has a label and a positive whole number; nothing shows twice
for _, row in rows do
	local seen = {}
	for _, line in StatLines.unit(row) do
		check("label " .. row.id, type(line.label) == "string" and #line.label > 0)
		check("value " .. row.id .. " " .. line.label, line.value > 0 and line.value == math.floor(line.value))
		check("once " .. row.id .. " " .. line.label, not seen[line.label])
		seen[line.label] = true
	end
end

-- Lines match the stats they come from
local pyre
for _, row in rows do
	if row.defId == "Pyre" then
		pyre = row
	end
end
check("pyre found", pyre ~= nil)
local byLabel = {}
for _, line in StatLines.unit(pyre) do
	byLabel[line.label] = line
end
check("pyre damage", byLabel["Damage dealt"] ~= nil and byLabel["Damage dealt"].value == math.floor(pyre.damage))
check("pyre burn split", byLabel["Damage dealt"].note ~= nil and byLabel["Damage dealt"].note:find("Burn") ~= nil)
check("pyre turns", byLabel["Turns"] ~= nil and byLabel["Turns"].value == pyre.turns)

-- Zero lines are left out; a unit that did nothing has no lines; junk never errors
check("empty", #StatLines.unit({}) == 0)
check("zeros", #StatLines.unit({ damage = 0, healing = 0, turns = 0, damageByKind = {} }) == 0)
check("junk", #StatLines.unit({ damage = "lots", healing = -5, damageByKind = "x" }) == 0)
local one = StatLines.unit({ damage = 120, damageByKind = { attack = 120 } })
check("one kind has no split", #one == 1 and one[1].note == nil)
check("healed others", StatLines.unit({ healing = 50, healedSelf = 20 })[1].value == 30)

-- Side totals add up the rows
local mine = StatLines.side(rows, "P")
local sum = 0
for _, row in rows do
	if row.side == "P" then
		sum += math.floor(row.damage)
	end
end
check("side count", mine.count == 4)
check("side damage", mine.damage == sum)
check("side enemies", StatLines.side(rows, "E").count == 3)
check("side empty", StatLines.side({}, "P").count == 0)

-- Order: most damage first; in Duo, own heroes first
local ordered = StatLines.order(rows, "P")
check("order size", #ordered == 4)
for i = 2, #ordered do
	check("order " .. i, ordered[i - 1].damage >= ordered[i].damage)
end
local duo = StatLines.order({
	{ id = "a", side = "P", owner = 2, damage = 900 },
	{ id = "b", side = "P", owner = 1, damage = 10 },
	{ id = "c", side = "E", owner = 1, damage = 5000 },
}, "P", 1)
check("duo own first", #duo == 2 and duo[1].id == "b")

assert(fails == 0, fails .. " stat line check(s) failed")
print("stat lines: all checks passed")
