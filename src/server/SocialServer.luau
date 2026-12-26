--!strict
-- Friends and guilds on the server (design approved by Earl 2026-12-17; numbers in Social.luau are
-- placeholders). SocialService.server.luau starts it. Other server scripts may require this module:
--   SocialServer.goldBonus(player) -> 0..0.10, the guild gold bonus (for battle and AFK gold)
--   SocialServer.tag(player, otherUserId) -> "Friend", "Guild" or nil (for the Duo invite list)
--   SocialServer.contacts(player) -> friends and guildmates online in other servers, with Join info
--
-- Friends: Roblox friends plus in-game friends added by request. Friends can send each other one
-- gold gift a day, look at each other's profile and join each other's server.
-- Guilds: up to 20 members, leader / officers / members, open or by request, cross-server
-- preset-line chat, guild XP from check-ins and play, guild coins and a weekly shop.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TextService = game:GetService("TextService")

local PlayerData = require(script.Parent.PlayerData)
local Stores = require(script.Parent.SocialStores)
local RateLimit = require(script.Parent.RateLimit)
local Analytics = require(script.Parent.Analytics)
local SocialChecks = require(script.Parent.SocialChecks)
local GuildGoals = require(script.Parent.GuildGoals)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Social = require(Shared:WaitForChild("Social"):WaitForChild("Social"))
local Rules = require(Shared:WaitForChild("Progression"):WaitForChild("Rules"))
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))

local SocialServer = {}

type Record = { [string]: any }
type Guild = { [string]: any }

local records: { [Player]: Record } = {} -- each player's social record, as last read or written
local guilds: { [string]: Guild } = {} -- guilds that have members in this server
local robloxFriends: { [Player]: { [number]: string } } = {} -- Roblox friends: userId -> name
local xpSeen: { [Player]: number } = {} -- player XP already counted toward guild points
local pending: { [Player]: number } = {} -- guild points not yet written
local lastChat: { [Player]: number } = {}
local lastList: { [Player]: { at: number, list: { any } } } = {}
local names: { [number]: string } = {}

local changed = Instance.new("BindableEvent") -- fires (player) when that player's social view changed

local function now(): number
	return os.time()
end

local function key(userId: number): string
	return tostring(userId)
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.Name
	end
	if names[userId] then
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok and name then name else "Player " .. userId
	return names[userId]
end

-- Records -------------------------------------------------------------------------------

-- Fills in any missing fields so old records keep working.
local function fill(record: any): Record
	local r = if type(record) == "table" then record else {}
	r.friends = r.friends or {} -- userId -> time added
	r.incoming = r.incoming or {} -- userId -> time asked
	r.outgoing = r.outgoing or {}
	r.giftsIn = r.giftsIn or {} -- userId -> days sent, oldest first (one number in older records)
	r.sent = r.sent or {} -- userId -> day of the last gift sent
	r.claimDay = r.claimDay or 0
	r.claimed = r.claimed or 0
	r.coins = r.coins or 0
	r.shopWeek = r.shopWeek or 0
	r.bought = r.bought or {}
	r.checkInDay = r.checkInDay or 0
	r.pointsDay = r.pointsDay or 0
	r.points = r.points or 0
	r.card = r.card or {}
	return r
end

local function updateRecord(userId: number, change: (Record) -> Record?): Record?
	local result = Stores.updateSocial(userId, function(old)
		return change(fill(old))
	end)
	local player = Players:GetPlayerByUserId(userId)
	if result and player and records[player] then
		records[player] = fill(result)
	end
	return if result then fill(result) else nil
end

local function myRecord(player: Player): Record
	return records[player] or fill(nil)
end

-- Cuts text to at most maxChars characters without splitting a letter (the client counts characters, not
-- bytes; a byte cut could leave half a letter that the filter or the store then refuses).
local function cutText(text: string, maxChars: number): string
	local length = utf8.len(text)
	if not length then
		return string.sub(text, 1, maxChars) -- not valid UTF-8: the filter decides
	end
	if length <= maxChars then
		return text
	end
	local stop = utf8.offset(text, maxChars + 1) :: number
	return string.sub(text, 1, stop - 1)
end

-- Tells a player's server (any server) that their social data changed.
local function ping(userId: number)
	Stores.broadcast({ k = "user", u = userId })
end

local function pingGuild(id: string)
	Stores.broadcast({ k = "guild", g = id })
end

-- Profile card ------------------------------------------------------------------------------

-- A small public picture of the player, saved so friends in other servers can see it.
local function card(player: Player, leavingData: any?): any
	local data = leavingData or PlayerData.get(player)
	if not data then
		return nil
	end
	local function row(ids: { string }): { any }
		local list = {}
		for _, id in ids do
			local hero = data.heroes[id]
			if hero then
				table.insert(list, { id = id, level = hero.level, stars = hero.stars })
			end
		end
		return list
	end
	local power = 0
	for _, id in data.team.Front do
		if data.heroes[id] then
			power += Rules.power(id, data.heroes[id])
		end
	end
	for _, id in data.team.Back do
		if data.heroes[id] then
			power += Rules.power(id, data.heroes[id])
		end
	end
	-- Index: heroes owned out of every hero in the game (the hub's Index lists all of HeroData).
	local heroCount, indexTotal = 0, 0
	local strongest = {}
	for id in HeroData do
		indexTotal += 1
		local hero = data.heroes[id]
		if hero then
			heroCount += 1
			table.insert(strongest, { id = id, level = hero.level, stars = hero.stars, power = Rules.power(id, hero) })
		end
	end
	-- Top team: the 5 strongest heroes by power, whatever team they are in.
	table.sort(strongest, function(a, b)
		if a.power ~= b.power then
			return a.power > b.power
		end
		return a.id < b.id
	end)
	local top, topPower = {}, 0
	for i = 1, math.min(5, #strongest) do
		table.insert(top, strongest[i])
		topPower += strongest[i].power
	end
	return {
		name = player.Name,
		display = player.DisplayName,
		level = Rules.playerLevel(data.xp),
		stage = if data.campaignDone then data.stage else data.stage - 1,
		towerBest = data.towerBest,
		duoBest = data.duoBest,
		heroes = heroCount,
		indexTotal = indexTotal,
		top = top,
		topPower = math.floor(topPower),
		power = math.floor(power),
		team = { Front = row(data.team.Front), Back = row(data.team.Back) },
		at = now(),
	}
end

-- Guilds ------------------------------------------------------------------------------------

local function memberCount(guild: Guild): number
	local count = 0
	for _ in guild.members do
		count += 1
	end
	return count
end

local function summary(guild: Guild): any
	return {
		id = guild.id,
		name = guild.name,
		about = guild.about,
		open = guild.open,
		members = memberCount(guild),
		level = Social.guildLevel(guild.xp),
	}
end

local function role(guild: Guild?, userId: number): string?
	if not guild then
		return nil
	end
	local member = guild.members[key(userId)]
	return if member then member.role else nil
end

-- Passes the leader role on when the leader has been away too long (or has left).
local function fixLeader(guild: Guild): boolean
	local leader, best, bestRank, bestJoined = nil, nil, 0, math.huge
	for id, member in guild.members do
		if member.role == "Leader" then
			leader = id
		end
	end
	if leader and now() - (guild.members[leader].seen or 0) < Social.LeaderAwayDays * 86400 then
		return false
	end
	for id, member in guild.members do
		local rank = Social.RoleRank[member.role] or 1
		local recent = now() - (member.seen or 0) < Social.LeaderAwayDays * 86400
		if id ~= leader and recent and (rank > bestRank or (rank == bestRank and member.joined < bestJoined)) then
			best, bestRank, bestJoined = id, rank, member.joined
		end
	end
	if not best then
		return false
	end
	if leader then
		guild.members[leader].role = "Officer"
	end
	guild.members[best].role = "Leader"
	return true
end

-- Reads a guild into this server's cache. Returns nil if it no longer exists (or couldn't be read and
-- isn't cached). The second result is false when the read failed, so nil then means "don't know".
local function loadGuild(id: string): (Guild?, boolean)
	local ok, guild = pcall(Stores.getGuild, id)
	if not ok then
		return guilds[id], false -- keep what we had if the store hiccups
	end
	guilds[id] = guild
	return guild, true
end

local function updateGuild(id: string, change: (Guild) -> Guild?): Guild?
	local result = Stores.updateGuild(id, function(old)
		if type(old) ~= "table" then
			return nil
		end
		return change(old)
	end)
	if result then
		guilds[id] = result
		pcall(Stores.indexGuild, id, summary(result), result.xp)
	end
	return result
end

local function myGuild(player: Player): Guild?
	local id = myRecord(player).guild
	if not id then
		return nil
	end
	local guild = guilds[id]
	if guild and guild.members[key(player.UserId)] then
		return guild
	end
	return nil
end

-- Makes the player's record and the guild agree, after a load or a change from another server.
local function checkMembership(player: Player)
	local record = myRecord(player)
	if not record.guild then
		return
	end
	local guild, read = loadGuild(record.guild)
	if guild and guild.members[key(player.UserId)] then
		return
	end
	if not read then
		-- The store didn't answer. Before, this counted as "kicked": the player lost their guild on their
		-- side while the guild still listed them. The next check (or ping) tries again.
		return
	end
	-- Roblox can answer a read from a copy up to 4 seconds old, so a player who just joined may not be in it
	-- yet. Look once more after that before deciding they were removed.
	task.wait(5)
	if myRecord(player).guild ~= record.guild then
		return -- changed meanwhile (they left, or joined another guild)
	end
	guild, read = loadGuild(record.guild)
	if not read or (guild and guild.members[key(player.UserId)]) then
		return
	end
	-- Removed (kicked, or the guild is gone): forget the guild on our side.
	local gone = record.guild
	updateRecord(player.UserId, function(r)
		if r.guild ~= gone then
			return nil
		end
		r.guild = nil
		return r
	end)
end

-- Marks the member as seen and hands on leadership if needed.
local function touchMember(player: Player)
	local guild = myGuild(player)
	if not guild then
		return
	end
	updateGuild(guild.id, function(g)
		local member = g.members[key(player.UserId)]
		if not member then
			return nil
		end
		member.seen = now()
		member.name = player.Name
		fixLeader(g)
		return g
	end)
end

-- Guild points: XP to the guild and coins to the member, capped per member per day.
local function addPoints(player: Player, points: number, flat: boolean?)
	local guild = myGuild(player)
	if not guild or points <= 0 then
		return 0
	end
	local today = Social.day(now())
	local given = 0
	updateRecord(player.UserId, function(r)
		if r.pointsDay ~= today then
			r.pointsDay = today
			r.points = 0
		end
		given = if flat then points else math.min(points, Social.DailyPointCap - r.points)
		if given <= 0 then
			return nil
		end
		if not flat then
			r.points += given
		end
		return r
	end)
	if given <= 0 then
		return 0
	end
	updateGuild(guild.id, function(g)
		local member = g.members[key(player.UserId)]
		if not member then
			return nil
		end
		g.xp += given
		member.xp = (member.xp or 0) + given
		return g
	end)
	return given
end

-- Writes points earned from play (player XP) since the last flush.
local function flushPoints(player: Player, leavingData: any?)
	local data = leavingData or PlayerData.get(player)
	if not data then
		return
	end
	local seen = xpSeen[player]
	xpSeen[player] = data.xp
	if not seen or not myGuild(player) then
		pending[player] = 0
		return
	end
	local total = (pending[player] or 0) + math.max(0, data.xp - seen) / Social.PlayerXpPerPoint
	local whole = math.floor(total)
	pending[player] = total - whole
	if whole > 0 then
		local added, given = pcall(addPoints, player, whole)
		if not added then
			pending[player] = (pending[player] or 0) + whole -- keep them for the next try
			return
		end
		if given > 0 then
			-- The guild already has the XP, so try a few times to give the matching coins.
			for attempt = 1, 3 do
				local paid = pcall(updateRecord, player.UserId, function(r: any): any
					r.coins += given
					return r
				end)
				if paid then
					break
				end
				task.wait(attempt)
			end
		end
	end
end

-- Views for the client ----------------------------------------------------------------------

local function presenceOf(userId: number): any
	local ok, value = pcall(Stores.getPresence, userId)
	if ok and type(value) == "table" and now() - (value.at or 0) < 150 then
		return value
	end
	return nil
end

local function placeOf(userId: number): (string, string?)
	if Players:GetPlayerByUserId(userId) then
		return "here", nil
	end
	local p = presenceOf(userId)
	if p and p.place == game.PlaceId and p.job ~= game.JobId then
		return "online", p.job
	end
	return "offline", nil
end

local function friendList(player: Player): { any }
	local cached = lastList[player]
	if cached and now() - cached.at < 15 then
		return cached.list
	end
	local record = myRecord(player)
	local today = Social.day(now())
	local list, seen = {}, {}
	local function add(userId: number, name: string?, kind: string)
		if seen[userId] or userId == player.UserId then
			return
		end
		local place, job = placeOf(userId)
		if kind == "Roblox" and place == "offline" and not record.friends[key(userId)] then
			return -- only Roblox friends who play Riftfall right now
		end
		seen[userId] = true
		table.insert(list, {
			userId = userId,
			name = name or nameOf(userId),
			kind = kind,
			place = place,
			canJoin = job ~= nil,
			giftSent = record.sent[key(userId)] == today,
		})
	end
	for id in record.friends do
		local userId = tonumber(id)
		if userId then
			add(userId, nil, if robloxFriends[player] and robloxFriends[player][userId] then "Both" else "Game")
		end
	end
	for userId, name in robloxFriends[player] or ({} :: { [number]: string }) do
		add(userId, name, "Roblox")
	end
	local order = { here = 1, online = 2, offline = 3 }
	table.sort(list, function(a, b)
		if a.place ~= b.place then
			return order[a.place] < order[b.place]
		end
		return string.lower(a.name) < string.lower(b.name)
	end)
	-- Only while they're still here: the presence reads above yield, and an entry written after they left
	-- would keep their Player object in memory for the life of the server.
	if records[player] then
		lastList[player] = { at = now(), list = list }
	end
	return list
end

-- The days one friend's unopened gifts were sent. Records from before gifts stacked hold one day as a number.
local function giftDays(kept: any): { number }
	local days, oldest = {}, Social.day(now()) - Social.GiftKeepDays + 1
	for _, day in if type(kept) == "table" then kept else { kept } do
		if type(day) == "number" and day >= oldest then
			table.insert(days, day)
		end
	end
	return days
end

local function giftCount(record: Record): number
	local count = 0
	for _, kept in record.giftsIn do
		count += #giftDays(kept)
	end
	return count
end

-- The join requests that haven't run out (Social.GuildRequestDays).
local function liveRequests(guild: Guild): { [string]: any }
	local live = {}
	for id, request in guild.requests or {} do
		if now() - (request.at or 0) < Social.GuildRequestDays * 86400 then
			live[id] = request
		end
	end
	return live
end

local function guildView(player: Player): any
	local guild = myGuild(player)
	if not guild then
		return nil
	end
	local members = {}
	for id, member in guild.members do
		local userId = tonumber(id) :: number
		local place, job = placeOf(userId)
		table.insert(members, {
			userId = userId,
			name = member.name,
			role = member.role,
			xp = member.xp or 0,
			place = place,
			canJoin = job ~= nil,
			seen = member.seen,
		})
	end
	table.sort(members, function(a, b)
		local ra, rb = Social.RoleRank[a.role] or 1, Social.RoleRank[b.role] or 1
		if ra ~= rb then
			return ra > rb
		end
		return a.xp > b.xp
	end)
	local requests = {}
	for id, request in liveRequests(guild) do
		table.insert(requests, { userId = tonumber(id), name = request.name, at = request.at })
	end
	table.sort(requests, function(a, b)
		return a.at < b.at
	end)
	local level = Social.guildLevel(guild.xp)
	return {
		id = guild.id,
		name = guild.name,
		about = guild.about,
		open = guild.open,
		xp = guild.xp,
		level = level,
		nextXp = Social.nextLevelXp(guild.xp),
		bonus = Social.goldBonus(level),
		members = members,
		requests = requests,
		myRole = role(guild, player.UserId),
	}
end

local partyView: (Player) -> (any, { any }) -- set in the Parties section below

local function state(player: Player): any
	local okParty, party, partyInvites = pcall(partyView, player)
	if not okParty then
		party, partyInvites = nil, {}
	end
	local record = myRecord(player)
	local data = PlayerData.get(player)
	local today = Social.day(now())
	local week = Social.week(now())
	local requests = {}
	for id, at in record.incoming do
		local userId = tonumber(id) :: number
		table.insert(requests, { userId = userId, name = nameOf(userId), at = at })
	end
	table.sort(requests, function(a, b)
		return a.at < b.at
	end)
	local shop = {}
	for _, item in Social.Shop do
		local bought = if record.shopWeek == week then record.bought[item.id] or 0 else 0
		table.insert(shop, { id = item.id, name = item.name, cost = item.cost, left = item.perWeek - bought, perWeek = item.perWeek })
	end
	return {
		level = if data then Rules.playerLevel(data.xp) else 1,
		friends = friendList(player),
		friendCount = (function()
			local n = 0
			for _ in record.friends do
				n += 1
			end
			return n
		end)(),
		requests = requests,
		gifts = giftCount(record),
		giftsLeft = math.max(0, Social.GiftClaimsPerDay - (if record.claimDay == today then record.claimed else 0)),
		coins = record.coins,
		checkedIn = record.checkInDay == today,
		pointsToday = if record.pointsDay == today then record.points else 0,
		guild = guildView(player),
		goals = GuildGoals.viewFor(player), -- guild weekly goals, nil without a guild
		party = party,
		partyInvites = partyInvites,
		shop = shop,
		-- Their button reads "Asked" only while the request still stands.
		appliedTo = if record.applied and now() - (record.appliedAt or 0) < Social.GuildRequestDays * 86400 then record.applied else nil,
		here = (function()
			-- Everyone else in this server, so any player's profile is one tap away.
			local list = {}
			for _, other in Players:GetPlayers() do
				if other ~= player then
					table.insert(list, { userId = other.UserId, name = other.Name, display = other.DisplayName, isFriend = record.friends[key(other.UserId)] ~= nil or (robloxFriends[player] ~= nil and robloxFriends[player][other.UserId] ~= nil), requested = record.outgoing[key(other.UserId)] ~= nil })
				end
			end
			table.sort(list, function(x, y)
				return string.lower(x.name) < string.lower(y.name)
			end)
			return list
		end)(),
	}
end

-- Actions -----------------------------------------------------------------------------------

local actions: { [string]: (Player, any) -> (boolean, any) } = {}

-- Studio's test players (Test > Server and Clients) have user ids below zero, so allow those
-- in Studio only, or nothing that picks a player from a list can be tested there.
local function userIdArg(arg: any): number?
	return SocialChecks.userId(arg, RunService:IsStudio())
end

local function isRobloxFriend(player: Player, userId: number): boolean
	if robloxFriends[player] and robloxFriends[player][userId] then
		return true
	end
	local ok, result = pcall(function()
		return player:IsFriendsWith(userId)
	end)
	return ok and result == true
end

local function isFriend(player: Player, userId: number): boolean
	return myRecord(player).friends[key(userId)] ~= nil or isRobloxFriend(player, userId)
end

-- The last state each player was sent, handed back when a "state" request is refused (too many,
-- or another request still running) so the menu keeps what it showed.
local lastState: { [Player]: any } = {}

actions.state = function(player)
	local s = state(player)
	if records[player] then -- not after they left (state() yields)
		lastState[player] = s
	end
	return true, s
end

actions.refresh = function(player)
	lastList[player] = nil
	local ok, fresh = pcall(Stores.getSocial, player.UserId)
	-- records[player] again after the read: if they left meanwhile, putting it back would make the
	-- presence loop below report them online in this server for as long as it runs.
	if ok and records[player] then
		records[player] = fill(fresh)
	end
	checkMembership(player)
	return true, state(player)
end

-- Sends a friend request, by user id (from a list) or by username (typed).
actions.addFriend = function(player, arg)
	local target = userIdArg(arg)
	if not target and type(arg) == "string" and #arg >= 3 and #arg <= 20 then
		-- Someone in this server with that name first: no web lookup, and it finds Studio's
		-- test players, whose names belong to real accounts elsewhere.
		for _, other in Players:GetPlayers() do
			if string.lower(other.Name) == string.lower(arg) then
				target = other.UserId
				break
			end
		end
	end
	if not target and type(arg) == "string" and #arg >= 3 and #arg <= 20 then
		local ok, id = pcall(function()
			return Players:GetUserIdFromNameAsync(arg)
		end)
		target = if ok then id else nil
		if not target then
			return false, "No Roblox player has that name"
		end
	end
	if not target then
		return false, "Pick a player"
	end
	if target == player.UserId then
		return false, "That's you!"
	end
	local record = myRecord(player)
	if record.friends[key(target)] then
		return false, "You're already friends"
	end
	if isRobloxFriend(player, target) then
		return false, "You're already friends on Roblox"
	end
	local count = 0
	for _ in record.friends do
		count += 1
	end
	if count >= Social.MaxFriends then
		return false, `Your friend list is full ({Social.MaxFriends})`
	end
	-- If they already asked us, this accepts their request instead.
	if record.incoming[key(target)] then
		return actions.accept(player, target)
	end

	local result = "sent"
	updateRecord(target, function(r)
		if r.friends[key(player.UserId)] then
			result = "already"
			return nil
		end
		local waiting = 0
		for _ in r.incoming do
			waiting += 1
		end
		if waiting >= Social.MaxRequests and not r.incoming[key(player.UserId)] then
			result = "full"
			return nil
		end
		r.incoming[key(player.UserId)] = now()
		return r
	end)
	if result == "full" then
		return false, "They have too many requests waiting"
	end
	updateRecord(player.UserId, function(r)
		if result == "already" then
			r.friends[key(target)] = now()
		else
			r.outgoing[key(target)] = now()
			-- Keep only the newest requests sent, so the record can't grow without end.
			local count, oldest, oldestAt = 0, nil, math.huge
			for id, at in r.outgoing do
				count += 1
				if at < oldestAt then
					oldest, oldestAt = id, at
				end
			end
			if count > Social.MaxFriends and oldest then
				r.outgoing[oldest] = nil
			end
		end
		return r
	end)
	ping(target)
	return true, if result == "already" then "You're friends now" else `Request sent to {nameOf(target)}`
end

actions.accept = function(player, arg)
	local from = userIdArg(arg)
	if not from then
		return false, "Pick a request"
	end
	local ok, full = false, false
	updateRecord(player.UserId, function(r)
		if not r.incoming[key(from)] then
			return nil
		end
		local count = 0
		for _ in r.friends do
			count += 1
		end
		full = count >= Social.MaxFriends
		if full then
			return nil
		end
		r.incoming[key(from)] = nil
		r.outgoing[key(from)] = nil
		r.friends[key(from)] = now()
		ok = true
		return r
	end)
	if full then
		return false, `Your friend list is full ({Social.MaxFriends})`
	end
	if not ok then
		return false, "That request is gone"
	end
	-- The sender's list has the same cap. Before, only the accepting side was checked, so a player could
	-- send many requests near the cap and end with far more friends than allowed.
	local theirsFull = false
	updateRecord(from, function(r)
		theirsFull = false
		if not r.friends[key(player.UserId)] then
			local count = 0
			for _ in r.friends do
				count += 1
			end
			if count >= Social.MaxFriends then
				theirsFull = true
				r.outgoing[key(player.UserId)] = nil
				return r
			end
		end
		r.outgoing[key(player.UserId)] = nil
		r.incoming[key(player.UserId)] = nil
		r.friends[key(player.UserId)] = now()
		return r
	end)
	if theirsFull then
		updateRecord(player.UserId, function(r)
			if not r.friends[key(from)] then
				return nil
			end
			r.friends[key(from)] = nil -- take the half-made friendship back
			return r
		end)
		lastList[player] = nil
		ping(from)
		return false, `{nameOf(from)}'s friend list is full`
	end
	lastList[player] = nil
	ping(from)
	return true, `You and {nameOf(from)} are friends`
end

actions.decline = function(player, arg)
	local from = userIdArg(arg)
	if not from then
		return false, "Pick a request"
	end
	local had = false
	updateRecord(player.UserId, function(r)
		had = r.incoming[key(from)] ~= nil
		if not had then
			return nil
		end
		r.incoming[key(from)] = nil
		return r
	end)
	-- Nothing to decline: stop here, so a made-up id costs no more store calls and no fresh state.
	if not had then
		return false, "That request is gone"
	end
	updateRecord(from, function(r)
		if not r.outgoing[key(player.UserId)] then
			return nil
		end
		r.outgoing[key(player.UserId)] = nil
		return r
	end)
	return true, nil
end

actions.unfriend = function(player, arg)
	local other = userIdArg(arg)
	if not other then
		return false, "Pick a friend"
	end
	local had = false
	updateRecord(player.UserId, function(r)
		had = r.friends[key(other)] ~= nil
		if not had then
			return nil
		end
		r.friends[key(other)] = nil
		-- Today's gift mark stays (it is cleared tomorrow anyway). Before, removing it let a player gift,
		-- unfriend and gift again, many times a day.
		return r
	end)
	if not had then
		return false, "They're not on your friend list"
	end
	updateRecord(other, function(r)
		if not r.friends[key(player.UserId)] then
			return nil
		end
		r.friends[key(player.UserId)] = nil
		return r
	end)
	lastList[player] = nil
	ping(other)
	return true, "Removed"
end

local function sendGift(player: Player, target: number): boolean
	local today = Social.day(now())
	local okToSend = false
	updateRecord(player.UserId, function(r)
		if r.sent[key(target)] == today then
			return nil
		end
		-- Forget gifts from earlier days so the list stays small.
		for id, day in r.sent do
			if day ~= today then
				r.sent[id] = nil
			end
		end
		r.sent[key(target)] = today
		okToSend = true
		return r
	end)
	if not okToSend then
		return false
	end
	local delivered, err = pcall(updateRecord, target, function(r: any): any
		-- Unopened gifts from earlier days stay, one a day, until they are GiftKeepDays old.
		local from = key(player.UserId)
		local days = giftDays(r.giftsIn[from])
		if not table.find(days, today) then
			table.insert(days, today)
		end
		r.giftsIn[from] = days
		return r
	end)
	if not delivered then
		-- Before, a failed write here left the gift marked as sent but never received, and the sender
		-- couldn't send it again until tomorrow. Take the mark back so they can retry.
		pcall(updateRecord, player.UserId, function(r: any): any
			if r.sent[key(target)] ~= today then
				return nil
			end
			r.sent[key(target)] = nil
			return r
		end)
		error(err, 0)
	end
	ping(target)
	return true
end

actions.gift = function(player, arg)
	local target = userIdArg(arg)
	if not target or not isFriend(player, target) then
		return false, "You can only send gifts to friends"
	end
	if not sendGift(player, target) then
		return false, "Already sent one today"
	end
	lastList[player] = nil
	return true, `Sent {Social.GiftGold} gold to {nameOf(target)}`
end

actions.giftAll = function(player)
	local sent, stopped = 0, false
	for _, friend in friendList(player) do
		if not friend.giftSent then
			-- Two writes per gift, and up to 200 friends: stop while the server still has write budget
			-- left for saves, instead of using it all up (the rest can be sent with another tap).
			if not Stores.canWrite() then
				stopped = true
				break
			end
			local ok, gave = pcall(sendGift, player, friend.userId)
			if not ok then
				stopped = true
				break
			end
			if gave then
				sent += 1
			end
		end
	end
	lastList[player] = nil
	if stopped then
		return sent > 0, `Sent {sent} gift{if sent == 1 then "" else "s"}, try again in a minute for the rest`
	end
	return true, if sent > 0 then `Sent {sent} gift{if sent == 1 then "" else "s"}` else "No one left to send to today"
end

actions.claimGifts = function(player)
	local data = PlayerData.get(player)
	if not data then
		return false, "Still loading"
	end
	local today = Social.day(now())
	local opened = 0
	local openedIds: { [string]: { number } } = {}
	updateRecord(player.UserId, function(r)
		opened = 0
		openedIds = {}
		if r.claimDay ~= today then
			r.claimDay = today
			r.claimed = 0
		end
		for id, kept in r.giftsIn do
			local days, taken = giftDays(kept), {}
			while #days > 0 and r.claimed < Social.GiftClaimsPerDay do -- the oldest first
				table.insert(taken, table.remove(days, 1) :: number)
				r.claimed += 1
				opened += 1
			end
			r.giftsIn[id] = if #days > 0 then days else nil
			if #taken > 0 then
				openedIds[id] = taken
			end
		end
		return r
	end)
	if opened == 0 then
		return false, "No gifts to open"
	end
	if PlayerData.get(player) ~= data then
		-- They left (or the save closed) while the gifts were being opened: put the gifts back for next time,
		-- instead of adding the gold to a save that is no longer kept.
		pcall(updateRecord, player.UserId, function(r: any): any
			for id, taken in openedIds do
				for _, day in giftDays(r.giftsIn[id]) do
					if not table.find(taken, day) then
						table.insert(taken, day)
					end
				end
				r.giftsIn[id] = taken
			end
			if r.claimDay == today then
				r.claimed = math.max(0, r.claimed - opened)
			end
			return r
		end)
		return false, "Still loading"
	end
	data.gold += opened * Social.GiftGold
	Analytics:earned(player, data, "gold", opened * Social.GiftGold, "Gameplay", "friendGift")
	return true, `+{opened * Social.GiftGold} gold from {opened} gift{if opened == 1 then "" else "s"}`
end

-- Finds a player by username: someone in this server first, then Roblox.
local function userIdFromName(name: any): number?
	if type(name) ~= "string" or #name < 3 or #name > 20 then
		return nil
	end
	for _, other in Players:GetPlayers() do
		if string.lower(other.Name) == string.lower(name) then
			return other.UserId
		end
	end
	local ok, id = pcall(function()
		return Players:GetUserIdFromNameAsync(name)
	end)
	return if ok then id else nil
end

-- Anyone's profile: by user id (from a list) or by username (typed). Players in this server are read
-- live; others from the card their last server saved (players who never played have none).
actions.profile = function(player, arg)
	local target = userIdArg(arg) or userIdFromName(arg)
	if not target then
		return false, "Pick a player"
	end
	local other = Players:GetPlayerByUserId(target)
	local result, guildId
	if other then
		result = card(other)
		guildId = if records[other] then records[other].guild else nil
	else
		local ok, record = pcall(Stores.getSocial, target)
		if ok and record then
			result = if record.card and record.card.name then record.card else nil
			guildId = record.guild
		end
	end
	if not result then
		return false, "No profile yet"
	end
	local guild = if guildId then guilds[guildId] or loadGuild(guildId) else nil
	result.userId = target
	result.guild = if guild then guild.name else nil
	result.isFriend = isFriend(player, target)
	return true, result
end

actions.join = function(player, arg)
	local target = userIdArg(arg)
	if not target then
		return false, "Pick a player"
	end
	local guild = myGuild(player)
	if not isFriend(player, target) and not (guild and guild.members[key(target)]) then
		return false, "You can only join friends and guildmates"
	end
	local p = presenceOf(target)
	if not p or p.place ~= game.PlaceId or p.job == game.JobId then
		return false, "They're not in another server right now"
	end
	if RunService:IsStudio() then
		return false, "Joining servers doesn't work in Studio"
	end
	local ok, err = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, p.job, player)
	end)
	return ok, if ok then "Joining..." else "Couldn't join: " .. tostring(err)
end

-- Guild actions -------------------------------------------------------------------------------

local function filterText(text: string, userId: number): string?
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

local ALREADY_IN = "Already in a guild"

-- Puts the player in a guild: their record first (so they can't be in two), then the guild.
local function enterGuild(userId: number, name: string, id: string, asRole: string): (boolean, string?)
	local claimed = false
	local applied: string?, inOther = nil, false
	updateRecord(userId, function(r)
		inOther = r.guild ~= nil and r.guild ~= id
		if inOther then
			return nil
		end
		applied = r.applied
		r.guild = id
		r.applied = nil
		claimed = true
		return r
	end)
	if not claimed then
		return false, if inOther then ALREADY_IN else "Couldn't join, try again"
	end
	local full = false
	local wrote, guild = pcall(updateGuild, id, function(g: any): any
		g.requests = g.requests or {}
		g.requests[key(userId)] = nil
		if g.members[key(userId)] then
			return g
		end
		if memberCount(g) >= Social.GuildMaxMembers then
			full = true
			return nil
		end
		g.members[key(userId)] = { name = name, role = asRole, joined = now(), seen = now(), xp = 0 }
		return g
	end)
	if not wrote or not guild then
		-- Undo the claim on the record, also when the guild write failed (before, a store error left the
		-- record pointing at a guild that never added them).
		pcall(updateRecord, userId, function(r: any): any
			if r.guild ~= id then
				return nil
			end
			r.guild = nil
			r.applied = applied -- their request still stands
			return r
		end)
		if not wrote then
			return false, "Couldn't join, try again"
		end
		return false, if full then "That guild is full" else "That guild no longer exists"
	end
	-- A membership check on another server can run between the two writes, see the record's guild
	-- without them in it yet, and clear the record. Set it again, so they aren't left in the guild's
	-- member list with no guild of their own (audit, 2026-12-19).
	local elsewhere = false
	pcall(updateRecord, userId, function(r: any): any
		elsewhere = r.guild ~= nil and r.guild ~= id
		if r.guild ~= nil then
			return nil
		end
		r.guild = id
		r.applied = nil
		return r
	end)
	if elsewhere then
		pcall(updateGuild, id, function(g)
			g.members[key(userId)] = nil
			return g
		end)
		return false, "Already in a guild"
	end
	return true, nil
end

actions.browse = function(player)
	local ok, list = pcall(Stores.topGuilds, 50)
	if not ok then
		return false, "Couldn't load guilds, try again soon"
	end
	return true, list
end

actions.search = function(player, arg)
	if type(arg) ~= "string" then
		return false, "Type a guild name"
	end
	local name = Social.cleanName(arg)
	if not name then
		return false, "No guild has that name"
	end
	local ok, id = pcall(Stores.findName, name)
	local guild = if ok and id then loadGuild(id) else nil
	if not guild then
		return false, "No guild has that name"
	end
	return true, { summary(guild) }
end

actions.createGuild = function(player, arg)
	local data = PlayerData.get(player)
	if not data then
		return false, "Still loading"
	end
	if Rules.playerLevel(data.xp) < Social.GuildCreateLevel then
		return false, `Reach player level {Social.GuildCreateLevel} to start a guild`
	end
	if myRecord(player).guild then
		return false, "Leave your guild first"
	end
	if type(arg) ~= "table" or type(arg.name) ~= "string" then
		return false, "Pick a name"
	end
	local name, problem = Social.cleanName(arg.name)
	if not name then
		return false, problem
	end
	local filtered = filterText(name, player.UserId)
	if not filtered or filtered ~= name then
		return false, "That name isn't allowed"
	end
	local about = ""
	if type(arg.about) == "string" and arg.about ~= "" then
		about = filterText(cutText(arg.about, Social.GuildAboutMax), player.UserId) or ""
	end
	local id = string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 16)
	if not Stores.claimName(name, id) then
		return false, "Another guild has that name"
	end
	-- Store errors below must not leave the name claimed by a guild that was never made.
	local okCreate, created = pcall(Stores.updateGuild, id, function(old: any): any
		if old ~= nil then
			return nil
		end
		return {
			id = id,
			name = name,
			about = about,
			open = arg.open ~= false,
			created = now(),
			xp = 0,
			members = {},
			requests = {},
		}
	end)
	if not okCreate or not created then
		pcall(Stores.removeGuild, id)
		pcall(Stores.freeName, name)
		return false, "Couldn't create it, try again"
	end
	local okEnter, ok, err = pcall(enterGuild, player.UserId, player.Name, id, "Leader")
	if not okEnter or not ok then
		pcall(Stores.removeGuild, id)
		pcall(Stores.freeName, name)
		return false, if okEnter then err else "Couldn't create it, try again"
	end
	return true, `{name} is open for members!`
end

actions.joinGuild = function(player, arg)
	if type(arg) ~= "string" then
		return false, "Pick a guild"
	end
	if myRecord(player).guild then
		return false, "Leave your guild first"
	end
	local guild = loadGuild(arg)
	if not guild then
		return false, "That guild no longer exists"
	end
	if guild.open then
		local ok, err = enterGuild(player.UserId, player.Name, guild.id, "Member")
		if ok then
			pingGuild(guild.id)
			return true, `Welcome to {guild.name}!`
		end
		return false, err
	end
	local result = "sent"
	updateGuild(guild.id, function(g)
		g.requests = g.requests or {}
		g.requests = liveRequests(g) -- old requests don't keep the list full
		local count = 0
		for _ in g.requests do
			count += 1
		end
		if count >= Social.GuildMaxRequests and not g.requests[key(player.UserId)] then
			result = "full"
			return nil
		end
		g.requests[key(player.UserId)] = { name = player.Name, at = now() }
		return g
	end)
	if result == "full" then
		return false, "That guild has too many requests waiting"
	end
	updateRecord(player.UserId, function(r)
		r.applied = guild.id
		r.appliedAt = now()
		return r
	end)
	pingGuild(guild.id)
	return true, `Asked to join {guild.name}`
end

-- True if the member holds at least this role in the guild as given (use it on the stored copy inside a
-- write, or on a fresh read: this server's cached copy can be out of date).
local function hasRank(g: Guild, userId: number, minimum: string): boolean
	local m = g.members[key(userId)]
	return m ~= nil and (Social.RoleRank[m.role or ""] or 0) >= Social.RoleRank[minimum]
end

local function needRole(player: Player, minimum: string): (Guild?, string?)
	local guild = myGuild(player)
	if not guild then
		return nil, "You're not in a guild"
	end
	local mine = role(guild, player.UserId)
	if (Social.RoleRank[mine or ""] or 0) < Social.RoleRank[minimum] then
		return nil, `Only the {if minimum == "Leader" then "leader" else "leader and officers"} can do that`
	end
	return guild, nil
end

actions.acceptMember = function(player, arg)
	local guild, problem = needRole(player, "Officer")
	local target = userIdArg(arg)
	if not guild or not target then
		return false, problem or "Pick a request"
	end
	-- Check the role on a fresh read: a demotion on another server may not have reached this one yet.
	local stored, read = loadGuild(guild.id)
	if not read or not stored then
		return false, "Couldn't reach the guild, try again"
	end
	guild = stored
	if not hasRank(stored, player.UserId, "Officer") then
		return false, "Only the leader and officers can do that"
	end
	local request = liveRequests(guild)[key(target)]
	if not request then
		return false, "That request is gone"
	end
	local ok, err = enterGuild(target, request.name or nameOf(target), guild.id, "Member")
	if not ok then
		-- Only a player who joined another guild loses the request. When this one is full or the save failed, it
		-- stays, so the officer can try again.
		if err == ALREADY_IN then
			updateGuild(guild.id, function(g)
				if g.requests then
					g.requests[key(target)] = nil
				end
				return g
			end)
		end
		return false, err
	end
	ping(target)
	pingGuild(guild.id)
	return true, `{request.name} joined`
end

actions.declineMember = function(player, arg)
	local guild, problem = needRole(player, "Officer")
	local target = userIdArg(arg)
	if not guild or not target then
		return false, problem or "Pick a request"
	end
	local allowed = true
	updateGuild(guild.id, function(g)
		allowed = hasRank(g, player.UserId, "Officer") -- checked on the stored copy
		if not allowed then
			return nil
		end
		if g.requests then
			g.requests[key(target)] = nil
		end
		return g
	end)
	if not allowed then
		return false, "Only the leader and officers can do that"
	end
	pcall(updateRecord, target, function(r: any): any
		if r.applied ~= guild.id then
			return nil
		end
		r.applied = nil
		return r
	end)
	ping(target)
	return true, nil
end

-- `allowed`, if given, is checked against the guild as stored right now; when it says no, nothing
-- changes and this returns false.
local function removeMember(id: string, userId: number, allowed: ((Guild) -> boolean)?): boolean
	local emptied, refused = false, false
	local result = updateGuild(id, function(g)
		refused = allowed ~= nil and not allowed(g)
		if refused then
			return nil
		end
		g.members[key(userId)] = nil
		if memberCount(g) == 0 then
			emptied = true
		else
			fixLeader(g)
			-- Nobody left as leader (the leader just left): the next in line takes over.
			local hasLeader = false
			for _, m in g.members do
				if m.role == "Leader" then
					hasLeader = true
				end
			end
			if not hasLeader then
				local best, bestRank, bestJoined = nil, 0, math.huge
				for mid, m in g.members do
					local rank = Social.RoleRank[m.role] or 1
					if rank > bestRank or (rank == bestRank and m.joined < bestJoined) then
						best, bestRank, bestJoined = mid, rank, m.joined
					end
				end
				if best then
					g.members[best].role = "Leader"
				end
			end
		end
		return g
	end)
	if emptied and result then
		pcall(Stores.removeGuild, id)
		pcall(Stores.freeName, result.name)
		pcall(Stores.indexGuild, id, nil, 0)
		pcall(Stores.clearChat, id)
		guilds[id] = nil
	end
	if refused then
		return false
	end
	updateRecord(userId, function(r)
		if r.guild ~= id then
			return nil
		end
		r.guild = nil
		return r
	end)
	return true
end

actions.leaveGuild = function(player)
	local guild = myGuild(player)
	if not guild then
		return false, "You're not in a guild"
	end
	removeMember(guild.id, player.UserId)
	pingGuild(guild.id)
	return true, `You left {guild.name}`
end

actions.kick = function(player, arg)
	local guild, problem = needRole(player, "Officer")
	local target = userIdArg(arg)
	if not guild or not target then
		return false, problem or "Pick a member"
	end
	local theirs = role(guild, target)
	if not theirs then
		return false, "They're not in the guild"
	end
	if Social.RoleRank[theirs] >= Social.RoleRank[role(guild, player.UserId) :: string] then
		return false, "You can only remove members below you"
	end
	-- Check the roles again inside the write: this server's copy of the guild can be out of date.
	local removed = removeMember(guild.id, target, function(g)
		return SocialChecks.canKick(g, player.UserId, target, Social.RoleRank)
	end)
	if not removed then
		return false, "You can only remove members below you"
	end
	ping(target)
	pingGuild(guild.id)
	return true, "Removed from the guild"
end

local function setRole(player: Player, target: number?, newRole: string): (boolean, any)
	local guild, problem = needRole(player, "Leader")
	if not guild or not target then
		return false, problem or "Pick a member"
	end
	if target == player.UserId or not role(guild, target) then
		return false, "Pick another member"
	end
	local problemText: string? = nil
	updateGuild(guild.id, function(g)
		problemText = nil
		if not hasRank(g, player.UserId, "Leader") then
			problemText = "Only the leader can do that" -- this server's copy was out of date
			return nil
		end
		local member = g.members[key(target)]
		if not member then
			problemText = "They're not in the guild"
			return nil
		end
		if newRole == "Officer" then
			local officers = 0
			for _, m in g.members do
				if m.role == "Officer" then
					officers += 1
				end
			end
			if officers >= Social.GuildMaxOfficers then
				problemText = `A guild can have {Social.GuildMaxOfficers} officers`
				return nil
			end
		end
		if newRole == "Leader" then
			-- The old leader becomes an officer if there is room (the new leader's own officer place counts as free).
			local officers = 0
			for id, m in g.members do
				if m.role == "Officer" and id ~= key(target) then
					officers += 1
				end
			end
			g.members[key(player.UserId)].role = if officers < Social.GuildMaxOfficers then "Officer" else "Member"
		end
		member.role = newRole
		return g
	end)
	if problemText then
		return false, problemText
	end
	pingGuild(guild.id)
	return true, nil
end

actions.promote = function(player, arg)
	return setRole(player, userIdArg(arg), "Officer")
end

actions.demote = function(player, arg)
	return setRole(player, userIdArg(arg), "Member")
end

actions.makeLeader = function(player, arg)
	return setRole(player, userIdArg(arg), "Leader")
end

actions.editGuild = function(player, arg)
	local guild, problem = needRole(player, "Leader")
	if not guild or type(arg) ~= "table" then
		return false, problem or "Nothing to change"
	end
	local about: string? = nil
	if type(arg.about) == "string" then
		about = if arg.about == "" then "" else filterText(cutText(arg.about, Social.GuildAboutMax), player.UserId)
		if not about then
			return false, "Couldn't check that text, try again"
		end
	end
	local allowed = true
	updateGuild(guild.id, function(g)
		allowed = hasRank(g, player.UserId, "Leader") -- checked on the stored copy
		if not allowed then
			return nil
		end
		if about then
			g.about = about
		end
		if type(arg.open) == "boolean" then
			g.open = arg.open
		end
		return g
	end)
	if not allowed then
		return false, "Only the leader can do that"
	end
	pingGuild(guild.id)
	return true, nil
end

actions.checkIn = function(player)
	local myGuildNow = myGuild(player)
	if not myGuildNow then
		return false, "Join a guild first"
	end
	local guildId = myGuildNow.id -- read before the write below yields: a kick meanwhile would make myGuild nil
	local today = Social.day(now())
	local fresh = false
	updateRecord(player.UserId, function(r)
		if r.checkInDay == today then
			return nil
		end
		r.checkInDay = today
		r.coins += Social.CheckInCoins
		fresh = true
		return r
	end)
	if not fresh then
		return false, "Already checked in today"
	end
	addPoints(player, Social.CheckInXp, true)
	-- Not myGuild(player) again: addPoints yields, and a kick on another server meanwhile made it nil.
	pingGuild(guildId)
	return true, `+{Social.CheckInCoins} guild coins, +{Social.CheckInXp} guild XP`
end

actions.buy = function(player, arg)
	local item = if type(arg) == "string" then Social.shopItem(arg) else nil
	local data = PlayerData.get(player)
	if not item or not data then
		return false, "Pick an item"
	end
	if not myGuild(player) then
		return false, "Join a guild to use the guild shop"
	end
	local week = Social.week(now())
	local problemText: string? = nil
	updateRecord(player.UserId, function(r)
		problemText = nil
		if r.shopWeek ~= week then
			r.shopWeek = week
			r.bought = {}
		end
		if (r.bought[item.id] or 0) >= item.perWeek then
			problemText = "Sold out until next week"
			return nil
		end
		if r.coins < item.cost then
			problemText = "Not enough guild coins"
			return nil
		end
		r.coins -= item.cost
		r.bought[item.id] = (r.bought[item.id] or 0) + 1
		return r
	end)
	if problemText then
		return false, problemText
	end
	if PlayerData.get(player) ~= data then
		-- They left (their save closed) while the coins were spent: give the coins back instead of paying
		-- into a save that won't be written again.
		pcall(updateRecord, player.UserId, function(r: any): any
			r.coins += item.cost
			if r.shopWeek == week and (r.bought[item.id] or 0) > 0 then
				r.bought[item.id] -= 1
			end
			return r
		end)
		return false, "Something went wrong, try again"
	end
	data.gold += item.gold or 0
	Analytics:earned(player, data, "gold", item.gold, "Shop", "guild_" .. item.id)
	data.cores += item.cores or 0
	return true, `Bought {item.name}`
end

actions.chatHistory = function(player)
	local guild = myGuild(player)
	if not guild then
		return false, "You're not in a guild"
	end
	local ok, list = pcall(Stores.getChat, guild.id)
	-- Only preset lines are shown; anything else in an old history is dropped.
	local shown = {}
	for _, m in if ok then list else {} :: { any } do
		if type(m) == "table" and Social.chatPreset(m.p) then
			table.insert(shown, m)
		end
	end
	return true, { messages = shown }
end

actions.chat = function(player, arg)
	local guild = myGuild(player)
	if not guild then
		return false, "You're not in a guild"
	end
	-- Preset lines only (Earl, 2026-12-18): arg is a preset id, never typed text.
	local text = Social.chatPreset(arg)
	if not text then
		return false, nil
	end
	if os.clock() - (lastChat[player] or -100) < Social.ChatCooldown then
		return false, "Slow down a little"
	end
	lastChat[player] = os.clock()
	local message = { u = player.UserId, n = player.Name, p = arg, t = text, at = now() }
	pcall(Stores.addChat, guild.id, message, Social.ChatKeep)
	Stores.broadcast({ k = "chat", g = guild.id, m = message })
	return true, nil
end

-- Guild weekly goals: adds the "guildGoals" and "claimGuildGoal" actions (see GuildGoals.luau).
GuildGoals.attach(actions, { guild = myGuild, updateGuild = updateGuild, updateRecord = updateRecord, pingGuild = pingGuild })

-- Parties ---------------------------------------------------------------------------------------
-- Earl, 2026-12-19: "Session party, follow leader". Up to Social.PartyMax friends or guildmates.
-- Nothing is saved: a party lives in MemoryStore and ends when its leader leaves the game (a leader
-- who is only changing server has Social.PartyGraceSeconds to show up again). When the leader is in
-- another server, members get a Follow button.

local function partyGone(party: any): boolean
	return type(party) ~= "table" or (party.leaderAway ~= nil and now() - party.leaderAway > Social.PartyGraceSeconds)
end

local function partyCount(party: any): number
	local n = 0
	for _ in party.members do
		n += 1
	end
	return n
end

local function partyIdOf(userId: number): string?
	local ok, id = pcall(Stores.getParty, "U", key(userId))
	return if ok and type(id) == "string" then id else nil
end

-- Tells every server with a member (or the given extra users) to redraw.
local function pingParty(party: any, extra: { number }?)
	local users = {}
	if type(party) == "table" then
		for id in party.members do
			table.insert(users, tonumber(id))
		end
	end
	for _, userId in extra or ({} :: { number }) do
		table.insert(users, userId)
	end
	Stores.broadcast({ k = "party", users = users })
end

local function clearMembership(userId: number, partyId: string)
	pcall(Stores.updateParty, "U", key(userId), function(old)
		return if old == partyId then false else nil
	end)
end

local function endParty(partyId: string, party: any)
	pcall(Stores.updateParty, "P", partyId, function()
		return false
	end)
	for id in party.members do
		clearMembership(tonumber(id) :: number, partyId)
	end
	pingParty(party)
end

-- The player's party (nil if none). Cleans up an ended party it finds.
local function partyOf(userId: number): (string?, any)
	local id = partyIdOf(userId)
	if not id then
		return nil, nil
	end
	local ok, party = pcall(Stores.getParty, "P", id)
	if not ok then
		return nil, nil
	end
	if party == nil or type(party) ~= "table" or not party.members[key(userId)] then
		clearMembership(userId, id)
		return nil, nil
	end
	if partyGone(party) then
		endParty(id, party)
		return nil, nil
	end
	return id, party
end

partyView = function(player: Player): (any, { any })
	local invites = {}
	local okInv, inv = pcall(Stores.getParty, "I", key(player.UserId))
	if okInv and type(inv) == "table" then
		for id, invite in inv do
			if now() - (invite.at or 0) < Social.PartyInviteSeconds then
				-- Hide invites to parties that have already ended.
				local okP, invited = pcall(Stores.getParty, "P", id)
				if not okP or not partyGone(invited) then
					table.insert(invites, { id = id, from = invite.from, fromId = invite.fromId, at = invite.at })
				end
			end
		end
	end
	table.sort(invites, function(a, b)
		return a.at < b.at
	end)
	local id, party = partyOf(player.UserId)
	if not id then
		return nil, invites
	end
	local members = {}
	for uid, member in party.members do
		local userId = tonumber(uid) :: number
		local place, job = placeOf(userId)
		table.insert(members, {
			userId = userId,
			name = member.name,
			isLeader = userId == party.leader,
			place = place,
			canJoin = job ~= nil,
			joined = member.joined or 0,
		})
	end
	table.sort(members, function(a, b)
		if a.isLeader ~= b.isLeader then
			return a.isLeader
		end
		return a.joined < b.joined
	end)
	local leaderHere = Players:GetPlayerByUserId(party.leader) ~= nil
	return {
		id = id,
		leader = party.leader,
		isLeader = party.leader == player.UserId,
		members = members,
		max = Social.PartyMax,
		leaderMoving = party.leaderAway ~= nil,
		canFollow = not leaderHere and party.leaderAway == nil and party.job ~= nil and party.job ~= game.JobId and party.place == game.PlaceId,
	}, invites
end

local function canInvite(player: Player, userId: number): boolean
	if isFriend(player, userId) then
		return true
	end
	local guild = myGuild(player)
	return guild ~= nil and guild.members[key(userId)] ~= nil
end

actions.partyInvite = function(player, arg)
	local target = userIdArg(arg)
	if not target or target == player.UserId then
		return false, "Pick a player"
	end
	if not canInvite(player, target) then
		return false, "You can invite friends and guildmates"
	end
	local id, party = partyOf(player.UserId)
	if id and party.leader ~= player.UserId then
		return false, "Only the party leader can invite"
	end
	if id and party.members[key(target)] then
		return false, "They're already in your party"
	end
	if id and partyCount(party) >= Social.PartyMax then
		return false, `A party holds {Social.PartyMax} players`
	end
	if not id then
		-- Start a party with the player as leader.
		id = string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 16)
		party = {
			id = id,
			leader = player.UserId,
			members = { [key(player.UserId)] = { name = player.Name, joined = now() } },
			job = game.JobId,
			place = game.PlaceId,
			created = now(),
		}
		Stores.updateParty("P", id :: string, function()
			return party
		end)
		Stores.updateParty("U", key(player.UserId), function()
			return id
		end)
	end
	Stores.updateParty("I", key(target), function(old)
		local list = if type(old) == "table" then old else {}
		for pid, invite in list do
			if now() - (invite.at or 0) >= Social.PartyInviteSeconds then
				list[pid] = nil
			end
		end
		list[id :: string] = { from = player.Name, fromId = player.UserId, at = now() }
		return list
	end)
	ping(target)
	return true, `Party invite sent to {nameOf(target)}`
end

local function dropInvite(userId: number, partyId: string)
	pcall(Stores.updateParty, "I", key(userId), function(old: any): any
		if type(old) ~= "table" or not old[partyId] then
			return nil
		end
		old[partyId] = nil
		return if next(old) then old else false
	end)
end

actions.partyAccept = function(player, arg)
	if type(arg) ~= "string" then
		return false, "Pick an invite"
	end
	local inv = Stores.getParty("I", key(player.UserId))
	local invite = if type(inv) == "table" then inv[arg] else nil
	if not invite or now() - (invite.at or 0) >= Social.PartyInviteSeconds then
		dropInvite(player.UserId, arg)
		return false, "That invite ran out"
	end
	local current = partyOf(player.UserId)
	if current and current ~= arg then
		-- Keep the invite: they can leave their party and then join this one.
		return false, "Leave your party first"
	end
	dropInvite(player.UserId, arg)
	if current == arg then
		return false, "You're already in that party"
	end
	local problem: string? = nil
	local party = Stores.updateParty("P", arg, function(old)
		problem = nil
		if partyGone(old) then
			problem = "That party has ended"
			return nil
		end
		if partyCount(old) >= Social.PartyMax then
			problem = "That party is full"
			return nil
		end
		old.members[key(player.UserId)] = { name = player.Name, joined = now() }
		return old
	end)
	if problem or not party then
		return false, problem or "That party has ended"
	end
	Stores.updateParty("U", key(player.UserId), function()
		return arg
	end)
	pingParty(party)
	local leader = party.members[key(party.leader)]
	return true, `You joined {if leader then leader.name else "the"}'s party`
end

actions.partyDecline = function(player, arg)
	if type(arg) == "string" then
		dropInvite(player.UserId, arg)
	end
	return true, nil
end

-- Takes a member out. A leaving leader hands the party to the member who joined first, of those still playing.
local function leaveParty(userId: number, partyId: string)
	local ended = false
	local party = Stores.updateParty("P", partyId, function(old)
		if type(old) ~= "table" or not old.members[key(userId)] then
			return nil
		end
		old.members[key(userId)] = nil
		if partyCount(old) <= 1 then
			ended = true
			return old -- ended below, so the last member is cleared too
		end
		if old.leader == userId then
			local nextLeader, first, firstAway = nil, math.huge, true
			for id, member in old.members do
				local away, joined = member.away ~= nil, member.joined or 0
				if nextLeader == nil or (firstAway and not away) or (away == firstAway and joined < first) then
					nextLeader, first, firstAway = tonumber(id), joined, away
				end
			end
			old.leader = nextLeader
			old.leaderAway = if nextLeader and firstAway then old.members[key(nextLeader)].away else nil
			old.job = nil -- set below from where the new leader is
		end
		return old
	end)
	clearMembership(userId, partyId)
	if ended and party then
		endParty(partyId, party)
		return
	end
	if party and party.job == nil then
		local here = Players:GetPlayerByUserId(party.leader) ~= nil
		local p = if here then { job = game.JobId, place = game.PlaceId } else presenceOf(party.leader)
		if p then
			party = Stores.updateParty("P", partyId, function(old)
				if type(old) ~= "table" or old.leader ~= party.leader then
					return nil
				end
				old.job, old.place = p.job, p.place
				return old
			end) or party
		end
	end
	if party then
		pingParty(party, { userId })
	end
end

actions.partyLeave = function(player)
	local id = partyOf(player.UserId)
	if not id then
		return false, "You're not in a party"
	end
	leaveParty(player.UserId, id)
	return true, "You left the party"
end

actions.partyKick = function(player, arg)
	local target = userIdArg(arg)
	local id, party = partyOf(player.UserId)
	if not id or not target then
		return false, "You're not in a party"
	end
	if party.leader ~= player.UserId then
		return false, "Only the party leader can remove players"
	end
	if target == player.UserId or not party.members[key(target)] then
		return false, "Pick another member"
	end
	leaveParty(target, id)
	return true, "Removed from the party"
end

actions.partyFollow = function(player)
	local id, party = partyOf(player.UserId)
	if not id then
		return false, "You're not in a party"
	end
	if Players:GetPlayerByUserId(party.leader) then
		return false, "Your leader is in this server"
	end
	if not party.job or party.place ~= game.PlaceId or party.job == game.JobId or party.leaderAway then
		return false, "Your leader is between servers, try again in a moment"
	end
	if RunService:IsStudio() then
		return false, "Following doesn't work in Studio"
	end
	local ok, err = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, party.job, player)
	end)
	return ok, if ok then "Following your leader..." else "Couldn't follow: " .. tostring(err)
end

-- A party member arrived in this server: a leader moves the party here.
local function partyArrived(player: Player)
	local id, _party = partyOf(player.UserId)
	if not id then
		return
	end
	local updated = Stores.updateParty("P", id, function(old)
		if type(old) ~= "table" or not old.members[key(player.UserId)] then
			return nil
		end
		old.members[key(player.UserId)].away = nil
		if old.leader == player.UserId then
			old.job = game.JobId
			old.place = game.PlaceId
			old.leaderAway = nil
		end
		return old
	end)
	if updated then
		pingParty(updated)
	end
end

-- A party member left this server (maybe for another one).
local function partyLeft(userId: number)
	local id = partyIdOf(userId)
	if not id then
		return
	end
	local updated = Stores.updateParty("P", id, function(old)
		if type(old) ~= "table" or not old.members[key(userId)] then
			return nil
		end
		old.members[key(userId)].away = now()
		if old.leader == userId then
			old.leaderAway = now()
		end
		return old
	end)
	if updated then
		pingParty(updated)
		-- If the leader doesn't show up again in time, the party ends for everyone.
		if updated.leader == userId then
			task.delay(Social.PartyGraceSeconds + 5, function()
				local ok, party = pcall(Stores.getParty, "P", id)
				if ok and type(party) == "table" and partyGone(party) then
					endParty(id, party)
				end
			end)
		end
	end
end

-- Keeps the player's party entries alive (MemoryStore entries run out otherwise), and drops members
-- who left the game.
local function partyKeepAlive(player: Player)
	local id, party = partyOf(player.UserId)
	if not id then
		return
	end
	pcall(Stores.updateParty, "U", key(player.UserId), function(old)
		return old
	end)
	if party.leader == player.UserId then
		-- Members away past the grace time and not online anywhere have left the game.
		local leftGame = {}
		for uid, member in party.members do
			if member.away and now() - member.away > Social.PartyGraceSeconds and not presenceOf(tonumber(uid) :: number) then
				leftGame[uid] = true
			end
		end
		local gone: { number } = {}
		pcall(Stores.updateParty, "P", id, function(old: any): any
			if type(old) ~= "table" then
				return nil
			end
			gone = {}
			for uid in leftGame do
				if old.members[uid] and old.members[uid].away then
					old.members[uid] = nil
					table.insert(gone, tonumber(uid) :: number)
				end
			end
			return old
		end)
		for _, userId in gone do
			clearMembership(userId, id)
		end
		if #gone > 0 then
			pingParty(party, gone)
		end
	end
end

-- Remotes and events ---------------------------------------------------------------------------

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local request = Instance.new("RemoteFunction")
request.Name = "SocialRequest"
local event = Instance.new("RemoteEvent")
event.Name = "SocialEvent"

local busy: { [Player]: boolean } = {}
-- Most actions read or write data stores, and the whole server shares one budget for those.
local allow = RateLimit.new(30, 60)
-- "state" reads presence for every friend and guild member, so it has its own, looser limit.
local allowState = RateLimit.new(20, 10)

request.OnServerInvoke = function(player: Player, action: any, arg: any): any
	if typeof(action) ~= "string" or not actions[action] then
		return nil
	end
	if not records[player] then
		return { ok = false, message = "Still loading" }
	end
	if action ~= "state" and not allow(player) then
		return { ok = false, message = "Slow down a little" }
	end
	-- The game's own menu waits for each answer before it asks again, so a second request while
	-- one is running only comes from a script. Refuse it instead of queueing it up.
	if busy[player] or (action == "state" and not allowState(player)) then
		if action == "state" and lastState[player] then
			return { ok = true, result = lastState[player] }
		end
		return { ok = false }
	end
	busy[player] = true
	local ok, success, result = pcall(actions[action], player, arg)
	busy[player] = nil -- nil, not false: the player may have left meanwhile
	if not ok then
		warn("Social action failed", action, success)
		return { ok = false, message = "Something went wrong, try again" }
	end
	local reply: any = { ok = success, message = if type(result) == "string" then result else nil, result = result }
	local changes = action ~= "state" and action ~= "refresh" and action ~= "profile" and action ~= "browse" and action ~= "search" and action ~= "chatHistory"
	-- A refused party action can still mean an invite ran out or a party ended: send fresh state.
	if changes and (success or string.sub(action, 1, 5) == "party") then
		lastList[player] = nil
		reply.state = state(player)
	end
	return reply
end
request.Parent = remotes
event.Parent = remotes

changed.Event:Connect(function(player: Player)
	if player.Parent then
		event:FireClient(player, "changed")
	end
end)

Stores.onMessage(function(data: any)
	if type(data) ~= "table" then
		return
	end
	if data.k == "party" then
		for _, userId in data.users or {} do
			local player = Players:GetPlayerByUserId(userId)
			if player and records[player] then
				changed:Fire(player)
			end
		end
	elseif data.k == "user" then
		local player = Players:GetPlayerByUserId(data.u)
		if player and records[player] then
			local ok, fresh = pcall(Stores.getSocial, player.UserId)
			if ok and records[player] then -- still here after the read
				records[player] = fill(fresh)
			end
			checkMembership(player)
			lastList[player] = nil
			changed:Fire(player)
		end
	elseif data.k == "guild" then
		local here = {}
		for player, record in records do
			if record.guild == data.g then
				table.insert(here, player)
			end
		end
		if #here > 0 then
			loadGuild(data.g)
			for _, player in here do
				checkMembership(player)
				changed:Fire(player)
			end
		end
	elseif data.k == "chat" then
		for player, record in records do
			if record.guild == data.g and player.Parent then
				if type(data.m) == "table" and Social.chatPreset(data.m.p) then
					event:FireClient(player, "chat", data.m)
				end
			end
		end
	end
end)

-- Players coming and going ------------------------------------------------------------------------

local function loadRobloxFriends(player: Player)
	local list: { [number]: string } = {}
	local ok = pcall(function()
		local pages = Players:GetFriendsAsync(player.UserId)
		local count = 0
		while true do
			for _, friend in pages:GetCurrentPage() do
				list[friend.Id] = friend.Username
				count += 1
				if count >= Social.RobloxFriendsShown then
					return
				end
			end
			if pages.IsFinished then
				return
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if (ok or next(list)) and records[player] then -- not after they left (the friend pages yield)
		robloxFriends[player] = list
	end
end

local function setPresence(player: Player)
	pcall(Stores.setPresence, player.UserId, { job = game.JobId, place = game.PlaceId, at = now() })
end

local function onPlayerAdded(player: Player)
	local data = nil
	while not data and player.Parent do -- a slow save must not leave friends and guilds on "Still loading" all visit
		data = PlayerData.wait(player, 30)
	end
	if not data or not player.Parent then
		return
	end
	local ok, record = pcall(Stores.getSocial, player.UserId)
	if not player.Parent then
		return
	end
	records[player] = fill(if ok then record else nil)
	xpSeen[player] = data.xp
	pending[player] = 0
	setPresence(player)
	task.spawn(loadRobloxFriends, player)
	-- Store errors here must not stop the rest of the join (party arrival, profile card, first view).
	pcall(checkMembership, player)
	pcall(touchMember, player)
	task.spawn(pcall, partyArrived, player)
	local c = card(player)
	if c then
		pcall(updateRecord, player.UserId, function(r)
			r.card = c
			return r
		end)
	end
	changed:Fire(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- The save is read just before PlayerData closes it. Before, this ran after PlayerData's own leave handler
-- (or after flushPoints yielded), found no save, and lost the last guild points and the profile card.
local leavingSave: { [Player]: any } = {}
PlayerData.beforeLeave(function(player: Player, data: any)
	leavingSave[player] = data
end)

Players.PlayerRemoving:Connect(function(player)
	local data = leavingSave[player] or PlayerData.get(player)
	leavingSave[player] = nil
	if records[player] then
		local c = if data then card(player, data) else nil
		pcall(flushPoints, player, data)
		if c then
			pcall(updateRecord, player.UserId, function(r)
				r.card = c
				return r
			end)
		end
		pcall(Stores.setPresence, player.UserId, nil)
		task.spawn(pcall, partyLeft, player.UserId)
	end
	records[player] = nil
	robloxFriends[player] = nil
	xpSeen[player] = nil
	pending[player] = nil
	lastChat[player] = nil
	lastList[player] = nil
	lastState[player] = nil
	busy[player] = nil
	-- Drop guilds nobody here belongs to any more.
	for id in guilds do
		local used = false
		for _, record in records do
			if record.guild == id then
				used = true
			end
		end
		if not used then
			guilds[id] = nil
		end
	end
end)

-- Every minute: keep presence fresh. Every two minutes: write guild points from play.
task.spawn(function()
	local tick = 0
	while true do
		task.wait(60)
		tick += 1
		for player in records do
			setPresence(player)
			if tick % 2 == 0 then
				pcall(flushPoints, player)
			end
			if tick % 5 == 0 then
				task.spawn(pcall, partyKeepAlive, player)
				local c = card(player)
				if c then
					pcall(updateRecord, player.UserId, function(r)
						r.card = c
						return r
					end)
				end
			end
		end
	end
end)

-- For other server scripts -------------------------------------------------------------------------

-- The gold bonus from the player's guild level (0 to 0.10). Gold and AFK gold only.
function SocialServer.goldBonus(player: Player): number
	local guild = myGuild(player)
	return if guild then Social.goldBonus(Social.guildLevel(guild.xp)) else 0
end

-- The player's guild id, or nil for no guild. Errors while their record isn't loaded.
function SocialServer.guildId(player: Player): string?
	return assert(records[player], "Social record not loaded").guild
end

-- "Friend" or "Guild" for someone the player knows, else nil. Friend wins when both.
function SocialServer.tag(player: Player, otherUserId: number): string?
	if isFriend(player, otherUserId) then
		return "Friend"
	end
	local guild = myGuild(player)
	if guild and guild.members[key(otherUserId)] then
		return "Guild"
	end
	return nil
end

-- Friends and guildmates who are in another server of this game right now, for Join buttons.
function SocialServer.contacts(player: Player): { any }
	local list, seen = {}, {}
	for _, friend in friendList(player) do
		if friend.place == "online" then
			seen[friend.userId] = true
			table.insert(list, { userId = friend.userId, name = friend.name, tag = "Friend", canJoin = friend.canJoin })
		end
	end
	local guild = myGuild(player)
	if guild then
		for id, member in guild.members do
			local userId = tonumber(id) :: number
			if not seen[userId] and userId ~= player.UserId then
				local place, job = placeOf(userId)
				if place == "online" then
					table.insert(list, { userId = userId, name = member.name, tag = "Guild", canJoin = job ~= nil })
				end
			end
		end
	end
	return list
end

-- Lets the Duo panel's Join button use the same rules as the social window.
function SocialServer.join(player: Player, userId: number): (boolean, string?)
	return actions.join(player, userId)
end

return SocialServer
