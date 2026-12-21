--!strict
-- The first Boss Challenge: one very hard boss that can drop Timekeeper shards.
-- Earl's rules: each win has a small chance of a shard, 5 shards are needed, there is no daily
-- limit, and it can replay by itself. Stats and other rewards are placeholders.

local BossChallenge = {}

BossChallenge.UNLOCK_STAGE = 20 -- campaign stage to clear first (2-10)
BossChallenge.NAME = "Clock Boss"
BossChallenge.ENEMY = "ClockBoss"
BossChallenge.ENEMIES = { Front = { "ClockBoss" }, Back = {} :: { string } }

BossChallenge.SHARD_HERO = "Timekeeper"
BossChallenge.SHARD_CHANCE = 5 -- percent per win (Gabr 2026-12-20)
BossChallenge.SHARDS_NEEDED = 5 -- past the first unlock, every 5 give a duplicate

BossChallenge.REWARDS = { gold = 200, xp = 50, cores = 4, gems = 0 } -- every win (cores: Gabr 2026-12-20, example)
BossChallenge.FIRST_WIN = { gold = 200, xp = 50, cores = 10, gems = 1000 } -- instead, the first time

-- stage = the highest open campaign stage
function BossChallenge.unlocked(stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > BossChallenge.UNLOCK_STAGE
end

function BossChallenge.shardDrop(rng: Random): boolean
	return rng:NextNumber(0, 100) < BossChallenge.SHARD_CHANCE
end

return BossChallenge
