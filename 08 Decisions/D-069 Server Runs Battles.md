---
type: decision
id: D-069
status: approved
date: 2026-12-14
stage: 8 Technical plan
tags: [decision, technical, security]
---
# D-069 Server Runs Battles

## ✅ Decision (Earl, 2026-12-14)
**The server runs every battle.** The player's device only plays animations and sends ability taps; the server checks each tap is legal and works out the result. Offline rewards are calculated on the server from saved times. Roblox's Server Authority feature (for real-time movement) is not needed for turn-based combat.
