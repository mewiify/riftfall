--!strict
-- Seasonal events. Each event is one data file in this folder, listed here. How to add one: docs/EVENTS.md.
-- A missing or broken file stops with an error that names the file and the field.

local HeroData = require(script.Parent.Combat.HeroData)
local SummonTable = require(script.Parent.Progression.SummonTable)

local LIST = { "Winter" } -- file names, oldest first

export type Event = {
	id: string,
	start: number?,
	finish: number?,
	save: { entry: string, team: string },
	currency: { name: string, one: string, many: string, label: string },
	tower: {
		name: string,
		floorName: string,
		text: string,
		color: Color3,
		icon: string,
		unlockStage: number,
		firstScale: number,
		growth: number,
		bossScale: number,
		payFirst: number,
		payPerFloor: number,
		bossPayMult: number,
	},
	banner: {
		name: string,
		text: string,
		color: Color3,
		icon: string,
		heroKind: string,
		heroCaption: string,
		noHero: string,
		pullCost: number,
		tenPullCost: number,
		chance: nil, -- moved to SummonTable.luau; PlayerData.view still copies this empty field
		heroes: { string },
	},
}

-- The same fields as Event, for checking a file while the game runs. "?" = may be left out.
local FIELDS: { [string]: any } = {
	id = "string",
	start = "number?",
	finish = "number?",
	save = { entry = "string", team = "string" },
	currency = { name = "string", one = "string", many = "string", label = "string" },
	tower = {
		name = "string", floorName = "string", text = "string", color = "Color3", icon = "string",
		unlockStage = "number", firstScale = "number", growth = "number", bossScale = "number",
		payFirst = "number", payPerFloor = "number", bossPayMult = "number",
	},
	banner = {
		name = "string", text = "string", color = "Color3", icon = "string",
		heroKind = "string", heroCaption = "string", noHero = "string",
		pullCost = "number", tenPullCost = "number", heroes = "table",
	},
}

local Events = { list = {} :: { Event } }

local function checkFields(where: string, data: any, fields: { [string]: any }, path: string)
	if type(data) ~= "table" then
		error(`{where}: {if path == "" then "the file" else string.sub(path, 1, -2)} must be a table, got {typeof(data)}`, 0)
	end
	for key in data do
		if fields[key] == nil then
			error(`{where}: unknown field {path}{tostring(key)}`, 0)
		end
	end
	for key, want in fields do
		local value = data[key]
		if type(want) == "table" then
			checkFields(where, value, want, path .. key .. ".")
			continue
		end
		local kind = string.gsub(want, "%?", "")
		if value == nil and kind ~= want then
			continue
		elseif typeof(value) ~= kind then
			error(`{where}: {path}{key} must be a {kind}, got {typeof(value)}`, 0)
		elseif value == "" or value == "TODO" then
			error(`{where}: {path}{key} is not filled in`, 0)
		elseif kind == "number" and not (value >= 0 and value < math.huge) then
			error(`{where}: {path}{key} must be 0 or more`, 0)
		end
	end
end

-- Stops with a clear error if an event's data is not usable.
function Events.check(name: string, data: any)
	local where = `src/shared/Events/{name}.luau`
	checkFields(where, data, FIELDS, "")
	if data.id ~= name then
		error(`{where}: id must be "{name}", the same as the file name`, 0)
	elseif (data.start == nil) ~= (data.finish == nil) then
		error(`{where}: set both start and finish, or neither`, 0)
	elseif data.start and data.start >= data.finish then
		error(`{where}: finish must be later than start`, 0)
	elseif data.banner.pullCost < 1 or data.banner.tenPullCost < 1 then
		error(`{where}: banner.pullCost and banner.tenPullCost must be at least 1`, 0)
	elseif not (SummonTable.banners :: any)[name] then
		error(`{where}: src/shared/Progression/SummonTable.luau has no odds for banner {name}`, 0)
	end
	for _, id in data.banner.heroes do
		local hero = (HeroData :: any)[id]
		if hero and not hero.event then
			error(`{where}: {id} needs event = true in HeroData, or normal summons give it too`, 0)
		end
	end
end

-- Stops if two events run at the same time or save to the same place.
function Events.checkTogether(list: { Event })
	for i, a in list do
		for j = i + 1, #list do
			local b = list[j]
			if a.save.entry == b.save.entry or a.save.team == b.save.team then
				error(`Events {a.id} and {b.id} use the same save entry, so one would change the other's progress`, 0)
			elseif a.start and b.start and a.start < b.finish :: number and b.start < a.finish :: number then
				error(`Events {a.id} and {b.id} run at the same time`, 0)
			end
		end
	end
end

-- Loads and checks one event file.
function Events.load(name: string): Event
	local file = script:FindFirstChild(name)
	if not file then
		error(`src/shared/Events/{name}.luau is missing, but Events/init.luau lists it`, 0)
	end
	local ok, data = pcall(require :: any, file)
	if not ok then
		error(`src/shared/Events/{name}.luau does not load: {tostring(data)}`, 0)
	end
	Events.check(name, data)
	return data :: any
end

for _, name in LIST do
	table.insert(Events.list, Events.load(name))
end
Events.checkTogether(Events.list)

function Events.get(id: string): Event
	for _, event in Events.list do
		if event.id == id then
			return event
		end
	end
	error(`No event called {id}`, 0)
end

-- The event running at `now` (os.time, UTC; the finish second itself is already over), or nil.
function Events.active(now: number): Event?
	for _, event in Events.list do
		if event.start and event.finish and now >= event.start and now < event.finish then
			return event
		end
	end
	return nil
end

-- The event the Events screen shows and Studio plays: the running one, or the last in LIST when none runs.
function Events.shown(now: number): Event
	return Events.active(now) or Events.list[#Events.list]
end

return Events
