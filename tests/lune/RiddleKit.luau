-- Game modules for the Daily Riddle scripts, loaded the way Roblox loads them.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
return {
	BattleEngine = require(Shared.Combat.BattleEngine),
	HeroData = require(Shared.Combat.HeroData),
	SmartAuto = require(Shared.Combat.SmartAuto),
	Riddles = require(Shared.Progression.Riddles),
}
