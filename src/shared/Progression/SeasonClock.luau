--!strict
-- How long until the Tower and Duo Tower season resets (Update 1: season countdown). Both towers share the
-- Duo Tower's 4-week calendar. In preseason (before launch) nothing resets, so there is no countdown.
-- No Roblox services in here, so Lune can test it.

local DuoTower = require(script.Parent.DuoTower)

local SeasonClock = {}

-- Short time text: "3d 4h", "5h 12m", "8m", "under 1m".
function SeasonClock.format(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local days, hours, minutes = seconds // 86400, (seconds % 86400) // 3600, (seconds % 3600) // 60
	if days > 0 then
		return string.format("%dd %dh", days, hours)
	elseif hours > 0 then
		return string.format("%dh %dm", hours, minutes)
	elseif minutes > 0 then
		return string.format("%dm", minutes)
	end
	return "under 1m"
end

-- "Resets in 3d 4h" while a season is running, nil in preseason. now: server time in seconds.
function SeasonClock.text(now: number): string?
	local left = DuoTower.secondsLeft(math.floor(now))
	if not left then
		return nil
	end
	return "Resets in " .. SeasonClock.format(left)
end

return SeasonClock
