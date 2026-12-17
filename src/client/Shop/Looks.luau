--!strict
-- The cosmetics this player has equipped, for the screens that draw them.
-- ShopService sets player attributes like Equipped_frame = "frameEmber" or Equipped_effectBurn = "burnBlue".
-- Looks are only drawn on the player's own screen and own heroes; they never change how a fight plays.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Shop"))

local player = Players.LocalPlayer
local Looks = {}

local function equipped(slot: string): Color3?
	local id = player:GetAttribute("Equipped_" .. slot)
	local c = typeof(id) == "string" and Shop.cosmetic(id)
	return if c then c.color else nil
end

-- The color an effect (Burn, Poison, Shield...) is drawn in.
function Looks.effectColor(effect: string, default: Color3): Color3
	return equipped("effect" .. effect) or default
end

-- The color of the player's own hero names, or nil for the normal color.
function Looks.nameColor(): Color3?
	return equipped("name")
end

-- The border color of the player's own hero cards, or nil for the normal border.
function Looks.frameColor(): Color3?
	return equipped("frame")
end

-- Calls fn whenever an equipped look changes, so open screens can redraw.
function Looks.changed(fn: () -> ())
	player.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 9) == "Equipped_" then
			fn()
		end
	end)
end

return Looks
