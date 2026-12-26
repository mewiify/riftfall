--!strict
-- Everything the shop sells, and the free first-season track.
-- Earl approved (2026-12-17): A2 convenience pass, B4 free first-season track only (no paid track yet),
-- C2+C3 hero outfits drawn by Astra plus card frames, name colors and effect colors.
-- PLACEHOLDER: every price and reward number below not marked as set by Earl waits for Earl's OK (shop thread, topics D to G).
--
-- Robux products: productId / gamePassId = 0 means "not set up on Roblox yet". Real products are
-- only created with Earl's OK. Until then Studio can test every purchase with a pretend buy.

local Shop = {}

-- Gem packs, sold as Roblox Developer Products. Hidden for players whose region restricts paid random
-- items (gems buy summons), as Roblox requires.
-- Prices and gems set by Earl, 2026-12-22 (gems tripled). The ids keep their first numbers; `gems` is what a pack gives.
export type Pack = { id: string, name: string, robux: number, gems: number, productId: number }
Shop.Packs = {
	{ id = "gems200", name = "Pouch of Gems", robux = 80, gems = 600, productId = 0 },
	{ id = "gems1100", name = "Bag of Gems", robux = 400, gems = 3300, productId = 0 },
	{ id = "gems2400", name = "Chest of Gems", robux = 800, gems = 7200, productId = 0 },
	{ id = "gems5400", name = "Crate of Gems", robux = 1700, gems = 16200, productId = 0 },
	{ id = "gems15000", name = "Vault of Gems", robux = 4500, gems = 45000, productId = 0 },
} :: { Pack }

-- The convenience pass (A2), a Roblox Game Pass bought once. Auto, 2x speed, auto replay and auto-next stay free (D-057; Earl 2026-12-18 made auto-next free).
Shop.Pass = {
	id = "riftPass",
	name = "Rift Pass",
	robux = 299, -- Earl 2026-12-18: no replacement perk, price 399 -> 299
	gamePassId = 0,
	perks = {
		"3x battle speed",
		"3 saved teams for every mode",
		"Gold VIP name color",
		"Gold card frame",
		"+50% gold from battles and AFK",
	},
	gives = { "frameGold", "nameVip" }, -- cosmetics that come with the pass
}

-- Gold boosts (Earl, 2026-12-18: all three approved, bonuses ADD UP, never more than 4x gold in total).
-- They raise gold from battles and AFK only. PvP stays equalized. Prices set by Earl, 2026-12-22.
Shop.GoldBooster = { id = "goldBooster", name = "Gold Booster", robux = 399, gamePassId = 0, bonus = 1.0 } -- forever, 2x
Shop.GoldBoost24h = { id = "goldBoost24h", name = "2x Gold for 24 hours", robux = 49, productId = 0, bonus = 1.0, hours = 24 }
Shop.RiftPassGoldBonus = 0.5
Shop.MaxGoldMultiplier = 4

-- The extra share of gold from boosts (1.0 = +100%). Added to other bonuses like the guild's.
function Shop.goldBonus(riftPass: boolean, booster: boolean, timedActive: boolean): number
	return (if riftPass then Shop.RiftPassGoldBonus else 0)
		+ (if booster then Shop.GoldBooster.bonus else 0)
		+ (if timedActive then Shop.GoldBoost24h.bonus else 0)
end

-- Cosmetics. kind: "frame" (hero card frame), "name" (name color), "effect" (effect color), "outfit" (hero skin).
-- price: gems, or robux with a productId (outfits only). source: "shop", "pass", "track" (earned) or "grant" (given out, e.g. Founder; never sold).
-- ready = false: the look is not drawn yet, so it can't be bought yet. Frames show on the battle hero card,
-- name colors on your heroes' names in battle, effect colors on effect badges and numbers.
export type Cosmetic = {
	id: string,
	kind: string,
	name: string,
	color: Color3,
	source: string,
	gems: number?,
	robux: number?,
	productId: number?,
	hero: string?,
	effect: string?,
	ready: boolean,
}
Shop.Cosmetics = {
	-- Card frames
	{ id = "frameEmber", kind = "frame", name = "Ember Frame", color = Color3.fromRGB(238, 118, 36), source = "shop", gems = 300, ready = true },
	{ id = "frameFrost", kind = "frame", name = "Frost Frame", color = Color3.fromRGB(120, 200, 255), source = "shop", gems = 300, ready = true },
	{ id = "frameVerdant", kind = "frame", name = "Verdant Frame", color = Color3.fromRGB(96, 194, 40), source = "shop", gems = 300, ready = true },
	{ id = "frameStarlit", kind = "frame", name = "Starlit Frame", color = Color3.fromRGB(180, 140, 255), source = "shop", gems = 600, ready = true },
	{ id = "frameGold", kind = "frame", name = "Gold Frame", color = Color3.fromRGB(255, 200, 46), source = "pass", ready = true },
	{ id = "framePathfinder", kind = "frame", name = "Pathfinder Frame", color = Color3.fromRGB(80, 220, 200), source = "track", ready = true },
	-- Given to private testers before the public beta wipe (Earl, 2026-12-18). Never sold. Core gameplay grants it.
	{ id = "frameFounder", kind = "frame", name = "Founder Frame", color = Color3.fromRGB(235, 90, 70), source = "grant", ready = true },
	-- Name colors
	{ id = "nameSunset", kind = "name", name = "Sunset Name", color = Color3.fromRGB(255, 150, 110), source = "shop", gems = 200, ready = true },
	{ id = "nameMint", kind = "name", name = "Mint Name", color = Color3.fromRGB(130, 240, 190), source = "shop", gems = 200, ready = true },
	{ id = "nameViolet", kind = "name", name = "Violet Name", color = Color3.fromRGB(190, 130, 255), source = "shop", gems = 200, ready = true },
	{ id = "nameVip", kind = "name", name = "VIP Gold", color = Color3.fromRGB(255, 214, 90), source = "pass", ready = true },
	{ id = "nameRiftwalker", kind = "name", name = "Riftwalker Name", color = Color3.fromRGB(110, 200, 255), source = "track", ready = true },
	-- Effect colors (the effect works the same, only its color changes)
	{ id = "burnBlue", kind = "effect", name = "Blue Flame", effect = "Burn", color = Color3.fromRGB(70, 150, 255), source = "shop", gems = 500, ready = true },
	{ id = "poisonViolet", kind = "effect", name = "Violet Poison", effect = "Poison", color = Color3.fromRGB(170, 80, 230), source = "shop", gems = 500, ready = true },
	{ id = "shieldGold", kind = "effect", name = "Golden Shield", effect = "Shield", color = Color3.fromRGB(255, 205, 70), source = "track", ready = true },
	-- Hero outfits by Astra (C2) are added here as each one is finished, for example:
	-- { id = "outfitPyreX", kind = "outfit", hero = "Pyre", name = "...", robux = 0, productId = 0, source = "shop", ready = true },
} :: { Cosmetic }

-- The free first-season track (B4). Points come from the XP the player earns while it runs.
Shop.Track = {
	name = "First Season",
	tiers = 30,
	pointsPerTier = 400,
	-- Rewards per tier. Unlisted tiers give 35 gems and 300 gold.
	special = {
		[5] = { gems = 100, cores = 0 },
		[10] = { gems = 100, cores = 1, cosmetic = "framePathfinder" },
		[15] = { gems = 100 },
		[20] = { gems = 100, cores = 1, cosmetic = "nameRiftwalker" },
		[25] = { gems = 100 },
		[30] = { gems = 200, cores = 1, cosmetic = "shieldGold" },
	} :: { [number]: { gems: number?, gold: number?, cores: number?, cosmetic: string? } },
}

export type Reward = { gems: number, gold: number, cores: number, cosmetic: string? }
function Shop.trackReward(tier: number): Reward
	local s = Shop.Track.special[tier]
	if s then
		return { gems = s.gems or 0, gold = s.gold or 500, cores = s.cores or 0, cosmetic = s.cosmetic }
	end
	return { gems = 35, gold = 300, cores = 0 }
end

-- Tiers reached with this many points.
function Shop.tierFor(points: number): number
	return math.clamp(points // Shop.Track.pointsPerTier, 0, Shop.Track.tiers)
end

-- The Robux price a shop button shows. Roblox charges what the product's own page on Roblox says, so once a
-- product exists its real price (`real`, read from Roblox by the shop screen) wins over the number written in
-- this file (`listed`), which is only shown until the real one loads, or while the product isn't set up yet.
function Shop.robuxText(listed: number?, real: number?): string
	local n = if typeof(real) == "number" and real > 0 then real else listed
	if typeof(n) == "number" and n > 0 then
		return string.format("%d Robux", n)
	end
	return "Robux"
end

-- True when Roblox's real price is known and isn't the one written in this file, so a dev can fix the file.
function Shop.priceDiffers(listed: number?, real: number?): boolean
	return typeof(real) == "number" and real > 0 and real ~= listed
end

local byId: { [string]: Cosmetic } = {}
for _, c in Shop.Cosmetics do
	byId[c.id] = c
end
function Shop.cosmetic(id: string): Cosmetic?
	return byId[id]
end

local packById: { [string]: Pack } = {}
for _, p in Shop.Packs do
	packById[p.id] = p
end
function Shop.pack(id: string): Pack?
	return packById[id]
end

-- The save entry (needs Earl's OK before it ships). Added to old saves when first needed.
function Shop.newSave()
	return {
		owned = {} :: { [string]: boolean }, -- cosmetic ids
		equipped = {} :: { [string]: string }, -- kind -> cosmetic id
		pass = false, -- pretend pass from a Studio test (the real pass is checked with Roblox each visit)
		goldPass = false, -- pretend Gold Booster from a Studio test
		goldBoostUntil = 0, -- os.time() the 24-hour gold boost runs out
		trackStartXp = -1, -- the player's XP when the track started for them; -1 = not started
		trackClaimed = 0, -- highest tier claimed
		receipts = {} :: { string }, -- the last Robux receipts already paid out, so none pays twice
	}
end

local MAX_RECEIPTS = 50

-- Notes a Robux receipt as paid. False if it was paid before, so Roblox's retries never pay twice.
function Shop.markPaid(s: any, purchaseId: string): boolean
	if table.find(s.receipts, purchaseId) then
		return false
	end
	table.insert(s.receipts, purchaseId)
	while #s.receipts > MAX_RECEIPTS do
		table.remove(s.receipts, 1)
	end
	return true
end

return Shop
