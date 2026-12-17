-- Checks the Winter Tower rules. An error means a rule broke.
-- Run it in Studio after a Rojo sync: paste this whole file into the command bar (View > Command Bar).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local W = require(Shared.Progression.WinterTower)

assert(W.bells(1) == 5 and W.bells(2) == 6 and W.bells(10) == 28, "bells rise per floor, boss floors pay double")
assert(W.startFloor(0, true) == 1 and W.startFloor(1, true) == 1, "a run never starts below floor 1")
assert(W.startFloor(21, true) == 10 and W.startFloor(40, false) == 1, "skip ahead = half the best floor")
local run = W.newRun(20, true)
assert(run.floor == 10)
assert(W.win(run) == W.bells(10) and run.floor == 11 and run.bells == W.bells(10), "a win pays and moves up")
assert(W.pullCost(1) == 50 and W.pullCost(10) == 500 and W.pullCost(3) == nil)
assert(W.open(0, true), "Studio can always play")
local prev = 0
for n = 1, 60 do
	local f = W.floor(n)
	if not f.boss then
		assert(f.scale > prev, "every floor is harder than the last")
		prev = f.scale
	end
end
print("Winter Tower checks passed")
