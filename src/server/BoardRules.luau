--!strict
-- Pure rules for the friends and guild leaderboards (SocialBoards.luau): which scores count, how rows
-- are ranked, who is on a friends board, how a guild's score adds up, and which remote calls are allowed.
-- No Roblox services here, so `lune run tests/lune/rules` can check it (tests/boards.luau).

local BoardRules = {}

BoardRules.BOARD_SIZE = 50 -- guild board rows
BoardRules.FRIENDS_CAP = 50 -- friends looked up for one player's friends board (plus the player)
BoardRules.MAX_SCORE = 1000000 -- one player's best floor; anything above is a broken value
BoardRules.MAX_TOTAL = 2 ^ 31 - 1 -- a guild total; OrderedDataStore keeps whole numbers

-- The boards a client may ask for. The client only ever sends one of these names.
BoardRules.KINDS = { friends = true, guild = true } :: { [string]: boolean }

export type Row = { key: string, value: number }
export type Ranked = { rank: number, key: string, value: number }

local function whole(value: any, max: number): boolean
	-- value == value is false for NaN
	return type(value) == "number" and value == value and value >= 0 and value <= max and math.floor(value) == value
end

-- A player's score: a whole number of floors from 0 to MAX_SCORE.
function BoardRules.validScore(value: any): boolean
	return whole(value, BoardRules.MAX_SCORE)
end

-- A row value on a board (a player's score or a guild total).
function BoardRules.validTotal(value: any): boolean
	return whole(value, BoardRules.MAX_TOTAL)
end

-- Best first. Equal scores share a rank (1, 2, 2, 4) and are listed by key, lowest first, so the
-- order never flickers. A key listed twice keeps its best value. Broken rows are dropped.
-- With a cap, only the first `cap` rows are kept.
function BoardRules.rank(rows: { any }, cap: number?): { Ranked }
	local clean: { Row } = {}
	for _, row in rows do
		if type(row) == "table" and type(row.key) == "string" and BoardRules.validTotal(row.value) then
			table.insert(clean, { key = row.key, value = row.value })
		end
	end
	table.sort(clean, function(a, b)
		if a.value ~= b.value then
			return a.value > b.value
		end
		local na, nb = tonumber(a.key), tonumber(b.key)
		if na and nb and na ~= nb then
			return na < nb
		end
		return a.key < b.key
	end)
	local out: { Ranked } = {}
	local seen: { [string]: boolean } = {}
	for _, row in clean do
		if not seen[row.key] then
			seen[row.key] = true
			local index = #out + 1
			if cap and index > cap then
				break
			end
			local last = out[#out]
			local rank = if last and last.value == row.value then last.rank else index
			table.insert(out, { rank = rank, key = row.key, value = row.value })
		end
	end
	return out
end

local function userId(value: any): number?
	-- Studio's test players have ids below zero, so any whole number but 0 counts.
	if type(value) == "string" then
		value = tonumber(value)
	end
	if type(value) ~= "number" or value ~= value or value == 0 or math.floor(value) ~= value or math.abs(value) > 2 ^ 53 then
		return nil
	end
	return value
end

-- Who is on a player's friends board besides the player: in-game friends first, then Roblox friends,
-- each once, at most `cap`.
function BoardRules.pickFriends(owner: number, gameFriends: { any }?, robloxFriends: { any }?, cap: number): { number }
	local out: { number } = {}
	local seen: { [number]: boolean } = { [owner] = true }
	for _, list in { gameFriends or {} :: { any }, robloxFriends or {} :: { any } } do
		for _, value in list do
			if #out >= cap then
				return out
			end
			local id = userId(value)
			if id and not seen[id] then
				seen[id] = true
				table.insert(out, id)
			end
		end
	end
	return out
end

-- A guild's score: the sum of every member's best floor this season. `read(key)` gives
-- (true, score or nil when the member has none) or (false) when the score could not be read; then the
-- whole total is nil, so a half-read guild never replaces its real total with a lower one.
function BoardRules.guildScore(members: { any }, read: (string) -> (boolean, number?)): number?
	local total = 0
	local seen: { [string]: boolean } = {}
	for _, member in members do
		local id = userId(member)
		local key = if id then tostring(id) else nil
		if key and not seen[key] then
			seen[key] = true
			local ok, value = read(key)
			if not ok then
				return nil
			end
			if BoardRules.validScore(value) then
				total += value :: number
			end
		end
	end
	return math.min(total, BoardRules.MAX_TOTAL)
end

-- The remote's arguments: exactly one board name. Anything else (a number, a table, a score sent
-- along) is refused, so the client has no way to hand the server a score.
function BoardRules.parseRequest(...: any): string?
	local kind = ...
	if type(kind) ~= "string" or not BoardRules.KINDS[kind] then
		return nil
	end
	for i = 2, select("#", ...) do
		if select(i, ...) ~= nil then
			return nil
		end
	end
	return kind
end

return BoardRules
