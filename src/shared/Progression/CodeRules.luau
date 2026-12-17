--!strict
-- The rules for redeeming codes. The codes themselves are only on the server (src/server/Codes.luau).

local CodeRules = {}

CodeRules.MAX_LENGTH = 30

-- expires = the last day the code works (UTC), like "2026-12-31". Without it the code never ends.
export type Code = { gold: number?, gems: number?, cores: number?, expires: string? }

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
function CodeRules.check(codes: { [string]: Code }, used: { string }, code: string?, now: number): ({ gold: number, gems: number, cores: number }?, string?)
	local entry = if code then codes[code] else nil
	if not code or typeof(entry) ~= "table" then
		return nil, "That code doesn't work"
	elseif table.find(used, code) then
		return nil, "You already used that code"
	elseif ended(entry.expires, now) then
		return nil, "That code has expired"
	end
	return { gold = amount(entry.gold), gems = amount(entry.gems), cores = amount(entry.cores) }, nil
end

return CodeRules
