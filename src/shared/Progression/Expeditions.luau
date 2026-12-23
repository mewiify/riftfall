--!strict
-- Expeditions (Earl picked "matching missions", 2026-12-17): a daily board of timed missions.
-- Each mission asks for heroes with certain effects, rows or rarities. The more asks the sent
-- heroes meet, the more it pays. Heroes on an expedition can still fight everywhere else.
-- Pays a little gold, some gems and, on the long mission, a Rift Core: things AFK rewards don't
-- give much of, so it doesn't double the AFK gold. EVERY number here is a placeholder.
-- Pure rules shared by server and client; the server is the only one that changes data.

local Config = require(script.Parent.Config)
local Campaign = require(script.Parent.Campaign)
local Dailies = require(script.Parent.Dailies)
local HeroData = require(script.Parent.Parent.Combat.HeroData)

local Expeditions = {}

Expeditions.UNLOCK_STAGE = 10 -- campaign stage to clear first (1-10)
Expeditions.BOARD_SIZE = 3 -- missions on the board each day; each can be sent once that day
Expeditions.TEAM_SIZE = 3 -- heroes per mission
Expeditions.DAY_SECONDS = 24 * 3600
-- The board changes at the same time as daily tasks (Earl, 2026-12-17): 05:00 UTC.
Expeditions.RESET_SECONDS = Dailies.RESET_HOUR_UTC * 3600
Expeditions.CORES_FROM_STAGE = 8 -- Rift Cores only once the player has reached harder content (1-8)

-- Mission lengths line up with the 12-hour AFK cap, so one visit collects both.
Expeditions.LENGTHS = {
	-- gold = this many wins of the best stage. A full day of all three is about a quarter of a
	-- full 12-hour AFK collect. Gems x2.5 in the gem rework (Earl, 2026-12-18): up to 175 a day.
	{ hours = 8, asks = 2, gold = 0.5, gems = 50, cores = 1 },
	{ hours = 8, asks = 2, gold = 0.5, gems = 50, cores = 1 },
	{ hours = 12, asks = 3, gold = 0.75, gems = 75, cores = 3 }, -- cores only when every ask is met (Gabr 2026-12-20, example: was 0, 0, 1)
}
Expeditions.BASE_SHARE = 0.4 -- what a mission pays with no asks met; each met ask adds its part of the rest
Expeditions.BENCH_BONUS = 0.25 -- more gold when none of the heroes are in the campaign team

Expeditions.EFFECTS = { "Burn", "Shield", "Poison", "Regen", "Mark", "Chill", "Rally" }

local NAMES = {
	"Scout the Ash Road", "Clear the Old Mill", "Map the Glass Marsh", "Guard the Ferry",
	"Search the Sunken Bell", "Track the Lost Herd", "Light the Watchtowers", "Gather Rift Moss",
	"Escort the Tinkers", "Calm the Hollow Woods", "Patrol the Salt Flats", "Reach the Fallen Bridge",
}

export type Ask = { kind: string, value: string } -- kind: "effect", "row" or "rarity" (that rarity or better)
export type Mission = {
	name: string,
	hours: number,
	asks: { Ask },
	gold: number, -- full pay, before the bench bonus
	gems: number,
	cores: number,
}
export type Pay = { gold: number, gems: number, cores: number, met: number, bench: boolean }
export type Away = { mission: Mission, heroes: { string }, ends: number, pay: Pay } -- pay is fixed when sent
export type Save = { day: number, sent: { number }, away: { Away } }

-- Which effect words a hero's passive and abilities use, e.g. { Burn = true }.
local tagCache: { [string]: { [string]: boolean } } = {}
function Expeditions.effectsOf(id: string): { [string]: boolean }
	local cached = tagCache[id]
	if cached then
		return cached
	end
	local def = HeroData[id]
	local found = {}
	if def then
		local texts = { def.passive.text }
		for _, ability in def.abilities do
			table.insert(texts, ability.text)
		end
		local all = table.concat(texts, " ")
		for _, effect in Expeditions.EFFECTS do
			-- Matches the start of a word, so "Burning", "Shields" and "Marked" count too.
			if string.find(all, "%f[%a]" .. effect) then
				found[effect] = true
			end
		end
	end
	tagCache[id] = found
	return found
end

function Expeditions.askText(ask: Ask): string
	if ask.kind == "effect" then
		return "A hero who uses " .. ask.value
	elseif ask.kind == "row" then
		return "A hero for the " .. string.lower(ask.value) .. " row"
	end
	local article = if string.find(ask.value, "^[AEIOU]") then "An" else "A"
	return string.format("%s %s or better hero", article, ask.value)
end

function Expeditions.meets(id: string, ask: Ask): boolean
	local def = HeroData[id]
	if not def then
		return false
	elseif ask.kind == "effect" then
		return Expeditions.effectsOf(id)[ask.value] == true
	elseif ask.kind == "row" then
		return def.row == ask.value
	end
	return Config.RarityRank[def.rarity] >= Config.RarityRank[ask.value]
end

-- Which asks the heroes meet, as a list of booleans in the mission's order.
-- One hero can meet several asks.
function Expeditions.met(mission: Mission, heroes: { string }): { boolean }
	local result = {}
	for i, ask in mission.asks do
		result[i] = false
		for _, id in heroes do
			if Expeditions.meets(id, ask) then
				result[i] = true
				break
			end
		end
	end
	return result
end

-- What sending these heroes pays. `team` is the campaign team, for the bench bonus.
function Expeditions.pay(mission: Mission, heroes: { string }, team: { Front: { string }, Back: { string } }): Pay
	local met = 0
	for _, ok in Expeditions.met(mission, heroes) do
		if ok then
			met += 1
		end
	end
	local share = Expeditions.BASE_SHARE + (1 - Expeditions.BASE_SHARE) * met / #mission.asks
	local bench = #heroes > 0
	for _, id in heroes do
		if table.find(team.Front, id) or table.find(team.Back, id) then
			bench = false
		end
	end
	return {
		gold = math.floor(mission.gold * share * (if bench then 1 + Expeditions.BENCH_BONUS else 1)),
		gems = math.floor(mission.gems * share),
		cores = if met == #mission.asks then mission.cores else 0,
		met = met,
		bench = bench,
	}
end

-- Auto-fill: the heroes that earn the most on this mission. More asks met comes first, then heroes outside the
-- campaign team (the bench bonus), then the fewest heroes, so the rest stay free for the other missions.
-- `owned` = the player's heroes, by id; `away` = missions already out (their heroes can't go).
function Expeditions.autoFill(mission: Mission, owned: { [string]: any }, away: { Away }, team: { Front: { string }, Back: { string } }): { string }
	local ids = {}
	for id in owned do
		local free = HeroData[id] ~= nil
		for _, trip in away do
			free = free and not table.find(trip.heroes, id)
		end
		if free then
			table.insert(ids, id)
		end
	end
	table.sort(ids) -- the same heroes every time
	local best: { string }, bestScore = {}, -1
	local picked: { string } = {}
	local function try(from: number)
		if #picked > 0 then
			local pay = Expeditions.pay(mission, picked, team)
			local score = pay.met * 100 + (if pay.bench then 10 else 0) - #picked
			if score > bestScore then
				best, bestScore = table.clone(picked), score
			end
		end
		if #picked == Expeditions.TEAM_SIZE then
			return
		end
		for i = from, #ids do
			table.insert(picked, ids[i])
			try(i + 1)
			table.remove(picked)
		end
	end
	try(1)
	return best
end

function Expeditions.unlocked(stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > Expeditions.UNLOCK_STAGE
end

function Expeditions.today(now: number): number
	return (now - Expeditions.RESET_SECONDS) // Expeditions.DAY_SECONDS
end

-- When the board after `day` arrives, as os.time().
function Expeditions.nextReset(day: number): number
	return (day + 1) * Expeditions.DAY_SECONDS + Expeditions.RESET_SECONDS
end

-- The day's board. The same player gets the same board all day, on any server.
-- `owned` keeps at least one ask per mission within reach of the player's own heroes.
function Expeditions.board(userId: number, day: number, highest: number, owned: { [string]: any }): { Mission }
	local rng = Random.new(day * 7919 + userId % 1000003)
	local ownedEffects, ownedRows, bestRank = {}, {}, 1
	for id in owned do
		local def = HeroData[id]
		if def then
			for effect in Expeditions.effectsOf(id) do
				ownedEffects[effect] = true
			end
			ownedRows[def.row] = true
			bestRank = math.max(bestRank, Config.RarityRank[def.rarity] or 1)
		end
	end
	local rarities = { "Rare", "Epic", "Legendary" }
	local function randomAsk(): Ask
		local roll = rng:NextInteger(1, 6)
		if roll <= 4 then
			return { kind = "effect", value = Expeditions.EFFECTS[rng:NextInteger(1, #Expeditions.EFFECTS)] }
		elseif roll == 5 then
			return { kind = "row", value = if rng:NextInteger(1, 2) == 1 then "Front" else "Back" }
		end
		return { kind = "rarity", value = rarities[rng:NextInteger(1, #rarities)] }
	end
	local function reachable(ask: Ask): boolean
		if ask.kind == "effect" then
			return ownedEffects[ask.value] == true
		elseif ask.kind == "row" then
			return ownedRows[ask.value] == true
		end
		return bestRank >= Config.RarityRank[ask.value]
	end
	local stageGold = Campaign[math.clamp(highest, 1, #Campaign)].rewards.gold
	local names = table.clone(NAMES)
	local missions = {}
	for i = 1, Expeditions.BOARD_SIZE do
		local length = Expeditions.LENGTHS[i]
		local asks: { Ask } = {}
		local tries = 0
		while #asks < length.asks and tries < 50 do
			tries += 1
			local ask = randomAsk()
			local repeated = false
			for _, other in asks do
				if other.kind == ask.kind and (other.value == ask.value or ask.kind ~= "effect") then
					repeated = true
				end
			end
			if not repeated and (#asks > 0 or reachable(ask) or tries > 40) then
				table.insert(asks, ask)
			end
		end
		local name = table.remove(names, rng:NextInteger(1, #names)) :: string
		table.insert(missions, {
			name = name,
			hours = length.hours,
			asks = asks,
			gold = math.floor(stageGold * length.gold),
			gems = length.gems,
			cores = if highest >= Expeditions.CORES_FROM_STAGE then length.cores else 0,
		})
	end
	return missions
end

-- Checks a send before it happens. Returns a reason it can't go, or nil.
function Expeditions.sendProblem(save: Save, board: { Mission }, index: any, heroes: any, owned: { [string]: any }): string?
	if typeof(index) ~= "number" or not board[index] then
		return "Unknown mission"
	elseif table.find(save.sent, index) then
		return "That mission already went out today"
	elseif typeof(heroes) ~= "table" or #heroes < 1 or #heroes > Expeditions.TEAM_SIZE then
		return string.format("Pick 1 to %d heroes", Expeditions.TEAM_SIZE)
	end
	-- Only a plain list 1..n (audit, 2026-12-19). A cheat could add extra heroes under other keys: # ignores
	-- them, but met() counted them (full pay with more than 3 heroes), "already away" didn't see them, and
	-- the mixed table it saved can't be stored, so the player's saves would keep failing.
	local keys = 0
	for _ in heroes do
		keys += 1
	end
	if keys ~= #heroes then
		return string.format("Pick 1 to %d heroes", Expeditions.TEAM_SIZE)
	end
	for i = 1, keys do
		if heroes[i] == nil then
			return string.format("Pick 1 to %d heroes", Expeditions.TEAM_SIZE)
		end
	end
	local seen = {}
	for _, id in heroes do
		if typeof(id) ~= "string" or not owned[id] or seen[id] then
			return "Pick heroes you own"
		end
		seen[id] = true
		for _, away in save.away do
			if table.find(away.heroes, id) then
				return HeroData[id].name .. " is already away"
			end
		end
	end
	return nil
end

return Expeditions
