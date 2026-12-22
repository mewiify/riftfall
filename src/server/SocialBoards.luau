--!strict
-- Friends and guild leaderboards. Both rank this Tower season's best floor (PlayerData.towerSeasonBest),
-- which follows the Duo Tower's 4-week season, so each season starts with empty boards.
--   Friends board: the player and up to 50 friends (in-game friends first, then Roblox friends), with
--     the floors they reached this season. OrderedDataStore can't filter by friends, so each friend's
--     score is read from the season's player store (one GetAsync per friend, cached for 5 minutes, and
--     only while the data store budget has room).
--   Guild board: the top 50 guilds of the season by the sum of their members' best floors. One
--     OrderedDataStore per season holds the totals. A guild is summed again (by flushGuilds, once a
--     minute) after one of its members in this server climbs, joins the game, or joins or leaves the guild.
-- Scores only ever come from deps.scoreOf, which BoardService.server.luau reads from the server-held
-- save. No function here takes a score from a caller, and handle() takes only a board name.
-- Without data store access (Studio with API access off) it keeps scores in memory for this server.
-- BoardService.server.luau builds it with the real services; tests/boards.luau builds it with fakes.

local BoardRules = require(script.Parent.BoardRules)

local SocialBoards = {}

local SCORE_SECONDS = 300 -- a stored score is read again after this long
local FRIENDS_SECONDS = 600 -- a friends list is read again after this long
local REFRESH_SECONDS = 120 -- the guild board's top list
local RETRY_SECONDS = 10 -- how long to wait after the data store failed
SocialBoards.BUDGET_RESERVE = 20 -- GetAsync requests always left for saves and the other boards

export type Deps = {
	season: () -> number,
	clock: () -> number, -- os.clock
	ordered: (name: string) -> any, -- an OrderedDataStore; may error (no data store access)
	plain: (name: string) -> any, -- a DataStore; may error
	budget: () -> number, -- GetAsync requests this server may make right now
	scoreOf: (userId: number) -> number?, -- best floor this season from the server-held save; nil if not loaded
	guildIdOf: (userId: number) -> string?, -- the player's guild id; may error
	guild: (guildId: string) -> { name: string, members: { string } }?, -- nil = no such guild; may error
	friendsOf: (userId: number) -> ({ number }, { number }), -- in-game friends, Roblox friends; may error
	namesOf: (userIds: { number }) -> { [number]: string }, -- may error
	allow: (userId: number) -> boolean, -- the remote's rate limit
	endsIn: () -> number?, -- seconds left in the season
	log: (...any) -> (),
}

export type FriendEntry = { rank: number, userId: number, name: string, floor: number, you: boolean }
export type GuildEntry = { rank: number, guildId: string, name: string, floors: number, yours: boolean }

type Board = { season: number, expires: number, readable: boolean, rows: { BoardRules.Ranked } }

export type Boards = {
	refresh: (userId: number, joined: boolean?) -> (),
	flushGuilds: () -> (),
	friends: (userId: number) -> ({ FriendEntry }, boolean),
	guilds: (userId: number) -> ({ GuildEntry }, boolean),
	handle: (userId: number, ...any) -> any,
	forget: (userId: number) -> (),
}

function SocialBoards.new(deps: Deps): Boards
	local playerStores: { [number]: any } = {} -- by season; false = no data store access
	local guildStores: { [number]: any } = {}
	local nameStores: { [number]: any } = {}
	local memory: { [number]: { [string]: number } } = {} -- player scores by season, without data stores
	local memoryGuilds: { [number]: { [string]: number } } = {}
	local written: { [number]: { [string]: number } } = {} -- the last score this server saved, by season
	local totals: { [number]: { [string]: number } } = {} -- the last guild total this server saved, by season
	local scores: { [string]: { season: number, value: number?, expires: number } } = {}
	local guildIds: { [number]: string } = {} -- players in this server: their guild, as last read
	local dirty: { [string]: boolean } = {} -- guilds to sum again
	-- Guilds that lost a member since their last sum: only these may go down. Member scores never drop within a
	-- season, so a lower sum for any other guild comes from a stale cached score (another server saw the climb)
	-- and must not overwrite the higher stored total.
	local shrank: { [string]: boolean } = {}
	local guildNames: { [string]: string } = {}
	local friendLists: { [number]: { ids: { number }, expires: number } } = {}
	local names: { [number]: string } = {}
	local board: Board? = nil
	local busy: { [string]: boolean } = {}

	local function open(cache: { [number]: any }, make: (string) -> any, name: string, season: number): any
		if cache[season] == nil then
			local ok, store = pcall(make, name .. season)
			cache[season] = if ok and store then store else false
		end
		return cache[season] or nil
	end
	local function playerStore(season: number): any
		return open(playerStores, deps.ordered, "RiftfallTower_S", season)
	end
	local function guildStore(season: number): any
		return open(guildStores, deps.ordered, "RiftfallGuildBoard_S", season)
	end
	local function nameStore(season: number): any
		return open(nameStores, deps.plain, "RiftfallGuildBoardName_S", season)
	end

	-- Runs `work` unless another thread is already on the same job; then it only waits for that one.
	local function once(job: string, work: () -> ())
		if busy[job] then
			while busy[job] do
				task.wait()
			end
			return
		end
		busy[job] = true
		local ok, problem = pcall(work :: () -> ...any)
		busy[job] = nil
		if not ok then
			deps.log("Friends and guild boards:", problem)
		end
	end

	local function roomLeft(): boolean
		local ok, left = pcall(deps.budget)
		return ok and type(left) == "number" and left > SocialBoards.BUDGET_RESERVE
	end

	local function cached(season: number, key: string): (boolean, number?)
		local c = scores[key]
		if c and c.season == season and deps.clock() < c.expires then
			return true, c.value
		end
		return false, nil
	end

	local function remember(season: number, key: string, value: number?)
		scores[key] = { season = season, value = value, expires = deps.clock() + SCORE_SECONDS }
	end

	-- A player's stored score this season: (true, score or nil if none) or (false) if the read failed.
	-- Reads the data store only when the cache is stale and the budget has room.
	local function readScore(season: number, key: string): (boolean, number?)
		local hit, value = cached(season, key)
		if hit then
			return true, value
		end
		local store = playerStore(season)
		if not store then
			return true, (memory[season] or {})[key]
		end
		if not roomLeft() then
			return false, nil
		end
		local ok, result = pcall(function()
			return store:GetAsync(key)
		end)
		if not ok then
			return false, nil
		end
		local score = if BoardRules.validScore(result) then result else nil
		remember(season, key, score)
		return true, score
	end

	-- Saves a score the server worked out. Keeps only the best this season.
	local function save(season: number, key: string, score: number): boolean
		local store = playerStore(season)
		if not store then
			memory[season] = memory[season] or {}
			memory[season][key] = math.max(memory[season][key] or 0, score)
			remember(season, key, memory[season][key])
			return true
		end
		local best = score
		local ok = pcall(function()
			store:UpdateAsync(key, function(old: any): number?
				if BoardRules.validScore(old) and old >= score then
					best = old
					return nil -- keep the better score
				end
				best = score
				return score
			end)
		end)
		if ok then
			remember(season, key, best)
		end
		return ok
	end

	local self = {} :: Boards

	-- Puts the player's score from their save on the boards if it went up. `joined` also sums their
	-- guild again, so a new member counts. Called by the server only; takes no score.
	function self.refresh(userId: number, joined: boolean?)
		local score = deps.scoreOf(userId)
		if score == nil or not BoardRules.validScore(score) then
			return
		end
		local season = deps.season()
		local key = tostring(userId)
		written[season] = written[season] or {}
		local climbed = score > (written[season][key] or 0)
		if climbed and save(season, key, score) then
			written[season][key] = score
		end
		local old = guildIds[userId]
		local ok, id = pcall(deps.guildIdOf, userId)
		if ok then
			guildIds[userId] = if type(id) == "string" and id ~= "" then id else nil :: any
		end
		local moved = old ~= guildIds[userId]
		if guildIds[userId] and (climbed or joined or moved) then
			dirty[guildIds[userId]] = true
		end
		if old and moved then
			dirty[old] = true -- they left that guild
			shrank[old] = true
		end
	end

	-- Sums every guild that changed and saves the totals. A guild whose sum could not be read (store
	-- failure or no budget) stays on the list for the next try.
	function self.flushGuilds()
		once("flush", function()
			local season = deps.season()
			totals[season] = totals[season] or {}
			local ids = {}
			for id in dirty do
				table.insert(ids, id)
			end
			for _, id in ids do
				local ok, info = pcall(deps.guild, id)
				if not ok then
					continue
				end
				local store = guildStore(season)
				if info == nil then
					-- The guild is gone: take it off the board.
					local removed = true
					if store then
						removed = pcall(function()
							store:RemoveAsync(id)
						end)
					elseif memoryGuilds[season] then
						memoryGuilds[season][id] = nil
					end
					if removed then
						dirty[id] = nil
						totals[season][id] = nil
					end
					continue
				end
				local total = BoardRules.guildScore(info.members, function(key)
					return readScore(season, key)
				end)
				if total == nil then
					continue
				end
				local name = if type(info.name) == "string" then info.name else "Guild"
				local before = totals[season][id]
				if (total == (before or 0) and guildNames[id] == name) or (total == 0 and before == nil) then
					dirty[id] = nil -- nothing new, or no floors yet (guilds with 0 stay off the board)
					continue
				end
				local saved = true
				local mayDrop = shrank[id] == true
				if store then
					saved = pcall(function()
						store:UpdateAsync(id, function(stored: any): any
							if not mayDrop and type(stored) == "number" and stored > total then
								total = stored -- keep the higher total another server wrote
								return nil
							end
							return total
						end)
					end)
					local nameKeeper = nameStore(season)
					if saved and nameKeeper and guildNames[id] ~= name then
						pcall(function()
							nameKeeper:SetAsync(id, name)
						end)
					end
				else
					memoryGuilds[season] = memoryGuilds[season] or {}
					memoryGuilds[season][id] = total
				end
				if saved then
					shrank[id] = nil
					totals[season][id] = total
					guildNames[id] = name
					dirty[id] = nil
				end
			end
		end)
	end

	-- Looks up all missing names with one request.
	local function loadNames(userIds: { number })
		local missing = {}
		for _, userId in userIds do
			if not names[userId] then
				table.insert(missing, userId)
			end
		end
		if #missing > 0 then
			local ok, found = pcall(deps.namesOf, missing)
			if ok and type(found) == "table" then
				for userId, name in found do
					names[userId] = name
				end
			end
		end
	end

	local function friendIds(userId: number): ({ number }, boolean)
		local c = friendLists[userId]
		if c and deps.clock() < c.expires then
			return c.ids, true
		end
		local ok, gameFriends, robloxFriends = pcall(deps.friendsOf, userId)
		if not ok then
			return if c then c.ids else {}, false
		end
		local ids = BoardRules.pickFriends(userId, gameFriends, robloxFriends, BoardRules.FRIENDS_CAP)
		friendLists[userId] = { ids = ids, expires = deps.clock() + FRIENDS_SECONDS }
		return ids, true
	end

	-- The player and their friends this season, best first. The second value is false when some
	-- friends or scores could not be read this time (data store busy or failing).
	function self.friends(userId: number): ({ FriendEntry }, boolean)
		local season = deps.season()
		local ids, complete = friendIds(userId)
		local own = deps.scoreOf(userId)
		local rows: { BoardRules.Row } = {
			{ key = tostring(userId), value = if own and BoardRules.validScore(own) then own else 0 },
		}
		local left = 0
		for _, id in ids do
			left += 1
			task.spawn(function()
				local ok, score = readScore(season, tostring(id))
				if not ok then
					complete = false
				elseif score then
					table.insert(rows, { key = tostring(id), value = score })
				end
				left -= 1
			end)
		end
		while left > 0 do
			task.wait()
		end
		local ranked = BoardRules.rank(rows)
		local shown = {}
		for _, row in ranked do
			table.insert(shown, tonumber(row.key) :: number)
		end
		loadNames(shown)
		local entries: { FriendEntry } = {}
		for i, row in ranked do
			local id = shown[i]
			table.insert(entries, {
				rank = row.rank,
				userId = id,
				name = names[id] or "Player " .. id,
				floor = row.value,
				you = id == userId,
			})
		end
		return entries, complete
	end

	local function loadGuildNames(season: number, rows: { BoardRules.Ranked })
		local store = nameStore(season)
		if not store then
			return
		end
		local left = 0
		for _, row in rows do
			if not guildNames[row.key] and roomLeft() then
				left += 1
				task.spawn(function()
					local ok, name = pcall(function()
						return store:GetAsync(row.key)
					end)
					if ok and type(name) == "string" then
						guildNames[row.key] = name
					end
					left -= 1
				end)
			end
		end
		while left > 0 do
			task.wait()
		end
	end

	-- The season's top guilds, cached to stay inside data store limits.
	local function guildBoard(): Board
		local season = deps.season()
		local current = board
		if current and current.season == season and deps.clock() < current.expires then
			return current
		end
		once("guilds", function()
			local rows: { any } = {}
			local store = guildStore(season)
			local ok = false
			if store then
				ok = pcall(function()
					for _, row in store:GetSortedAsync(false, BoardRules.BOARD_SIZE):GetCurrentPage() do
						table.insert(rows, { key = row.key, value = row.value })
					end
				end)
			else
				for key, value in memoryGuilds[season] or ({} :: { [string]: number }) do
					table.insert(rows, { key = key, value = value })
				end
			end
			local readable = ok or not store
			local ranked = BoardRules.rank(rows, BoardRules.BOARD_SIZE)
			local last = board
			if not readable and last and last.season == season then
				ranked = last.rows -- keep the last good list while the store is down
			end
			loadGuildNames(season, ranked)
			board = {
				season = season,
				expires = deps.clock() + (if readable then REFRESH_SECONDS else RETRY_SECONDS),
				readable = readable,
				rows = ranked,
			}
		end)
		return board or { season = season, expires = 0, readable = false, rows = {} }
	end

	-- The top guilds this season. The second value is false when the store could not be read.
	function self.guilds(userId: number): ({ GuildEntry }, boolean)
		local b = guildBoard()
		local mine = guildIds[userId]
		local entries: { GuildEntry } = {}
		for _, row in b.rows do
			table.insert(entries, {
				rank = row.rank,
				guildId = row.key,
				name = guildNames[row.key] or "Guild",
				floors = row.value,
				yours = row.key == mine,
			})
		end
		return entries, b.readable
	end

	-- The remote: the client names a board and gets it back. Nothing it sends is saved.
	function self.handle(userId: number, ...: any): any
		if not deps.allow(userId) then
			return { ok = false, reason = "slow down" }
		end
		local kind = BoardRules.parseRequest(...)
		if not kind then
			return { ok = false, reason = "bad request" }
		end
		local entries: { any }, complete: boolean
		if kind == "friends" then
			entries, complete = self.friends(userId)
		else
			entries, complete = self.guilds(userId)
		end
		return {
			ok = true,
			kind = kind,
			season = deps.season(),
			endsIn = deps.endsIn(),
			entries = entries,
			partial = not complete,
		}
	end

	-- Drops what this server keeps for a player who left.
	function self.forget(userId: number)
		guildIds[userId] = nil
		friendLists[userId] = nil
	end

	return self
end

return SocialBoards
