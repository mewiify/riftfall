--!strict
-- Friends and guilds: the numbers and plain rules shared by the server and the client.
-- Earl approved the design 2026-12-17 (Roblox friends plus in-game requests, daily gold gifts,
-- profiles, guilds of 20 from player level 10, cross-server guild chat, guild levels with a small
-- gold bonus, guild coins and a guild shop). Earl OK'd these first numbers and the social save stores
-- 2026-12-17; change them only with an OK.

local Social = {}

-- Friends ---------------------------------------------------------------------------
Social.MaxFriends = 100 -- in-game friends (Roblox friends do not count)
Social.MaxRequests = 30 -- waiting friend requests kept per player
Social.GiftGold = 100 -- gold in one friend gift
Social.GiftClaimsPerDay = 20 -- gifts a player can open per day
Social.GiftKeepDays = 3 -- unopened gifts disappear after this many days
Social.RobloxFriendsShown = 100 -- Roblox friends looked up for the list

-- Guilds ----------------------------------------------------------------------------
Social.GuildMaxMembers = 20
Social.GuildCreateLevel = 10 -- player level needed to create a guild (joining has no level)
Social.GuildNameMin = 3
Social.GuildNameMax = 20
Social.GuildAboutMax = 80
Social.GuildMaxRequests = 30
Social.GuildRequestDays = 14 -- a join request nobody answered runs out after this many days
Social.GuildMaxOfficers = 3
Social.LeaderAwayDays = 7 -- after this long away, the leader role passes on
Social.ChatKeep = 50 -- guild chat messages kept
Social.ChatCooldown = 2 -- seconds between a player's messages

-- Guild chat is tap-to-send preset lines only at launch, no free typing (Earl, 2026-12-18): Roblox's
-- age-check chat rules apply to free text, and our cross-server chat can't run those checks.
-- Earl OK'd these 16 lines 2026-12-18. Ids are saved in chat history, so keep an id when changing its text.
Social.ChatPresets = {
	{ id = "hi", text = "Hi!" },
	{ id = "bye", text = "Bye!" },
	{ id = "welcome", text = "Welcome to the guild!" },
	{ id = "gg", text = "GG!" },
	{ id = "thanks", text = "Thanks!" },
	{ id = "nice", text = "Nice job!" },
	{ id = "luck", text = "Good luck!" },
	{ id = "yes", text = "Yes" },
	{ id = "no", text = "No" },
	{ id = "brb", text = "Be right back" },
	{ id = "duo", text = "Duo Tower?" },
	{ id = "join", text = "Join my server!" },
	{ id = "help", text = "Need help?" },
	{ id = "stuck", text = "I'm stuck on a stage" },
	{ id = "checkin", text = "Don't forget to check in!" },
	{ id = "gift", text = "Sent you a gift!" },
}

function Social.chatPreset(id: any): string?
	for _, preset in Social.ChatPresets do
		if preset.id == id then
			return preset.text
		end
	end
	return nil
end

-- Preset signals between Duo partners during a fight (Gabr, 2026-12-22). "focus" also marks an enemy.
Social.Signals = {
	{ id = "wait", text = "Wait" },
	{ id = "go", text = "Go" },
	{ id = "focus", text = "Focus this one" },
	{ id = "heal", text = "Heal me" },
	{ id = "save", text = "Save your skill" },
	{ id = "nice", text = "Nice!" },
}
Social.SignalGap = 2 -- seconds between a player's signals
Social.SignalMax = 5 -- and at most this many
Social.SignalWindow = 20 -- in this many seconds

function Social.signal(id: any): string?
	for _, signal in Social.Signals do
		if signal.id == id then
			return signal.text
		end
	end
	return nil
end

-- times: when this player's last signals were sent, oldest first. Drops the ones that no longer count.
function Social.signalReady(times: { number }, now: number): boolean
	while times[1] and now - times[1] >= Social.SignalWindow do
		table.remove(times, 1)
	end
	local last = times[#times]
	return #times < Social.SignalMax and (last == nil or now - last >= Social.SignalGap)
end

-- Guild activity: a daily check-in, plus a share of the player XP members earn.
Social.CheckInXp = 20 -- guild XP for a member's daily check-in
Social.CheckInCoins = 20 -- guild coins for the same check-in
Social.PlayerXpPerPoint = 5 -- every 5 player XP a member earns = 1 guild XP and 1 guild coin
Social.DailyPointCap = 100 -- most guild XP and coins one member adds per day from play

-- Guild levels: XP needed to reach each level, and the gold bonus each level gives.
-- Only gold and AFK gold; never combat stats (approved: big guilds must not win fights).
Social.LevelXp = { 0, 600, 1800, 4000, 8000, 14000 } -- level 1 to 6
Social.GoldBonusPerLevel = 0.02 -- +2% per level above 1
Social.GoldBonusMax = 0.10

-- Guild shop: bought with guild coins; limits reset each week (Monday 00:00 UTC).
export type ShopItem = { id: string, name: string, cost: number, perWeek: number, gold: number?, cores: number? }
Social.Shop = {
	{ id = "gold1", name = "500 gold", cost = 30, perWeek = 10, gold = 500 },
	{ id = "gold2", name = "2,000 gold", cost = 100, perWeek = 3, gold = 2000 },
	{ id = "core1", name = "1 Rift Core", cost = 80, perWeek = 3, cores = 1 },
} :: { ShopItem }
-- Cosmetics join the shop once cosmetics exist in the game.

-- Parties (Earl picked "Session party, follow leader" 2026-12-19). Example numbers: the nightly
-- balancer and Earl set the real ones.
Social.PartyMax = 4 -- players in one party, leader included
Social.PartyInviteSeconds = 300 -- an unanswered party invite runs out after this long
Social.PartyGraceSeconds = 90 -- the leader (or a member) can be gone this long while changing server

export type Role = "Leader" | "Officer" | "Member"
Social.RoleRank = { Leader = 3, Officer = 2, Member = 1 }

-- Days and weeks count in UTC so every server agrees.
function Social.day(now: number): number
	return now // 86400
end

function Social.week(now: number): number
	-- 1970-01-01 was a Thursday; +3 days makes weeks start on Monday.
	return (now + 3 * 86400) // (7 * 86400)
end

function Social.guildLevel(xp: number): number
	local level = 1
	for i, need in Social.LevelXp do
		if xp >= need then
			level = i
		end
	end
	return level
end

-- XP still needed for the next level, or nil at the top level.
function Social.nextLevelXp(xp: number): number?
	return Social.LevelXp[Social.guildLevel(xp) + 1]
end

function Social.goldBonus(level: number): number
	return math.min(Social.GoldBonusMax, (level - 1) * Social.GoldBonusPerLevel)
end

function Social.shopItem(id: string): ShopItem?
	for _, item in Social.Shop do
		if item.id == id then
			return item
		end
	end
	return nil
end

-- Trims a guild name and checks its length and letters (the text filter runs on the server after this).
function Social.cleanName(name: string): (string?, string?)
	local trimmed = string.gsub(string.gsub(name, "^%s+", ""), "%s+$", "")
	trimmed = string.gsub(trimmed, "%s+", " ")
	local length = utf8.len(trimmed) or 0
	if length < Social.GuildNameMin or length > Social.GuildNameMax then
		return nil, `Names need {Social.GuildNameMin} to {Social.GuildNameMax} letters`
	end
	if string.find(trimmed, "[^%w ]") then
		return nil, "Use only letters, numbers and spaces"
	end
	return trimmed, nil
end

return Social
