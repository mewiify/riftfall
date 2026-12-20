# Team Power

**Status: proposed, needs OK. Nothing here is built or decided.** Asked for by Gabr, 2026-12-19.
All numbers are examples. The balancer decides the real ones.

## The idea

Show a rough power number for your team and for the enemy team, AFK Arena style.

| Screen | What shows |
|---|---|
| Battle | Your team power top left, enemy team power top right |
| Team builder | Your team power, changing as you swap heroes |
| Stage select | Your team power and the stage's enemy power |

Rules for the number:

- It is a rough sense of scale only. Trying lineups is part of the fun.
- No win chance, no "easy" or "hard" label, and no color that says who will win.
- No tips before a fight. After a loss where the enemy's power was much higher, show one gentle tip, like
  "Try a different lineup or level up".

Why care: the vault's References Overview warns that one power number can make team composition look
pointless, which clashes with D-001 (collecting, plus some team composition).

## What main already has

| Piece | What it does today | Use for this plan |
|---|---|---|
| `Rules.power` | One hero: `500 x STRENGTH x level and star multiplier`. Shown on Units and in the team builder | Keep the shape, refresh `STRENGTH` |
| `Rules.teamPower` | Adds up the heroes' power. No row bonus, Rift Clash or synergy. Shown on the defeat screen | Extend it |
| `SocialServer.luau` | Adds up the same hero powers itself, for player profiles | Must move to the shared function, or profiles and battles will disagree |
| `StagePower.luau` | Per campaign stage, the weakest level and star multiplier that wins. Made by `tests/lune/stage_power.luau` from the nightly baseline | Stays as it is for the defeat screen. Not used as enemy power |
| `Rules.recommendedPower` | `StagePower x 500 x team slots`, to the nearest 100. Campaign only | Same as `StagePower.luau` |
| `Results.luau` | Defeat screen: "Your power / Recommended", red if short, green if not | Overlaps, see Defeat tip |
| `LossReason.luau` | Gives the main reason for a loss. Adds "Under-powered." below 80% of recommended | Already most of the defeat tip |
| `Tips.luau` | First-time pop-ups, each shown once ever | Not a fit: the defeat tip can repeat |
| `Rules.powerFill` | Fallback auto fill; uses hero power plus role and synergy bonuses | Its bonuses are for picking teams, not for display. Changing `Rules.power` changes its picks |
| `tests/lune/TeamPower.luau` | Balance test: measures teams and exports data to the simulators | Source of the measurements. Despite the name, it makes no player-facing number |

Not there yet: any power number on the battle screen or stage select, a team total in the team builder, and
power for enemies in other modes.

## Hero power

`hero power = base x hero strength x level multiplier x star multiplier`

This is today's `Rules.power` (base 500). Level and star multipliers come from `Config.statMultiplier`.
Example: base 500, strength 1.1, multiplier 2.0 gives 1,100.

**Where strength comes from today.** `STRENGTH` in `Rules.luau` is a hand-kept table where 1 is average, from an
old test of 6,000 random teams on late campaign stages. No script in the repo writes it. It is not the strength
the balancer reports now, and it is older than the new passives.

**The unit problem.** The balancer reports a **log**: how far the enemies can be scaled up before a team stops
winning. You can't multiply by it or add it to power. Convert it first:

`hero strength = e ^ (hero's value - average hero's value)`

Example: 0.10 above average gives about 1.11; 0.10 below gives about 0.90.

Three things to settle before using it:

- **It is a team number.** It measures teams that contain the hero. One hero is a fifth of the team, so a team
  10% stronger is roughly one hero with 60% more stats (1.1 ^ 5). The plain conversion gives small gaps between
  heroes; counting it as the hero's own share gives big ones.
- **There are several values.** The simulators report a hero's average over random teams and their value in their
  best teams, each for campaign, PvP and bosses.
- **What it covers.** It is measured in real fights, so base stats, abilities and passives are in. It uses one
  level multiplier for all heroes, 1-star passives and no evolutions. In real fights stars also make passives
  stronger, so the star multiplier alone slightly underrates high-star heroes. Evolutions are not in power at all.

## Team power

`team power = the five hero powers, each adjusted for team rules, added up`

A team can have fewer than five heroes, since slots unlock with player level.

- **Row bonus.** The balancer only tests heroes in a row that gives them their bonus, so measured strength already
  includes it. Adding it again would count it twice. Instead, lower the power of a hero standing in a row without
  their bonus.
- **Rift Clash.** Each other Mythic in the team lowers a Mythic's health and attack by `Tuning.MYTHIC_CLASH`. Read
  that value, don't copy it. Example: at 20%, two Mythics worth 1,000 each count as 800 each. The balancer's random
  teams sometimes hold two Mythics, so a small part of this is already in their strength.

The sum is a sense of scale, not a prediction: two teams with the same power can do very differently.

## Enemy power

**Proposal from Gabr's side (2026-12-19), still waiting for Earl's OK:** measure the enemy group like a team.

Why: enemy abilities count, both sides use the same scale, and it is not "the power you need to win".

How it works:

1. Pick one fixed set of five-hero teams. Every stage uses the same set.
2. For each stage, play its enemy group, at the stage's own health and attack, against every team in the set. Find
   the hero stat multiplier where each team goes from losing to winning.
3. Average those multipliers as logs, then convert to hero power units:
   `enemy power = 5 x base x e ^ (average log multiplier)`.
   Example: base 500 and an average multiplier of 2.0 give 5 x 500 x 2.0 = 5,000.
4. Show it rounded, for example to the nearest 100.

The number is the same for everyone. It never changes with the player's level, team slots or owned heroes, only when
the balancer remakes it after a balance change.

**Tool:** `tools/balance/fast.c`, not the Rust simulator (Gabr's rule). It can't do this yet: today it keeps heroes at
one multiplier and scales the enemies. It needs the campaign groups in its data, separate enemy health and attack
scales (some stages use both), and a search on the hero multiplier instead.

**Storage:** a new generated file beside `StagePower.luau`, one number per campaign stage. `StagePower.luau` keeps its
"power needed to win" number only for what uses it today: the defeat screen.

**It still hints a little.** Any honest strength number says something about who wins. This one is where an average team
about breaks even. So the UI rules stay: no label, no color, no comparison text.

**Modes:** campaign first, since the stored data is per campaign stage. The same method works for other modes later.

Considered:

- **Reuse the recommended power:** reads as a win prediction, and its number moves with team slots.
- **Raw enemy health and attack:** ignores enemy abilities.

## Defeat tip

Most of this exists: losing while under 80% of recommended already shows "Under-powered." plus the main reason, and
the general text already suggests leveling up or a different team. Two parts don't match this plan:

- The wording is blunter. "Under-powered. ..." first was Earl's pick on 2026-12-19, so changing it needs Earl's OK.
- The red or green power line and the word "Recommended" judge your power against the stage. That is after the
  fight, but showing "Recommended" there and "enemy power" elsewhere gives two numbers for one stage.

Whether the defeat screen switches to enemy power is an open question, because that wording was Earl's pick. Either way,
change the existing text in `LossReason.luau` and `Results.luau`. Don't add a second tip.

## Open questions for the team

1. **Synergy:** how do synergy passives count toward team power? Not at all, only through average strength, or as a
   bonus when the right heroes are together? Same for passives that need a certain team.
2. **Tip gap:** how big a gap triggers the tip? Today it is below 80% of recommended, marked as an example. A gap
   against enemy power would need its own value.
3. **Position:** where exactly do the numbers sit? In battle, settings, shop and social are already top left and the
   turn order bar is top middle. Top right looks free in the code; not checked on a phone.
4. **Balance updates:** how does power update when balance changes? `StagePower.luau` follows the nightly baseline
   after a manual script run; `STRENGTH` is changed by hand. Should one script remake both, plus
   enemy power? Is it fine if a player's power drops after a balance patch?
5. **Hero strength:** average teams or best teams, which mix of campaign, PvP and bosses, and small or big gaps
   between heroes?
6. **Defeat screen:** does it switch from "Recommended" to enemy power? Do "Under-powered." and the red or green color
   stay, change or go?
7. **Row bonus:** it raises only health or only attack. How much hero power is that worth?
8. **Modes:** campaign only at first, or every mode? Duo Tower has two teams on one side.
9. **Stars and evolutions:** should stronger passives from stars, and evolutions, count?

## Work split (after an OK)

**Front end (UI)**
- Battle: both numbers (`BattleUI.client.luau`, hotspot file).
- Team builder: team total that updates on every swap (`TeamBuilder/init.luau`).
- Stage select: both numbers (`HubView/init.luau`, plus the plain fallback in `HubUI.client.luau`, hotspot file).
- Defeat screen, if question 6 changes it: wording and color (`Results.luau`, `LossReason.luau`).
- Check phone, tablet and PC.

**Backend (formula, balancer export, stage data)**
- Balancer export: convert log strength and write the hero strength table as a generated file.
- `Rules.teamPower`: row and Rift Clash adjustments. Use it in `SocialServer.luau` too.
- Enemy power: add the campaign groups to the export (`tests/lune/TeamPower.luau`), add the hero multiplier search to
  `tools/balance/fast.c`, and write the new generated file. Leave `stage_power.luau` and `StagePower.luau` alone.
- No save data change: power is worked out from levels, stars and the team.

**Tests**
- `tests/rules.luau` asserts that team power is the plain sum of hero powers. Update it with the new rules.
- New rules: wrong row lowers power, a second Mythic lowers it, a missing slot adds nothing.
- Enemy power: every campaign stage has one, and it takes no player input (level, slots, heroes).
- `tools/balance/check.py` covers the stage fights too, so `fast.c` still matches the game.
- `tests/autofill.luau`, if `Rules.power` changes, since the fallback auto fill uses it.
- The under-powered cases for `LossReason` in `tests/rules.luau`.
- A check that the generated files match the current balance, so they can't go stale unnoticed.

**Order:** wait for the new hero passives and stats to land, since they change every measured number. Then OK, backend
and tests, UI.
