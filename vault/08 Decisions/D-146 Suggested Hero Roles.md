---
type: decision
id: D-146
status: approved
date: 2026-12-17
tags: [decision, heroes, roles]
---
# D-146 Suggested Hero Roles

## ✅ Decision (Earl, 2026-12-17)
Earl: "keep the roles, since they are just suggestions". Every hero keeps the class tag Gabr added: **DPS, Tank, Support or Healer**.

The tags are **suggestions only**:
- They give no stats or bonuses, and matching them gives nothing.
- They do not limit which row a hero can stand in or who can be on a team.

## Consequences
- Refines [[D-021 Soft Roles]]: there are still no fixed roles, but new players now get a label to help them. That was the gap D-021 pointed out.
- Auto-fill uses the tags. It picks two DPS, two Tanks and a Support, with a Healer standing in if there is no Support. Power counts most.
- Every new hero needs a tag. The rule check in the game's code fails without one.
- Gabr asked for the list of who has which tag to be checked. Earl kept the roles in general and did not go through the list, so single tags can still change.

## Status
On main since 2026-12-17 (PR 47). Tested on PC in Studio, not on phone.
