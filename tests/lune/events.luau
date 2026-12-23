-- Checks the seasonal event files (src/shared/Events): winter loads, the right event runs on a date, and a missing
-- or broken file fails with a clear message. Part of `lune run tests/lune/rules`.
local fs = require("@lune/fs")
local Game = require("./roblox")("tests/lune/Game.luau")
local Events, EventTower = Game.Events, Game.EventTower

local function copy(t)
	local new = table.clone(t)
	for k, v in new do
		new[k] = if type(v) == "table" then copy(v) else v
	end
	return new
end

-- `run` must stop with an error that contains every one of `words`.
local function fails(run, ...)
	local ok, message = pcall(run)
	assert(not ok, "this should have failed: " .. table.concat({ ... }, ", "))
	for _, word in { ... } do
		assert(string.find(tostring(message), word, 1, true), `the error should mention "{word}": {message}`)
	end
end

-- Winter
local Winter = Events.get("Winter")
assert(Winter.tower.name == "Winter Tower" and Winter.save.entry == "winter" and Winter.save.team == "winterTeam")
assert(EventTower.floor(Winter, 10).name == "Winter Floor 10")

-- Every file in the folder is listed, and every save entry exists in the player save.
local template = string.match(fs.readFile("src/server/PlayerData.luau"), "local TEMPLATE = {(.-)\n}")
for _, file in fs.readDir("src/shared/Events") do
	local name = string.gsub(file, "%.luau$", "")
	if name ~= "init" then
		local ok = pcall(Events.get, name)
		assert(ok, `src/shared/Events/{file} is not in LIST in Events/init.luau, so the game ignores it`)
	end
end
for _, event in Events.list do
	for _, key in { event.save.entry, event.save.team } do
		assert(string.find(template, `\n%s+{key} = `), `{event.id}: the player save (PlayerData.luau) has no "{key}" entry`)
	end
end

-- Dates: two made-up events, with the real list put back afterwards.
local real = Events.list
local first, second = copy(Winter), copy(Winter)
first.id, first.start, first.finish = "First", 1000, 2000
second.id, second.start, second.finish = "Second", 2000, 3000
second.save = { entry = "second", team = "secondTeam" }
Events.list = { first, second }
Events.checkTogether(Events.list) -- back to back is fine
assert(Events.active(999) == nil, "nothing runs before the first event")
assert(Events.active(1000) == first and Events.active(1999) == first, "runs from start")
assert(Events.active(2000) == second, "the finish second belongs to the next event")
assert(Events.active(3000) == nil, "nothing runs after the last event")
assert(Events.shown(1500) == first and Events.shown(5000) == second, "between events the last one is shown")
assert(EventTower.open(first, 1500, false) and not EventTower.open(second, 1500, false), "only the running event is open")
assert(not EventTower.open(second, 5000, false) and EventTower.open(second, 5000, true), "only Studio plays an event that is over")
local run = EventTower.newRun(first, 0, false)
EventTower.win(run)
assert(run.event == first, "a run keeps its own event")
second.start = 1999
fails(function() Events.checkTogether(Events.list) end, "First", "Second", "same time")
second.start, second.save = 2000, first.save
fails(function() Events.checkTogether(Events.list) end, "First", "Second", "save entry")
Events.list = real
assert(Events.active(Winter.start - 1) == nil and Events.active(Winter.start) == Winter and Events.shown(0) == Winter, "winter runs from its start")

-- Missing and broken files
fails(function() Events.load("Nowhere") end, "src/shared/Events/Nowhere.luau", "missing")
local function broken(change, ...)
	local event = copy(Winter)
	change(event)
	fails(function() Events.check("Winter", event) end, "src/shared/Events/Winter.luau", ...)
end
fails(function() Events.check("Winter", true) end, "the file must be a table")
broken(function(e) e.tower = nil end, "tower must be a table")
broken(function(e) e.tower.growth = nil end, "tower.growth must be a number")
broken(function(e) e.banner.pullCost = "100" end, "banner.pullCost must be a number")
broken(function(e) e.banner.chance = 1 end, "unknown field banner.chance") -- odds live in SummonTable.luau
fails(function() local e = copy(Winter) e.id = "Nowhere" Events.check("Nowhere", e) end, "SummonTable.luau has no odds", "Nowhere")
broken(function(e) e.banner.pullCost = 0 end, "banner.pullCost")
broken(function(e) e.banner.heros = {} end, "unknown field banner.heros")
broken(function(e) e.banner.heroes = { "Guard" } end, "Guard needs event = true")
broken(function(e) e.banner.featured = { "Frosty" } end, "Frosty", "not a hero")
broken(function(e) e.banner.featured = { "SnowglobeKeeper" } end, "SnowglobeKeeper never comes from normal summons")
broken(function(e) e.banner.featured = { "Timekeeper" } end, "Timekeeper never comes from normal summons")
broken(function(e) e.banner.featured = { "Guard", "Herbalist" } end, "two Common heroes")
broken(function(e) e.start = nil end, "both start and finish")
broken(function(e) e.start, e.finish = 5, 5 end, "finish must be later")
broken(function(e) e.id = "Winer" end, "id must be")
broken(function(e) e.tower.rules = {} end, "tower.rules is empty")
broken(function(e) e.tower.rules = { "Chilled", "Frozen" } end, "tower.rules[2]", "Frozen")
broken(function(e) e.tower.rules = { "Proof" } end, "tower.rules[1]")
broken(function(e) e.tower.rules = { "HalfHealing", "Swift", "Regrowth" } end, "HalfHealing and Regrowth", "never share")
broken(function(e) e.tower.milestones = { { floor = 10, gems = 1 }, { floor = 10, gems = 1 } } end, "milestones[2].floor")
broken(function(e) e.tower.milestones = { { floor = 2.5, gems = 1 } } end, "milestones[1].floor")
broken(function(e) e.tower.milestones = { { floor = 5, gem = 1 } } end, "unknown field gem")
broken(function(e) e.tower.milestones = { { floor = 5, gems = -1 } } end, "milestones[1].gems")
broken(function(e) e.tower.milestones = { { floor = 5 } } end, "pays nothing")
broken(function(e) e.tower.everyFloorAfter = { floor = 40, gems = 1 } end, "everyFloorAfter.floor")
broken(function(e) e.tower.everyFloorAfter = { floor = 50 } end, "everyFloorAfter pays nothing")
broken(function(e) e.tower.everyFloorAfter = { floor = 50, gold = 1.5 } end, "everyFloorAfter.gold")

-- The template has exactly the right fields, and is refused until it is filled in.
local blank = require("./roblox")("docs/event-template.luau")
fails(function() Events.check("Spring", blank) end, "src/shared/Events/Spring.luau")
local function sameFields(a, b, path)
	for k, v in a do
		assert(b[k] ~= nil, `docs/event-template.luau and Events/Winter.luau differ at {path}{k}`)
		if type(v) == "table" and k ~= "heroes" and k ~= "featured" and k ~= "rules" and k ~= "milestones" then -- lists, not fields
			sameFields(v, b[k], path .. k .. ".")
		end
	end
end
local undated = copy(Winter) -- the template has no dates on purpose
undated.start, undated.finish = nil, nil
sameFields(undated, blank, "")
sameFields(blank, undated, "")

print("Event checks passed")
