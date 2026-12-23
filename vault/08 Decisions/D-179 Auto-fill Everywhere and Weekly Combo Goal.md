---
type: decision
id: D-179
status: approved
date: 2026-12-23
tags: [decision, ui, economy]
---
# D-179 Auto-fill Everywhere and Weekly Combo Goal

## ✅ Decision (Earl, 2026-12-23)
Earl answered the last design calls from the feedback board with "2a, 3d, skip, add autofill to everything, 6c":
1. **Weekly combo goal: 100 to 300.** Gem amounts stay the same. In a playtest the goal was at 93 after one session, so it didn't last the week.
2. **Auto-fill goes in every mode.** This replaces "campaign only" in [[D-065 Hero Card, Auto-fill, Starter Heroes]].
3. **Daily Challenge:** Auto-fill places the same normal strong team as in other modes. Earl chose this on a card that said all 100 challenges are built to beat that team, so it loses every time.
4. **Hero card:** stays as it is.
5. **Coming soon tiles in Modes:** stay as they are.

The feedback board thread read "skip" as call 4, nothing to do during a fight with Auto on. Nothing changes there.

## How it is built
- In modes with floor rules, Auto-fill only picks heroes the next floor allows: only Commons and Rares on a Humble floor, 4 heroes on a Sealed one ([[D-112 Tower Floor Rules]]).
- Expeditions: it picks up to 3 free heroes that meet the most requests, and prefers heroes outside the campaign team.
- On the Units page, nothing is saved until the player presses Save party.
- Combos already counted this week are kept when the goal changes.

## Options Earl turned down
- Weekly goal: daily tasks only from day 2, lower daily task gems, or no change.
- Daily Challenge: fill 3 of the 5 winning heroes, fill the whole winning team, or no Auto-fill there.
- Hero card: a simpler card with a More button, hiding details until level 10, or bigger first lines.
- Coming soon tiles: hide them, or one "Next update" card.

## Status
[PR 312](https://github.com/mewiify/riftfall/pull/312) has the code. As of 2026-12-23 it isn't merged and hasn't been played in Studio.
