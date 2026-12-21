-- Hands the game's shared combat modules to a plain Lune script (see smart_auto_tune.luau).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
return {
	BattleEngine = require(Shared.Combat.BattleEngine),
	HeroData = require(Shared.Combat.HeroData),
	EnemyData = require(Shared.Combat.EnemyData),
	Effects = require(Shared.Combat.Effects),
	Evolutions = require(Shared.Combat.Evolutions),
	SmartAuto = require(Shared.Combat.SmartAuto),
	Campaign = require(Shared.Progression.Campaign),
	Tower = require(Shared.Progression.Tower),
	Config = require(Shared.Progression.Config),
	Rules = require(Shared.Progression.Rules),
	EventTower = require(Shared.Progression.EventTower),
	Events = require(Shared.Events),
	StagePower = require(Shared.Progression.StagePower),
	Random = Random,
}
