--!strict
-- Puts the server's live numbers (prices, rewards; see Shared/Progression/LiveValues.luau) into this
-- player's copy, so the screens show what the server uses. Out-of-range values fall back to the defaults here too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LiveValues = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("LiveValues"))

local folder = ReplicatedStorage:WaitForChild("LiveValues", 60)
if folder then
	local function apply()
		LiveValues.apply(function(key: string)
			return folder:GetAttribute(key)
		end)
	end
	apply()
	folder.AttributeChanged:Connect(apply)
end
