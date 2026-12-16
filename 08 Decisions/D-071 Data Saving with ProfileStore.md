---
type: decision
id: D-071
status: approved
date: 2026-12-14
stage: 8 Technical plan
tags: [decision, technical, data]
---
# D-071 Data Saving with ProfileStore

## ✅ Decision (Earl, 2026-12-14)
Player data is saved with **ProfileStore** (community module on Roblox data stores; one server owns a player's data at a time, auto-saving): https://devforum.roblox.com/t/profilestore/3190543
- Keys include the user ID (`User_{UserId}`) for Roblox's automatic data deletion on request.
- Leaderboards use separate ordered data stores.
