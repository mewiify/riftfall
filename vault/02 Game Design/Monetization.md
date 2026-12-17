---
type: design
status: approved
stage: 6
updated: 2026-12-14
---
# Monetization

💬 Stage 6, topic 5.

## Already approved
- Premium heroes: separate premium collection, early access, paid variants; never stronger ([[D-004 Paid Heroes]]).
- All PvP uses equalized stats ([[D-049 PvP Timer and Equalized Stats]]). Duo Tower uses real hero levels ([[D-133 Duo Tower Rules]]).

## Roblox rules (checked 2026-12-14)
Source: https://create.roblox.com/docs/production/monetization/paid-random-items
- If Robux (directly or through a currency bought with Robux) pays for a random outcome, odds must be shown as percentages adding up to 100% before spending.
- If an outcome can only be obtained once, shown odds must update for that player.
- Some players are restricted (PolicyService `ArePaidRandomItemsRestricted`): they can't use paid random items at all, so they need another way, such as a direct-purchase shop.

## Question: what can players buy? (presented 2026-12-14, pick any)
- **A. Gems for Robux** (summon currency).
- **B. Cosmetics:** hero skins, battle effects, profile frames.
- **C. Convenience passes:** faster battle speed, auto-next, bigger offline reward cap, VIP.
- **D. Season pass:** a free and a paid reward track each season.



## ✅ Approved ([[D-056 Monetization]])
Gems for Robux, cosmetics, convenience passes, season pass, and cosmetic bundles (skins, effect colors).

## ✅ Launch shop ([[D-135 Launch Shop]])
- **Convenience pass, bought once:** 3x speed, auto-next stage, extra saved teams, VIP badge and gold card frame. No AFK perk, since 12 hours is free for everyone.
- **Season:** a free first-season track only. The paid track comes later, once there are skins.
- **Cosmetics:** card frames, name colors and effect colors first. Full outfits by Astra for heroes with real art. No recolors.
- **Open:** prices, and the free track's rewards and length.

## ✅ Guardrails ([[D-057 Monetization Guardrails]])
1. The free game is never made worse to sell a convenience.
2. Every season pass has a worthwhile free track.

## Duo Tower capsules ([[D-134 Duo Season Capsules]])
- Earned by placing 1st to 50th in a Duo Tower season, not sold. They open into an exclusive unit in update 1.
- Open: if capsules are ever sold for Robux with a random result, the Roblox rules above apply.
