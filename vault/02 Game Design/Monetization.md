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
- All PvP and the duo tower leaderboard use equalized stats ([[D-049 PvP Timer and Equalized Stats]], [[D-051 Guilds and Duo Tower Details]]).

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

**Open:** the 12-hour AFK limit is now free ([[D-128 AFK Rewards]]), so the drafted convenience pass needs a different perk.

## ✅ Guardrails ([[D-057 Monetization Guardrails]])
1. The free game is never made worse to sell a convenience.
2. Every season pass has a worthwhile free track.
