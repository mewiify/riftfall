--!strict
-- Records Codex combos the first time a player's team lands them, and pays for each new one
-- (Lore.COMBO_GEMS gems + a Codex entry; 60 since the 2026-12-18 gem rework). Battle events name the combo: { type = "codex", combo = "Kindling" } (Mechanics, PR 46).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lore = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Codex"):WaitForChild("Lore"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local CodexCredit = require(script.Parent:WaitForChild("CodexCredit"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local Codex = {}

export type Found = { name: string, gems: number }

-- Looks through a batch of battle events. Returns the combos this player found for the first time.
-- units: this player's own unit ids in a shared fight (Duo, Echo); nil in a solo fight.
function Codex.record(player: Player, events: { any }?, units: { [string]: boolean }?): { Found }?
	if not events then
		return nil
	end
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local found: { Found }? = nil
	for _, event in events do
		local name = if type(event) == "table" and event.type == "codex" then event.combo else nil
		-- Only the player's own heroes can discover a combo for them.
		local mine = CodexCredit.mine(event, units)
		if type(name) == "string" and mine and Lore.combo(name) and not data.combos[name] then
			data.combos[name] = true
			data.gems += Lore.COMBO_GEMS
			Analytics:earned(player, data, "gems", Lore.COMBO_GEMS, "Gameplay", "codexCombo")
			found = found or {}
			table.insert(found :: { Found }, { name = name, gems = Lore.COMBO_GEMS })
		end
	end
	return found
end

return Codex
