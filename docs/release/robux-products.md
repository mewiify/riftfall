# Robux products to create (Earl's calendar, Sat Jan 9)

Every Robux item the game sells, from `src/shared/Progression/Shop.luau`. **Real products are only created with
Earl's OK, at prices Earl sets.** Gem packs (Dec 22) and the Rift Pass are set; prices not marked
set or approved are still placeholders.

Until an item has a real ID, the game shows "Not on sale yet" to players and gives a free pretend buy in Studio.

## How to create them
1. Creator Hub > Riftfall > Monetization.
2. **Developer Products** (can be bought again and again): create each item marked "Product" below.
3. **Passes** (bought once): create each item marked "Pass" below.
4. Set each price on Roblox. Once an ID is set, the shop shows the price Roblox charges,
   and Studio's Output warns when it differs from the number in `Shop.luau`. Still, keep the number in
   `Shop.luau` the same as Roblox's, so the shop looks right before the price loads.
5. Paste each ID into `Shop.luau` in a small PR (field shown below), merge it, then publish with the team's OK.
6. In a live private server, buy the cheapest gem pack once and check the gems arrive once
   (docs/tests/save-test.md step 8).

## The list
| Item | Kind | Field in Shop.luau | What it gives | Price |
|------|------|--------------------|---------------|-------------------|
| Pouch of Gems | Product | `Shop.Packs` gems200 `productId` | 600 gems | 80 R$ (set) |
| Bag of Gems | Product | gems1100 `productId` | 3,300 gems | 400 R$ (set) |
| Chest of Gems | Product | gems2400 `productId` | 7,200 gems | 800 R$ (set) |
| Crate of Gems | Product | gems5400 `productId` | 16,200 gems | 1,700 R$ (set) |
| Vault of Gems | Product | gems15000 `productId` | 45,000 gems | 4,500 R$ (set) |
| 2x Gold for 24 hours | Product | `Shop.GoldBoost24h.productId` | double gold from battles and AFK for 24 h | 99 R$ |
| Rift Pass | Pass | `Shop.Pass.gamePassId` | 3x speed, extra saved teams (not built yet), VIP badge, Gold Frame, +50% gold | 299 R$ (Earl approved) |
| Gold Booster | Pass | `Shop.GoldBooster.gamePassId` | double gold from battles and AFK, forever | 499 R$ |

Hero outfits (Robux, Products) come later, one per finished outfit.

Gem packs are hidden for players in regions that restrict paid random items (PolicyService), because gems buy
summons. The Rift Pass and boosts stay buyable there.

## Before you sell
- [ ] Earl set every price (decision on the launch plan's Earl tab).
- [ ] "Extra saved teams" is either built or taken off the Rift Pass list. It shows "coming soon" today, and
      selling a perk that doesn't exist is a problem.
- [ ] Odds and pity show before every summon.
