-- Game modules for the Daily Challenge scripts, loaded the way Roblox loads them.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
return {
	BattleEngine = require(Shared.Combat.BattleEngine),
	HeroData = require(Shared.Combat.HeroData),
	Rules = require(Shared.Progression.Rules),
}
