---
type: research
status: draft
updated: 2026-12-13
---
# Roblox Platform Notes

Facts about Roblox that will constrain design. Verify against current Roblox documentation before relying on them, since Roblox changes often.

- **Paid random items:** odds must be shown as percentages summing to 100% before spending; one-time outcomes need updated odds; restricted players (PolicyService) need a non-random way. Checked 2026-12-14: https://create.roblox.com/docs/production/monetization/paid-random-items
- **2D on Roblox:** Roblox is a 3D engine. A 2D game is usually built either from on-screen interface elements or with a 2D-looking camera on a 3D scene. This choice affects art and is decided in Stage 8, but art direction should know about it.
- **Audience:** Roblox players skew young and many play on phones. See [[Target Audience]].
- **Character originality:** characters based on other companies' characters risk takedowns. Keep everything original.
