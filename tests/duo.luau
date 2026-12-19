-- Duo Tower checks. Run with `lune run tests/lune/rules`, or paste into the Studio command bar.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DuoTower = require(Shared.Progression.DuoTower)
local HeroData = require(Shared.Combat.HeroData)
local EnemyData = require(Shared.Combat.EnemyData)

-- Gems: 50 on floor 1, then 5 more every floor (Earl, 2026-12-17).
assert(DuoTower.floor(1).rewards.gems == 50)
assert(DuoTower.floor(2).rewards.gems == 55)
assert(DuoTower.floor(20).rewards.gems == 145)

-- No replays: the pair carries on from the higher season best.
assert(DuoTower.nextFloor(0, 0) == 1)
assert(DuoTower.nextFloor(7, 3) == 8)

local lastHero = 0
for n = 1, 150 do
	local f = DuoTower.floor(n)
	local count, heroes = 0, 0
	for _, row in { "Front", "Mid", "Back" } do
		for _, id in f.enemies[row] or {} do
			assert(EnemyData[id] or HeroData[id], "floor " .. n .. ": unknown unit " .. id)
			assert(not (HeroData[id] and HeroData[id].event), "floor " .. n .. ": event hero " .. id)
			count += 1
			if HeroData[id] then
				heroes += 1
			end
		end
	end
	assert(count >= 6 and count <= 10, "floor " .. n .. " has " .. count .. " enemies")
	assert(f.scale > 0 and f.heroMult > 0)
	if n < DuoTower.HEROES_FROM then
		assert(heroes == 0, "floor " .. n .. " should have no heroes")
	elseif n >= DuoTower.FULL_HEROES_FROM then
		assert(heroes >= 9, "floor " .. n .. " should be a hero line-up")
	end
	-- Hero strength never drops on a normal floor.
	local base = DuoTower.heroMult(n)
	if n % 10 ~= 0 then
		assert(base >= lastHero, "hero strength dropped at floor " .. n)
		lastHero = base
	end
end

-- Seasons: preseason until SEASON_START is set.
assert(DuoTower.season(os.time()) == 0 or DuoTower.SEASON_START ~= nil)
print("Duo Tower checks passed")
