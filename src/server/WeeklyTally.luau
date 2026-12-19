--!strict
-- How many players reached each weekly score, so a finished week's rank is exact for everyone, not only
-- the first 1,000 (audit, 2026-12-19). Paging the sorted board for every player past the top would cost
-- one read per 100 better players, so a big week needs counts instead.
-- The counts are split over SHARDS data store keys (by user id), because every win writes them and one
-- key takes only a few writes a minute. A player's wins always land in the same shard, so moving from an
-- old score to a better one is one change to one key.
-- Pure Luau: tests/weekly_board.luau checks it in Lune. WeeklyBoard does the store reads and writes.

local WeeklyTally = {}

WeeklyTally.SHARDS = 16

export type Tally = { [string]: number } -- score (as a string, so it saves as a plain map) -> players

function WeeklyTally.shard(userId: number): number
	return userId % WeeklyTally.SHARDS
end

-- The data store key for one shard of one week.
function WeeklyTally.key(week: number, shard: number): string
	return `W{week}_{shard}`
end

-- Moves a player from `old` (nil on their first win) to `new`. Returns the changed tally.
function WeeklyTally.move(tally: any, old: number?, new: number): Tally
	local t: Tally = if type(tally) == "table" then tally else {}
	if old ~= nil then
		local k = tostring(old)
		local left = (t[k] or 0) - 1
		t[k] = if left > 0 then left else nil :: any
	end
	local k = tostring(new)
	t[k] = (t[k] or 0) + 1
	return t
end

-- Rank of `score` among all tallies (1 + players with a strictly better score, so ties share a rank)
-- and the number of players who won.
function WeeklyTally.rank(tallies: { any }, score: number): (number, number)
	local better, total = 0, 0
	for _, tally in tallies do
		if type(tally) == "table" then
			for k, n in tally do
				local s = tonumber(k)
				if s and type(n) == "number" and n > 0 then
					total += n
					if s > score then
						better += n
					end
				end
			end
		end
	end
	return better + 1, math.max(total, better + 1)
end

return WeeklyTally
