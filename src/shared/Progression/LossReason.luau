--!strict
-- The main reason a fight was lost, in plain words for the defeat screen. It only reads what the fight
-- already reported: the end message (round limit, per-unit stats from BattleStats), the client's tally of
-- the fight (FightTally.luau: biggest hit, first hero lost) and team power vs recommended (Rules).
-- The most specific reason that fits is shown (time, healer, big hit, front line, in that order). When team
-- power is well under recommended, "Under-powered." comes first (Earl's pick "Both", 2026-12-19).
-- The thresholds are example numbers, easy to tune.

local LossReason = {}

LossReason.HEAL_SHARE = 0.3 -- enemy healing at least this share of the damage your team dealt
LossReason.BIG_HIT = 0.4 -- one hit took at least this share of a hero's max health
LossReason.UNDER_POWER = 0.8 -- team power below this share of recommended counts as under-powered
LossReason.UNDER = "Under-powered."

LossReason.GENERAL = "Your team needs to be stronger. Level up your heroes, give them more hero stars, or try a different team."

export type Info = {
	hitLimit: boolean?, -- the fight went past the round limit
	stats: { { side: string, name: string, damage: number, healing: number } }?,
	bigHit: { by: string, target: string, amount: number, maxHp: number }?,
	firstFall: { name: string, row: string?, by: string?, round: number, enemiesDown: number }?,
	power: number?,
	recommended: number?,
	strongest: string?, -- name of the team's highest-power hero, so the front-line advice fits
}

local function num(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			return s
		end
	end
end

-- The most specific reason: a key ("time", "healer", "bigHit", "frontLine" or "general") and the text.
local function specific(info: Info): (string, string)
	if info.hitLimit then
		return "time", "Time ran out: the fight hit the round limit. Your team needs more damage to win in time."
	end
	local dealt, healed, healer, best = 0, 0, nil, 0
	for _, row in info.stats or ({} :: { { side: string, name: string, damage: number, healing: number } }) do
		if row.side == "P" then
			dealt += row.damage
		elseif row.side == "E" then
			healed += row.healing
			if row.healing > best then
				healer, best = row.name, row.healing
			end
		end
	end
	if healer and healed > 0 and healed >= LossReason.HEAL_SHARE * math.max(1, dealt) then
		return "healer", string.format("Their %s kept healing (%s health). Your team needs more damage to get through.", healer, num(healed))
	end
	local hit = info.bigHit
	if hit and hit.maxHp > 0 and hit.amount >= LossReason.BIG_HIT * hit.maxHp then
		return "bigHit", string.format("%s hit %s for %s in one blow. More health or Shields help against big hits.", hit.by, hit.target, num(hit.amount))
	end
	local fall = info.firstFall
	if fall and fall.row == "Front" and fall.enemiesDown == 0 then
		local by = if fall.by then fall.by .. " took down " else "You lost "
		if info.strongest == fall.name then
			-- Levelling the front hero is no help when it already was the strongest (feedback board, 2026-12-21).
			return "frontLine", string.format("%s%s, your strongest hero, before your team defeated anyone. Level up the rest of your team so they win faster, or add a hero who Shields or heals.", by, fall.name)
		end
		return "frontLine", string.format("%s%s before your team defeated anyone. Level up your front heroes or give them more hero stars.", by, fall.name)
	end
	return "general", LossReason.GENERAL
end

-- Returns the key of the specific reason, the text to show, and whether the team was under-powered.
function LossReason.pick(info: Info): (string, string, boolean)
	local key, text = specific(info)
	local under = info.power ~= nil and info.recommended ~= nil and info.power < LossReason.UNDER_POWER * info.recommended
	if under then
		text = LossReason.UNDER .. " " .. text
	end
	return key, text, under
end

return LossReason
