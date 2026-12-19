--!strict
-- The welcome-back screen (plan task afk-screen): when a player joins with offline rewards
-- waiting, a small window shows what their heroes earned while they were away, with a Claim
-- button. Pure rules for when it shows and what it says; WelcomeBackUI.client.luau draws it.

local Config = require(script.Parent.Config)

local WelcomeBack = {}

-- Shorter breaks are left on the Rewards button, so a quick rejoin isn't greeted by a pop-up.
WelcomeBack.MIN_MINUTES = 30

export type Offline = { gold: number, xp: number, minutes: number }
export type Moment = { loading: boolean, tutorial: boolean, fighting: boolean, otherWindow: boolean }

-- True when the greeting should show now: there is enough waiting, and nothing else is on screen.
function WelcomeBack.shouldShow(offline: Offline?, moment: Moment): boolean
	if typeof(offline) ~= "table" or typeof(offline.minutes) ~= "number" then
		return false
	end
	if offline.minutes < WelcomeBack.MIN_MINUTES then
		return false
	end
	return not (moment.loading or moment.tutorial or moment.fighting or moment.otherWindow)
end

-- "45 min", "3 h 5 min", "12 h".
function WelcomeBack.duration(minutes: number): string
	local m = math.max(0, math.floor(minutes))
	local h = m // 60
	m %= 60
	if h == 0 then
		return string.format("%d min", m)
	elseif m == 0 then
		return string.format("%d h", h)
	end
	return string.format("%d h %d min", h, m)
end

-- True once the timer has stopped at its cap, so the player knows to come back sooner.
function WelcomeBack.full(minutes: number): boolean
	return minutes >= math.floor(Config.AfkCapSeconds / 60)
end

-- The window's lines: title, how long, what was earned, and a cap note when full.
function WelcomeBack.lines(offline: Offline): { title: string, away: string, earned: string, note: string }
	local capHours = math.floor(Config.AfkCapSeconds / 3600)
	return {
		title = "Welcome back!",
		away = "Your heroes kept fighting for " .. WelcomeBack.duration(offline.minutes) .. ".",
		earned = string.format("%d gold and %d XP", offline.gold, offline.xp),
		note = if WelcomeBack.full(offline.minutes)
			then string.format("Rewards stop at %d hours. Come back sooner to earn more.", capHours)
			else string.format("Rewards keep building for up to %d hours.", capHours),
	}
end

return WelcomeBack
