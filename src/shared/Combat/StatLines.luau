--!strict
-- Plain lines for the battle log window (plan task battle-log): what one unit did in a fight, from a
-- BattleStats summary row, and each side's totals. Lines that are zero are left out, so a hero who
-- only hit things shows a short list. Pure text, so tests can check it; BattleLog.luau draws it.

local StatLines = {}

export type Line = { label: string, value: number, note: string? }

-- Damage kinds BattleStats records, in the order shown, with their names.
StatLines.KINDS = {
	{ key = "attack", name = "Attacks" },
	{ key = "ability", name = "Abilities" },
	{ key = "burn", name = "Burn" },
	{ key = "poison", name = "Poison" },
	{ key = "thorns", name = "Thorns" },
	{ key = "bodyguard", name = "To a Bodyguard" },
}

local function n(v: any): number
	return if type(v) == "number" then math.max(0, math.floor(v)) else 0
end

-- One unit's lines, biggest topics first. A damage line notes how it splits by kind when it splits.
function StatLines.unit(row: any): { Line }
	local lines: { Line } = {}
	local function add(label: string, value: any, note: string?)
		local v = n(value)
		if v > 0 then
			table.insert(lines, { label = label, value = v, note = note })
		end
	end
	local parts = {}
	local byKind = if type(row.damageByKind) == "table" then row.damageByKind else {}
	local shown = 0
	for _, kind in StatLines.KINDS do
		local v = n(byKind[kind.key])
		if v > 0 then
			shown += 1
			table.insert(parts, string.format("%s %d", kind.name, v))
		end
	end
	add("Damage dealt", row.damage, if shown > 1 then table.concat(parts, ", ") else nil)
	add("Hit Shields for", row.absorbed)
	add("Healed others", n(row.healing) - n(row.healedSelf))
	add("Healed self", row.healedSelf)
	add("Shield given", row.shielding)
	add("Damage taken", row.taken)
	add("Damage blocked", row.blocked)
	add("Effects given", row.effects, "Burn, Poison, Mark, Chill, freeze, Rally, Regen and cleanses")
	add("Combo hits", row.combos)
	add("Defeats", row.defeats)
	add("Saves", row.rescues, "allies kept from falling")
	add("Turns", row.turns)
	return lines
end

-- Totals for one side ("P" or "E") of a summary: damage, healing, Shield and effects.
function StatLines.side(rows: { any }, side: string): { damage: number, healing: number, shielding: number, effects: number, defeats: number, standing: number, count: number }
	local t = { damage = 0, healing = 0, shielding = 0, effects = 0, defeats = 0, standing = 0, count = 0 }
	for _, row in rows do
		if type(row) == "table" and row.side == side then
			t.count += 1
			t.damage += n(row.damage)
			t.healing += n(row.healing)
			t.shielding += n(row.shielding)
			t.effects += n(row.effects)
			t.defeats += n(row.defeats)
			if row.alive then
				t.standing += 1
			end
		end
	end
	return t
end

-- The player's units sorted for the list: own heroes first in Duo (you = 1 or 2), then most damage.
function StatLines.order(rows: { any }, side: string, you: number?): { any }
	local out = {}
	for _, row in rows do
		if type(row) == "table" and row.side == side then
			table.insert(out, row)
		end
	end
	table.sort(out, function(a, b)
		if you and a.owner ~= b.owner then
			return a.owner == you
		end
		if n(a.damage) ~= n(b.damage) then
			return n(a.damage) > n(b.damage)
		end
		return tostring(a.id) < tostring(b.id)
	end)
	return out
end

return StatLines
