--!strict
-- Whose hero landed a Codex combo (audit, 2026-12-19). Codex.record pays a combo only to the player whose
-- hero made it. Before, every combo event in a Duo fight paid both players, and in an Echo Duel the second
-- player was paid for the first player's combos.
-- Pure Luau, so tests/codex_credit.luau checks it in Lune.

local CodexCredit = {}

-- `units` is the set of unit ids that belong to this player in the running fight (Duo, Echo). Without
-- it (solo fights) every hero on the player's side counts.
function CodexCredit.mine(event: any, units: { [string]: boolean }?): boolean
	if type(event) ~= "table" or type(event.source) ~= "string" then
		return false
	end
	if units then
		return units[event.source] == true
	end
	return string.sub(event.source, 1, 1) == "P"
end

-- The unit ids of side `side` that `owner` controls (Duo: owner 1 or 2; Echo: owner 1 on each side).
function CodexCredit.unitsOf(battle: any, side: string, owner: number): { [string]: boolean }
	local set = {}
	for _, u in battle.units do
		if u.side == side and (u.owner or 1) == owner then
			set[u.id] = true
		end
	end
	return set
end

return CodexCredit
