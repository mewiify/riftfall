---
name: "riftfall-add-hero"
description: "Use when adding a new hero to Riftfall (or finishing a half-built one): walks every place a hero must exist so none ships missing art, passive hooks, Smart Auto use, balance data or tests."
---

# Add a hero to Riftfall

Riftfall (github.com/mewiify/riftfall) is a 2D Roblox autobattler built by Gabr and Earl. A December 2026 audit found only 8 of 29 heroes complete, because each hero lives in many places. Follow every step below, in order. File and module names are from that audit: confirm each one in the repo (CLAUDE.md has the folder map) and adapt if it moved.

## 0. Before you touch code
- Pull main and read CLAUDE.md and docs/WORKING_ON.md.
- Claim the files you will change with a row in docs/WORKING_ON.md, as the repo's rules say. Don't edit files another open PR has claimed; ask instead.
- Get the hero's spec from Gabr or the design doc: name, rarity, role, base stats, abilities, passive, and how players get it (summon pool, banner, shards, event).

## 1. Data
- Add the hero to HeroData with stats, rarity, role, abilities and passive id.
- Evolution options come from the hero's role by themselves. In Evolutions.luau, add a Support's Extra target and Stronger effects lines (EXTRA_TEXT, EFFECTS_TEXT), and list a DPS whose attacks Burn or Poison in OWN_DOT.
- Add a backstory (an event hero is not an excuse; the test exemption is not a design choice).
- Add it to the right summon pool or banner, and check the odds still add up.

## 2. Engine
- Implement every ability and the passive in BattleEngine.
- If the passive needs a trigger the engine lacks (shield break, health threshold, start of round, chill landed, enemy defeat, row move, dodge), add a shared hook, not a one-off special case.
- Mirror every rule in fast.c, the balancer's C simulator. fast.c and the Luau engine must agree.

## 3. Smart Auto
- Check that SmartAuto.luau actually uses each new ability. It scores one move ahead and gives taunt and control zero weight, so abilities like Taunt, En Garde and Snowglobe were almost never picked.
- Run a Lune usage check (wrap SmartAuto.choose and count ready vs picked per ability over a few hundred random fights). Any ability under about 5% needs a weight or scoring fix, or a note to Gabr.

## 4. Art and animation
- Hook up portrait, summon card and battle art. If art isn't ready, use the sketch card, never a blank.
- Every art loader must pcall and fall back, because EditableImage creation returns nil when a phone's image memory is full. Large art goes to uploaded images (D-129), not Luau scripts.
- Hook up any idle, attack, ability and knockout clips that exist. Don't leave finished clips unplayed.

## 5. Balance
- Add the hero to TeamPower export and the balancer.
- Run the parity check (fast.c against the game code) and confirm every team still matches.
- Run a quick balance pass and report the hero's rating against its rarity target (Gabr's targets: Timekeeper 1.79, Mythic 1.75, Legendary 1.715, others 1.67).

## 6. Tests
- Add hero-specific Lune tests: each ability's effect, the passive trigger, and any evolution option it has special code for. Generic data and fuzz tests are not enough.
- Run the full Lune rule tests and the quick nightly. All must pass.

## 7. Save data
- A new hero needs no save migration. Never delete or rename an existing save key; changes to PlayerData need Gabr's explicit OK.

## 8. Ship
- Open a PR, then audit and merge it as the riftfall-task skill says: merge only when every test passes and no PlayerData save key changed. The description lists each step above as done, skipped (with why) or waiting on someone.
- Say plainly what was not tested in Studio.
- Offer a handoff note for issue 6 in the team's format, and post it only when Gabr says to.

## Done means
The hero appears in data, engine, fast.c, Smart Auto, art, balance export and tests, the parity check passes, and every gap is named in the PR.