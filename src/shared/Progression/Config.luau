--!strict
-- Core loop numbers for the prototype. EVERY number here is a placeholder to tune in playtests.
-- Decisions: D-016 core loop, D-031..D-039 progression and economy, D-066 onboarding.

local SummonTable = require(script.Parent.SummonTable)

local Config = {}

-- Currencies (D-036). Names are placeholders.
Config.CurrencyNames = {
	gold = "Gold",
	gems = "Gems",
	cores = "Rift Cores", -- the upgrade material that only drops from harder content
}

-- New players (D-065: 3 Common starters you keep; D-066 guaranteed early summon)
Config.StarterHeroes = { "Herbalist", "Guard", "Stoker" }
Config.StartingGems = 1000 -- enough for one 10-summon
Config.StartingGold = 500
Config.ReplayGems = 42 -- for winning a cleared campaign stage again, so nobody gets stuck (Gabr, 2026-12-17; 42 from the gem rework, 2026-12-18)

-- Summoning. The odds, guarantees and star costs are in SummonTable.luau; these names point at its tables.
Config.RarityOdds = SummonTable.banners.Rift.odds
Config.Pity = SummonTable.banners.Rift.pity
Config.StarCosts = SummonTable.stars -- by current stars: what the next star costs
Config.SummonCost = 100 -- gems per summon
Config.SummonTenCost = 1000
-- The rotating featured heroes of the gem banner, one per rarity listed here (Featured.luau; Gabr, 2026-12-18).
Config.Featured = {
	periodSeconds = 3600,
	epoch = 0, -- UTC seconds; 0 lines the change up with the top of each hour
	share = 0.5, -- share of its rarity that goes to the featured hero
	rarities = { "Mythic", "Legendary" },
}
-- D-033: one Mythic is earned with shards, not summoned. The shards come from BossChallenge.
Config.ShardHeroes = { Timekeeper = true } :: { [string]: boolean }

Config.FirstTenGuarantee = "Epic" -- D-066: the first 10-summon guarantees at least this rarity
Config.RarityRank = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5 }

-- Hero growth (D-034 levels + duplicates, D-035 partial refund, D-037 duplicates never refunded)
Config.MaxLevel = 30
Config.LevelStatBonus = 0.08 -- +8% health and attack per level above 1
Config.MaxStars = 5
Config.StarStatBonus = 0.15 -- +15% health and attack per star above 1
-- Rift Cores for one copy (duplicate) of an owned hero, by rarity. 10x cheaper than the first prices (Gabr, 2026-12-20).
-- Shard heroes and event heroes can't be bought this way.
Config.CoreCopyCost = { Common = 10, Rare = 30, Epic = 100, Legendary = 300, Mythic = 600 } :: { [string]: number }
-- A spare copy of a hero that is already max stars (and has the copies it needs to evolve) turns into these
-- Rift Cores (Earl, 2026-12-18). Never more than CoreCopyCost, or buying copies would make cores.
Config.CoreSpareCopy = { Common = 10, Rare = 30, Epic = 100, Legendary = 300, Mythic = 600 } :: { [string]: number }
Config.LevelRefundRatio = 0.8 -- D-035 suggested ~80%
Config.CoreLevels = { [15] = 1, [20] = 2 } -- going past these levels also costs Rift Cores

-- Every 10 levels costs a lot more gold, so the campaign takes a few days instead of one sitting (Gabr, 2026-12-19,
-- D-177). Levels 10-19 cost 2x, levels 20-29 cost 3x. Highest level first; a level below every entry costs 1x.
Config.LevelGoldTiers = { { from = 20, mult = 3 }, { from = 10, mult = 2 } } :: { { from: number, mult: number } }

function Config.levelGoldCost(level: number): number
	-- gold to go from `level` to `level + 1`
	local mult = 1
	for _, tier in Config.LevelGoldTiers do
		if level >= tier.from then
			mult = tier.mult
			break
		end
	end
	return (40 * level + 20) * mult
end

function Config.statMultiplier(level: number, stars: number): number
	return (1 + Config.LevelStatBonus * (level - 1)) * (1 + Config.StarStatBonus * (stars - 1))
end

-- Player level and team slots (D-011 start with 3 slots; D-038/D-039 slots 4-5 unlock in the first few days)
Config.PlayerXpPerLevel = 100 -- XP from level 1 to 2; later levels need more, see Rules.xpNeeded
Config.SlotUnlocks = { [3] = 1, [4] = 3, [5] = 5 } -- team slot -> player level needed

function Config.teamSlots(playerLevel: number): number
	local slots = 0
	for slot, level in Config.SlotUnlocks do
		if playerLevel >= level and slot > slots then
			slots = slot
		end
	end
	return slots
end

-- AFK rewards (see Afk.luau). The timer runs in menus and offline, and pauses during battles.
Config.AfkCapSeconds = 12 * 3600
Config.AfkClearFactor = 1.5 -- one AFK win takes this many times the player's own clear time
Config.AfkPay = 0.03 -- share of the stage's gold and XP that one AFK win gives
Config.AfkWelcomeSeconds = 12 * 3600 -- a new player's first AFK time pays more gold,
Config.AfkWelcomeBonus = 5 -- this many times as much, so day two gets them through chapter 2
Config.AfkDefaultClear = 100 -- seconds, until the player has a clear time of their own

return Config
