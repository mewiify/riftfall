-- Checks the rules that decide teams, rewards and fights. An error means a rule broke.
-- Run it in Studio after a Rojo sync: paste this whole file into the command bar (View > Command Bar).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Afk = require(Shared.Progression.Afk)
local BattleEngine = require(Shared.Combat.BattleEngine)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local DuoTower = require(Shared.Progression.DuoTower)
local Effects = require(Shared.Combat.Effects)
local Rules = require(Shared.Progression.Rules)

-- Getting heroes
local heroes = {}
assert(Rules.grantHero(heroes, "Guard") == true, "the first copy is new")
assert(Rules.grantHero(heroes, "Guard") == false, "the second copy is a duplicate")
assert(heroes.Guard.dupes == 1 and heroes.Guard.level == 1 and heroes.Guard.stars == 1)
for _, id in { "Herbalist", "Stoker", "Pyre", "Tracker", "Warden", "Skater" } do
	Rules.grantHero(heroes, id)
end
assert(heroes.Pyre ~= heroes.Guard and heroes.Pyre.dupes == 0, "heroes must not share one save")

-- Teams, including the ones only a hacked client would send
local function valid(front: any, back: any, slots: number?): boolean
	return Rules.validTeam({ Front = front, Back = back }, heroes, slots or 5)
end
assert(valid({ "Guard" }, { "Herbalist", "Stoker" }))
assert(not valid({}, {}), "empty team")
assert(not valid({ "Guard", "Guard" }, {}), "same hero twice")
assert(not valid({ "Guard" }, { "Guard" }), "same hero in both rows")
assert(not valid({ "Guard", "Warden", "Pyre" }, {}), "front row too long")
assert(not valid({}, { "Herbalist", "Stoker", "Pyre", "Tracker" }), "back row too long")
assert(not valid({ "Guard", "Warden" }, { "Pyre" }, 2), "more heroes than open slots")
assert(not valid({ "Sniper" }, {}), "hero not owned")
assert(not valid({ 5 }, {}), "not a hero id")
assert(not valid({ "Guard", extra = "Warden" }, {}), "hidden extra hero")
assert(not valid({ [1] = "Guard", [3] = "Warden" }, {}), "list with a gap")
assert(not valid("Guard", {}), "row is not a list")
assert(not Rules.validTeam(nil, heroes, 5), "no team")
for slots = 1, 5 do
	assert(Rules.validTeam(Rules.autoFill(heroes, slots), heroes, slots), "auto-fill must be legal")
end

-- AFK pay
local save = { stage = 1, clear = 30, bonus = 0 }
local cap = Afk.pay(save, 1, Config.AfkCapSeconds)
local over = Afk.pay(save, 1, Config.AfkCapSeconds * 10)
assert(cap.gold > 0 and over.gold == cap.gold and over.xp == cap.xp, "time past the cap pays nothing")
local before = Afk.pay(save, 1, -100)
assert(before.gold == 0 and before.xp == 0, "a clock that runs backwards pays nothing")
assert(Afk.pay({ stage = 1, clear = 30, bonus = 60 }, 1, 3600).bonusUsed == 60, "the bonus is used once")

-- Duo score
assert(DuoTower.score(6, 60) > DuoTower.score(5, 1), "a higher floor always wins")
assert(DuoTower.score(5, 10) > DuoTower.score(5, 11), "fewer rounds break a tie")
local floor, rounds = DuoTower.unscore(DuoTower.score(61, 23))
assert(floor == 61 and rounds == 23)

-- Effect texts follow the numbers
assert(Effects.Info.Poison.text == "Deals 15% of the applying unit's attack as damage every turn for 3 turns. A Poisoned unit deals 10% less damage.")
assert(Effects.Info.Chill.text:sub(1, 26) == "40% less speed for 2 turns")

-- A whole fight on auto
local result, turns = BattleEngine.simulateAuto({ Front = { "Guard", "Warden" }, Back = { "Herbalist", "Stoker", "Pyre" } }, Campaign[1].enemies)
assert(result == "win" and turns > 0, "five heroes must beat stage 1")

print("All rule tests passed")
