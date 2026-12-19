-- Checks that hub requests only accept the shapes the game sends (audit, 2026-12-19).
-- Runs with the other rule tests: `lune run tests/lune/rules`. An error means a check broke.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Expeditions = require(Shared.Progression.Expeditions)

local owned = { Guard = {}, Herbalist = {}, Stoker = {}, Pyre = {}, Tracker = {} }
local board = { { asks = {}, hours = 1, gold = 100, gems = 10, cores = 1 } }
local function save(): any
	return { day = 1, sent = {}, away = {} }
end

-- What the game sends: a plain list of 1 to 3 owned heroes.
assert(Expeditions.sendProblem(save(), board, 1, { "Guard" }, owned) == nil)
assert(Expeditions.sendProblem(save(), board, 1, { "Guard", "Herbalist", "Stoker" }, owned) == nil)

-- Extra heroes hidden under other keys: # says 1, but they would have counted toward the pay.
local sneaky: any = { "Guard" }
sneaky.x, sneaky.y, sneaky.z = "Herbalist", "Stoker", "Pyre"
assert(Expeditions.sendProblem(save(), board, 1, sneaky, owned) ~= nil, "extra keyed heroes are refused")

-- Holes: a list with a gap can't be saved, so it is refused too.
local gap: any = {}
gap[1], gap[3] = "Guard", "Stoker"
assert(Expeditions.sendProblem(save(), board, 1, gap, owned) ~= nil, "a list with a gap is refused")

-- Four heroes, an empty list, a repeat, an unowned hero, a missing mission: all refused as before.
assert(Expeditions.sendProblem(save(), board, 1, { "Guard", "Herbalist", "Stoker", "Pyre" }, owned) ~= nil)
assert(Expeditions.sendProblem(save(), board, 1, {}, owned) ~= nil)
assert(Expeditions.sendProblem(save(), board, 1, { "Guard", "Guard" }, owned) ~= nil)
assert(Expeditions.sendProblem(save(), board, 1, { "Nobody" }, owned) ~= nil)
assert(Expeditions.sendProblem(save(), board, 2, { "Guard" }, owned) ~= nil)
assert(Expeditions.sendProblem(save(), board, 0 / 0, { "Guard" }, owned) ~= nil)

print("input checks passed")
