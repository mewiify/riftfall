--!strict
-- The Daily Challenge: each day an enemy team (often with one shared trait, Combat/Traits) and a pool of 10 heroes.
-- The player picks 5, sets the rows, and the fight plays on Smart Auto. Every pool hero fights at the same power,
-- whatever the player owns. The team built around the day's niche synergy (hinted by its name) wins; the obvious
-- strong teams lose. Server only: the list holds the answers, and view() never sends them.
--
-- The list (DailyChallengeList.luau) is made by tests/lune/challenge_search.luau and tests/lune/challenge_build.luau
-- and checked by tests/challenge.luau. 100 challenges for now (Gabr: "just do 100 for now"); each cycle plays them in a new shuffled order.
-- Progress is kept in the daily save (data.dailies.challengeDay), with Gabr's OK for a field there (2026-12-19).
-- Every number here is an example number.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dailies = require(Shared:WaitForChild("Progression"):WaitForChild("Dailies"))
local Traits = require(Shared:WaitForChild("Combat"):WaitForChild("Traits"))
local Campaign = require(Shared:WaitForChild("Progression"):WaitForChild("Campaign"))
local List = require(script.Parent.DailyChallengeList)

export type Layout = List.Layout
export type Entry = List.Entry

local DailyChallenge = {}

DailyChallenge.POWER = 3 -- every pool hero fights at this power (health and attack), whatever the player owns
DailyChallenge.REWARD = { gems = 500, gold = 1000 } -- paid for the first win of each day; gold is the least it pays
DailyChallenge.STAGE_GOLD = 2 -- the gold is at least this many times the best cleared stage's gold (Gabr's pick, 2026-12-19)
DailyChallenge.LIST = List

-- A small seeded generator (Park-Miller), so a cycle's order is the same on every server and never uses math.random.
-- Every product stays below 2^53, so the numbers are exact.
local MOD = 2147483647
local function generator(seed: number): (n: number) -> number
	local state = (seed * 7919 + 104729) % MOD
	if state == 0 then
		state = 1
	end
	return function(n: number): number
		state = (state * 48271) % MOD
		return state % n + 1
	end
end

local orders: { [number]: { number } } = {}

-- The order of the challenges in one cycle: a shuffle of 1..#LIST, different for each cycle.
function DailyChallenge.order(cycle: number): { number }
	local cached = orders[cycle]
	if cached then
		return cached
	end
	local rand = generator(cycle)
	for _ = 1, 8 do
		rand(2) -- stir, so nearby seeds don't start alike
	end
	local out: { number } = table.create(#List)
	for i = 1, #List do
		out[i] = i
	end
	for i = #out, 2, -1 do
		local j = rand(i)
		out[i], out[j] = out[j], out[i]
	end
	orders[cycle] = out
	return out
end

-- The challenge for a day number (Dailies.dayNumber): its index in LIST and the entry.
function DailyChallenge.forDay(day: number): (number, Entry)
	local count = #List
	local index = DailyChallenge.order(day // count)[day % count + 1]
	return index, List[index]
end

-- The team as the fight uses it: each row sorted by hero id. The order inside a row changes who stands where, and
-- so can change a fight, but the pick screen only lets players choose rows. Sorting makes every pick of the same
-- 5 heroes in the same rows give the same fight, the one tests/lune/challenge_search.luau checked.
function DailyChallenge.normalize(team: Layout): Layout
	local front, back = table.clone(team.Front), table.clone(team.Back)
	table.sort(front)
	table.sort(back)
	return { Front = front, Back = back }
end

-- Battle options: every picked hero at POWER, the day's enemy level and trait, and speed ties to the player,
-- so the same team always gives the same fight.
function DailyChallenge.battleOptions(entry: Entry, team: Layout): { [string]: any }
	local mult = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			mult[id] = DailyChallenge.POWER
		end
	end
	return { heroMult = mult, enemyScale = entry.scale, tieFirst = "P", trait = entry.trait }
end

-- The number of items if t is a plain array of strings (keys exactly 1..n), otherwise nil.
local function stringArray(t: any): number?
	if typeof(t) ~= "table" then
		return nil
	end
	local n = 0
	for k, v in t do
		if typeof(k) ~= "number" or typeof(v) ~= "string" then
			return nil
		end
		n += 1
	end
	for i = 1, n do
		if t[i] == nil then
			return nil
		end
	end
	return n
end

-- True only for a team the player may send: { Front, Back } plain arrays of hero ids, 1 to 2 in front and at most
-- 3 in back, exactly 5 heroes, all different, all from the day's pool. Anything else from the client is refused.
function DailyChallenge.validPick(entry: Entry, team: any): boolean
	if typeof(team) ~= "table" then
		return false
	end
	local front, back = stringArray(team.Front), stringArray(team.Back)
	if not front or not back or front < 1 or front > 2 or back > 3 or front + back ~= 5 then
		return false
	end
	local seen: { [string]: boolean } = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			if seen[id] or not table.find(entry.pool, id) then
				return false
			end
			seen[id] = true
		end
	end
	return true
end

-- True the first time a day's challenge is won, and marks it; false after that, or for an older day.
function DailyChallenge.claim(save: Dailies.Save, day: number): boolean
	if day > save.challengeDay then
		save.challengeDay = day
		return true
	end
	return false
end

-- True while the day's challenge can still be played: once its reward is claimed, it locks until the next day (Gabr's call).
function DailyChallenge.canPlay(save: Dailies.Save, day: number): boolean
	return save.challengeDay < day
end

-- What the first win of a day pays: 500 gems, and gold of 1000 or twice the best cleared campaign stage's gold,
-- whichever is more, so it still matters late in the campaign. cleared = PlayerData.highestCleared (0 = none).
function DailyChallenge.reward(cleared: number): { gems: number, gold: number }
	local stage = Campaign[cleared]
	local stageGold = if stage and stage.rewards then stage.rewards.gold else 0
	return { gems = DailyChallenge.REWARD.gems, gold = math.max(DailyChallenge.REWARD.gold, DailyChallenge.STAGE_GOLD * stageGold) }
end

-- What the Rewards page gets. Never the answer or the kind. No start layout either: the client builds it
-- with Rules.arrange from the player's own picks, so nothing here hints at the answer.
function DailyChallenge.view(save: Dailies.Save, now: number, cleared: number?): { [string]: any }
	local day = Dailies.dayNumber(now)
	local _, entry = DailyChallenge.forDay(day)
	local trait = if entry.trait then Traits.LIST[entry.trait] else nil
	return {
		name = entry.name,
		day = day % #List + 1, -- the day of the cycle (1 to #LIST)
		trait = if trait then { name = trait.name, text = trait.text } else nil,
		enemies = entry.enemies,
		enemyPower = entry.scale,
		pool = entry.pool,
		solved = not DailyChallenge.canPlay(save, day),
		reward = DailyChallenge.reward(cleared or 0),
		resetIn = Dailies.secondsToReset(now),
	}
end

return DailyChallenge
