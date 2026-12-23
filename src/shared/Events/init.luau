--!strict
-- Seasonal events. Each event is one data file in this folder, listed here. How to add one: docs/EVENTS.md.
-- A missing or broken file stops with an error that names the file and the field.

local HeroData = require(script.Parent.Combat.HeroData)
local Config = require(script.Parent.Progression.Config)
local Tower = require(script.Parent.Progression.Tower)
local SummonTable = require(script.Parent.Progression.SummonTable)

local LIST = { "Winter" } -- file names, oldest first

-- A reward paid once per event, the first time a player clears this floor (works out from the saved best floor,
-- so it needs no save entry of its own).
export type Milestone = { floor: number, gems: number?, gold: number?, cores: number? }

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
		payPerFloor: number,
		bonusEvery: number,
		bonusPer: number,
		rules: { string }?, -- rule ids for this tower's rule floors, in order; nil = the normal Tower's rules
		milestones: { Milestone }?,
		everyFloorAfter: Milestone?, -- every floor above `floor` pays this once per event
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
		featured: { string }?, -- normal heroes the other pulls give more often, one per rarity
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
		payPerFloor = "number", bonusEvery = "number", bonusPer = "number",
		rules = "table?", milestones = "table?", everyFloorAfter = "table?",
	},
	banner = {
		name = "string", text = "string", color = "Color3", icon = "string",
		heroKind = "string", heroCaption = "string", noHero = "string",
		pullCost = "number", tenPullCost = "number", heroes = "table", featured = "table?",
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
	local rules = data.tower.rules
	if rules then
		if #rules == 0 then
			error(`{where}: tower.rules is empty; leave it out to use the normal Tower's rules`, 0)
		end
		for i, id in rules do
			if type(id) ~= "string" or not Tower.ruleById(id) then
				error(`{where}: tower.rules[{i}] "{tostring(id)}" is not a floor rule in Progression/Tower.luau`, 0)
			end
			for j = i + 1, #rules do
				if Tower.conflict(id, rules[j]) then
					error(`{where}: tower.rules has {id} and {rules[j]}, which never share a floor`, 0)
				end
			end
		end
	end
	local last = 0
	local list = table.clone(data.tower.milestones or {})
	if data.tower.everyFloorAfter then
		table.insert(list, data.tower.everyFloorAfter)
	end
	for i, m in list do
		local after = data.tower.everyFloorAfter and i == #list
		local at = if after then `{where}: tower.everyFloorAfter` else `{where}: tower.milestones[{i}]`
		if type(m) ~= "table" or type(m.floor) ~= "number" or m.floor % 1 ~= 0 or m.floor < last or (m.floor == last and not after) then
			error(if after
				then `{at}.floor must be a whole number, at or above the last milestone floor`
				else `{at}.floor must be a whole number, higher than the one before`, 0)
		end
		last = m.floor
		local paid = 0
		for key, value in m do
			if key ~= "floor" and key ~= "gems" and key ~= "gold" and key ~= "cores" then
				error(`{at}: unknown field {tostring(key)}`, 0)
			elseif type(value) ~= "number" or value < 0 or value % 1 ~= 0 then
				error(`{at}.{tostring(key)} must be a whole number, 0 or more`, 0)
			elseif key ~= "floor" then
				paid += value
			end
		end
		if paid == 0 then
			error(`{at} pays nothing; give it gems, gold or cores`, 0)
		end
	end
	for _, id in data.banner.heroes do
		local hero = (HeroData :: any)[id]
		if hero and not hero.event then
			error(`{where}: {id} needs event = true in HeroData, or normal summons give it too`, 0)
		end
	end
	local rarities = {}
	for _, id in data.banner.featured or {} do
		local hero = (HeroData :: any)[id]
		if not hero then
			error(`{where}: banner.featured "{tostring(id)}" is not a hero in HeroData.luau`, 0)
		elseif hero.event or Config.ShardHeroes[id] then
			error(`{where}: banner.featured {id} never comes from normal summons`, 0)
		elseif rarities[hero.rarity] then
			error(`{where}: banner.featured has two {hero.rarity} heroes; one per rarity`, 0)
		end
		rarities[hero.rarity] = true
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

-- Live config: the team can change some fields of an event on the Creator Hub (Configs page, entry "events")
-- without a game update. src/server/LiveEvents.server.luau reads it; docs/EVENTS.md shows the format.
-- Only these fields can change live. Everything else (floors, prices of floors, names) ships with an update.
local LIVE_FIELDS = {
	start = "time", -- "2026-12-21" or "2026-12-21 18:00" (UTC), or os.time seconds
	finish = "time",
	heroes = "banner", -- banner.heroes: HeroData ids that already have event = true; no new heroes this way
	pullCost = "banner",
	tenPullCost = "banner",
	milestones = "tower", -- tower.milestones
	everyFloorAfter = "tower", -- tower.everyFloorAfter
}

-- Seconds (UTC) from a live config date: a number, "YYYY-MM-DD" (midnight UTC) or "YYYY-MM-DD HH:MM" (UTC, a "T"
-- and a trailing "Z" are fine too). nil if it isn't one of those.
function Events.parseTime(value: any): number?
	if type(value) == "number" then
		return if value >= 0 and value % 1 == 0 then value else nil
	elseif type(value) ~= "string" then
		return nil
	end
	local y, m, d, rest = string.match(value, "^(%d%d%d%d)%-(%d%d)%-(%d%d)(.*)$")
	if not y then
		return nil
	end
	local hour, minute = 0, 0
	local tail = rest :: string
	if tail ~= "" then
		local h, mi = string.match(tail, "^[T ](%d%d):(%d%d)Z?$")
		if not h then
			h, mi = string.match(tail, "^[T ](%d%d):(%d%d):00Z?$")
		end
		if not h then
			return nil
		end
		hour, minute = tonumber(h) :: number, tonumber(mi) :: number
	end
	local year, month, day = tonumber(y) :: number, tonumber(m) :: number, tonumber(d) :: number
	if month < 1 or month > 12 or day < 1 or day > 31 or hour > 23 or minute > 59 then
		return nil
	end
	-- Days since 1970-01-01 (Howard Hinnant's days_from_civil), so it needs no time zone.
	local yy = if month <= 2 then year - 1 else year
	local era = yy // 400
	local yoe = yy - era * 400
	local doy = (153 * (if month > 2 then month - 3 else month + 9) + 2) // 5 + day - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	local days = era * 146097 + doe - 719468
	local seconds = days * 86400 + hour * 3600 + minute * 60
	-- 2026-02-30 and the like: the date must read back the same.
	if os.date("!%Y-%m-%d", seconds) ~= `{y}-{m}-{d}` then
		return nil
	end
	return seconds
end

local function deepCopy(t: any): any
	local new = table.clone(t)
	for k, v in new do
		if type(v) == "table" then
			new[k] = deepCopy(v)
		end
	end
	return new
end

-- The shipped values of the live fields, so a removed or refused live change goes back to them.
local shipped: { [string]: any } = {}

local function liveValues(event: Event): { [string]: any }
	return {
		start = event.start,
		finish = event.finish,
		heroes = table.clone(event.banner.heroes),
		pullCost = event.banner.pullCost,
		tenPullCost = event.banner.tenPullCost,
		milestones = if event.tower.milestones then deepCopy(event.tower.milestones) else nil,
		everyFloorAfter = if event.tower.everyFloorAfter then table.clone(event.tower.everyFloorAfter) else nil,
	}
end

local function putLive(event: any, values: { [string]: any })
	event.start, event.finish = values.start, values.finish
	event.banner.heroes = values.heroes
	event.banner.pullCost, event.banner.tenPullCost = values.pullCost, values.tenPullCost
	event.tower.milestones = values.milestones
	event.tower.everyFloorAfter = values.everyFloorAfter
end

-- Applies the live config "events" entry: { Winter = { start = "2026-12-21", heroes = { "SnowglobeKeeper" } } }.
-- Fields left out keep their shipped values. A change that fails the same checks as the event files is refused
-- whole for that event, which keeps its shipped values; the answer lists why, one line per problem.
-- The event tables change in place, so code holding an event sees the new values.
function Events.setLive(live: any): { string }
	local problems = {}
	local candidates = {}
	for _, event in Events.list do
		local values = deepCopy(shipped[event.id])
		local change = if type(live) == "table" then live[event.id] else nil
		if change ~= nil then
			local ok, problem = pcall(function()
				if type(change) ~= "table" then
					error("must be a table of fields", 0)
				end
				for key, value in change do
					local kind = LIVE_FIELDS[key]
					if not kind then
						error(`unknown field {tostring(key)}; only start, finish, heroes, pullCost, tenPullCost, milestones and everyFloorAfter can change live`, 0)
					elseif kind == "time" then
						local seconds = Events.parseTime(value)
						if not seconds then
							error(`{key} "{tostring(value)}" is not a date like "2026-12-21" or "2026-12-21 18:00" (UTC)`, 0)
						end
						values[key] = seconds
					else
						values[key] = if type(value) == "table" then deepCopy(value) else value
					end
				end
				if change.heroes ~= nil and type(change.heroes) == "table" then
					-- A file may name a hero that isn't built yet; live config may not, since that is most likely a typo.
					for _, id in change.heroes do
						if (HeroData :: any)[id] == nil then
							error(`heroes: "{tostring(id)}" is not a hero in HeroData.luau`, 0)
						end
					end
				end
				local test = deepCopy(event)
				putLive(test, values)
				Events.check(event.id, test)
			end)
			if not ok then
				table.insert(problems, `live config events.{event.id}: {string.gsub(tostring(problem), "^src/shared/Events/[%w]+%.luau: ", "")}`)
				values = deepCopy(shipped[event.id])
			end
		end
		candidates[event.id] = values
	end
	if type(live) == "table" then
		for id in live do
			if not shipped[id] then
				table.insert(problems, `live config events.{tostring(id)}: there is no event with that id`)
			end
		end
	end
	-- Dates are checked together too: two events may not run at the same time.
	local together = {}
	for _, event in Events.list do
		local test = deepCopy(event)
		putLive(test, candidates[event.id])
		table.insert(together, test)
	end
	local ok, problem = pcall(function()
		Events.checkTogether(together)
	end)
	if not ok then
		table.insert(problems, `live config events: {tostring(problem)}; using the shipped dates`)
		for _, event in Events.list do
			candidates[event.id].start, candidates[event.id].finish = shipped[event.id].start, shipped[event.id].finish
		end
	end
	for _, event in Events.list do
		putLive(event, candidates[event.id])
	end
	return problems
end

for _, event in Events.list do
	shipped[event.id] = liveValues(event)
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
