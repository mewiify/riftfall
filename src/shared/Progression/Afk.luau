--!strict
-- AFK rewards: while a player is in menus or offline, their best stage is "won" again and again,
-- slower than they can win it themselves. Pure rules; the server keeps the timer and pays.

local Campaign = require(script.Parent.Campaign)
local Config = require(script.Parent.Config)

local Afk = {}

-- stage 0 means no clear time is known yet. `bonus` is the welcome bonus left, in seconds.
export type Save = { stage: number, clear: number, bonus: number }
export type Pay = { gold: number, xp: number, minutes: number, bonusUsed: number }

local function goldRate(stage: number, clear: number): number
	return Campaign[stage].rewards.gold / clear
end

-- Remembers a win. `highest` is the highest cleared stage and `clear` the fight's length in
-- seconds at normal speed. A win only counts if it pays better, so progress never lowers the pay.
function Afk.record(save: Save, highest: number, index: number, clear: number)
	local better
	if save.stage == 0 then
		better = index >= highest
	else
		better = index >= save.stage and goldRate(index, clear) > goldRate(save.stage, save.clear)
	end
	if better then
		save.stage = index
		save.clear = clear
	end
end

-- What `seconds` of AFK time are worth.
function Afk.pay(save: Save, highest: number, seconds: number): Pay
	local stage, clear = save.stage, save.clear
	if stage == 0 then
		stage, clear = math.clamp(highest, 1, #Campaign), Config.AfkDefaultClear
	end
	local time = math.clamp(seconds, 0, Config.AfkCapSeconds)
	local bonusUsed = math.min(time, save.bonus)
	local rewards = Campaign[stage].rewards
	local winTime = clear * Config.AfkClearFactor
	return {
		-- The bonus is gold only: more XP would skip dozens of player levels in one night.
		gold = math.floor(rewards.gold * Config.AfkPay * (time + bonusUsed * (Config.AfkWelcomeBonus - 1)) / winTime),
		xp = math.floor(rewards.xp * Config.AfkPay * time / winTime),
		minutes = math.floor(time / 60),
		bonusUsed = bonusUsed,
	}
end

return Afk
