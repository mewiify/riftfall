--!strict
-- The rules for redeeming codes. The codes themselves are only on the server (src/server/Codes.luau).

local CodeRules = {}

CodeRules.MAX_LENGTH = 30

-- expires = the last day the code works (UTC), like "2026-12-31". Without it the code never ends.
-- group = only members of a Roblox group can use it: true for the group that owns the game, or a group id number.
export type Code = { gold: number?, gems: number?, cores: number?, expires: string?, group: (boolean | number)? }

CodeRules.JOIN_GROUP = "Join the Riftfall group to use this code. Already joined? Rejoin the game and try again"
CodeRules.GROUP_CHECK_FAILED = "Couldn't check your group right now. Try again in a minute"

-- The group a code asks for, or nil when anyone can use it. ownerGroup = the group that owns the game (nil when a
-- person owns it). A code that asks for a group the server can't name stays closed, so it never pays everyone.
function CodeRules.groupFor(entry: any, ownerGroup: number?): (number?, boolean)
	local g = if typeof(entry) == "table" then entry.group else nil
	if g == nil or g == false then
		return nil, false
	elseif g == true then
		return ownerGroup, true
	elseif typeof(g) == "number" and g == g and g >= 1 and g == math.floor(g) then
		return g, true
	end
	return nil, true -- a typo like "yes" or 1.5: needs a group, but no valid one
end

-- Codes work in any case and with spaces around or inside them.
function CodeRules.clean(text: any): string?
	if typeof(text) ~= "string" or #text > 200 then
		return nil
	end
	local code = string.upper((string.gsub(text, "%s", "")))
	if #code == 0 or #code > CodeRules.MAX_LENGTH or string.find(code, "[^%w_%-]") then
		return nil
	end
	return code
end

local function ended(expires: any, now: number): boolean
	if expires == nil then
		return false
	end
	local y, m, d = string.match(tostring(expires), "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	if not y then
		return true -- a date with a typo must not leave a code open forever
	end
	return os.date("!%Y-%m-%d", now) > tostring(expires)
end

local function amount(value: any): number
	return if typeof(value) == "number" and value == value then math.clamp(math.floor(value), 0, 1000000) else 0
end

-- Returns what the code pays, or nil and the reason it can't be used.
-- member(groupId) answers whether the player is in that group: true, false, or nil when the check failed.
-- It is only asked for group codes, after every other check. Leave it out and group codes never pay.
function CodeRules.check(
	codes: { [string]: Code },
	used: { string },
	code: string?,
	now: number,
	member: ((number) -> boolean?)?,
	ownerGroup: number?
): ({ gold: number, gems: number, cores: number }?, string?)
	local entry = if code then codes[code] else nil
	if not code or typeof(entry) ~= "table" then
		return nil, "That code doesn't work"
	elseif table.find(used, code) then
		return nil, "You already used that code"
	elseif ended(entry.expires, now) then
		return nil, "That code has expired"
	end
	local groupId, needsGroup = CodeRules.groupFor(entry, ownerGroup)
	if needsGroup then
		if not groupId or not member then
			return nil, "That code doesn't work"
		end
		local ok, inGroup = pcall(member, groupId)
		if not ok or inGroup == nil then
			return nil, CodeRules.GROUP_CHECK_FAILED
		elseif inGroup ~= true then
			return nil, CodeRules.JOIN_GROUP
		end
	end
	local pay = { gold = amount(entry.gold), gems = amount(entry.gems), cores = amount(entry.cores) }
	if pay.gold + pay.gems + pay.cores <= 0 then
		return nil, "That code doesn't work" -- a typo in the reward: don't use the code up for nothing
	end
	return pay, nil
end

return CodeRules
