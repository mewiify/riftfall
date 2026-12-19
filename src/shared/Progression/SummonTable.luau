--!strict
-- Summon odds, guarantees (pity) and star costs, all in one place. Numbers only, so the balancer can rewrite this
-- file. To change them in a running game use Summoning.set, which checks them first. EVERY number is a placeholder.

return {
	banners = {
		-- The normal gem banner (D-031). Odds must be shown before spending (Roblox paid random items rules).
		Rift = {
			odds = { -- percent per summon, must add up to 100. Mythic 0.5 -> 0.3, the rest went to Common (Gabr, 2026-12-18)
				{ rarity = "Common", chance = 69.7 },
				{ rarity = "Rare", chance = 22 },
				{ rarity = "Epic", chance = 6.5 },
				{ rarity = "Legendary", chance = 1.5 },
				{ rarity = "Mythic", chance = 0.3 },
			},
			pity = { -- D-032: the summon on which that rarity (or better) is guaranteed
				Epic = 30,
				Legendary = 100,
				Mythic = 300,
			},
		},
		-- Event banners, by event id (src/shared/Events). Event = one of the event's own heroes, Normal = a normal
		-- summon with the Rift odds and pity. No pity of their own (Earl, 2026-12-17).
		Winter = {
			odds = {
				{ rarity = "Event", chance = 0.5 },
				{ rarity = "Normal", chance = 99.5 },
			},
		},
	},
	-- What the next star costs, from 1 star to Config.MaxStars: copies of the hero (D-034) and gold (Earl, 2026-12-18).
	stars = {
		{ copies = 1, gold = 0 }, -- to 2 stars
		{ copies = 2, gold = 0 },
		{ copies = 3, gold = 10000 },
		{ copies = 4, gold = 12500 }, -- to 5 stars
	},
}
