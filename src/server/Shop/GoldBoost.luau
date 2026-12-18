--!strict
-- How much extra gold a player gets from battles and AFK. ShopService keeps the player attributes
-- RiftPass, GoldBooster and GoldBoostUntil up to date (server-set, so clients can't fake them).
-- Bonuses add up with the guild bonus, and the total never goes past Shop.MaxGoldMultiplier (Earl, 2026-12-18).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Shop"))

local GoldBoost = {}

function GoldBoost.shopBonus(player: Player): number
	local untilTime = player:GetAttribute("GoldBoostUntil")
	return Shop.goldBonus(
		player:GetAttribute("RiftPass") == true,
		player:GetAttribute("GoldBooster") == true,
		typeof(untilTime) == "number" and untilTime > os.time()
	)
end

-- otherBonus = the guild bonus (0 to 0.10). Returns the total extra share, so gold = base * (1 + result).
function GoldBoost.total(player: Player, otherBonus: number): number
	return math.min(otherBonus + GoldBoost.shopBonus(player), Shop.MaxGoldMultiplier - 1)
end

return GoldBoost
