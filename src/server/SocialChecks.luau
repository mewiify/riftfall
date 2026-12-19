--!strict
-- Small checks the social server runs on what a client sends, kept pure so tests/social_checks.luau
-- can run them in Lune.

local SocialChecks = {}

-- Largest whole number a float holds exactly; Roblox user ids are far below it.
local MAX_ID = 2 ^ 53

-- A user id from a remote argument, or nil. Studio's test players have ids below zero, so those
-- count only when `studio` is true. Refuses NaN, fractions, 0 and huge numbers (math.huge passes a
-- floor check and would become the key "inf" in a save).
function SocialChecks.userId(arg: any, studio: boolean): number?
	if type(arg) ~= "number" or arg ~= arg or arg ~= math.floor(arg) or arg == 0 then
		return nil
	end
	if math.abs(arg) >= MAX_ID then
		return nil
	end
	return if arg > 0 or studio then arg else nil
end

-- Whether `byId` may remove `targetId` from `guild`, read from the guild as it is now (not a copy
-- this server held earlier, which can be out of date if a leader on another server changed roles).
-- `ranks` is Social.RoleRank.
function SocialChecks.canKick(guild: any, byId: number, targetId: number, ranks: { [string]: number }): boolean
	if type(guild) ~= "table" or type(guild.members) ~= "table" then
		return false
	end
	local mine = guild.members[tostring(byId)]
	local theirs = guild.members[tostring(targetId)]
	if type(mine) ~= "table" or type(theirs) ~= "table" then
		return false
	end
	local myRank = ranks[mine.role] or 0
	return myRank >= (ranks.Officer or 2) and (ranks[theirs.role] or 0) < myRank
end

-- Which of `count` message topics a social message goes on (0 to count - 1): the same guild or player
-- always uses the same topic, and different ones spread out.
function SocialChecks.topic(data: any, count: number): number
	local id = if type(data) == "table" then data.g or data.u else nil
	local text = tostring(id or "")
	local hash = 0
	for i = 1, #text do
		hash = (hash * 31 + string.byte(text, i)) % 16777216
	end
	return hash % count
end

return SocialChecks
