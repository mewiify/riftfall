---
type: research
date: 2026-12-16
tags: [research, combat, speed]
---
# Speed Test 2026-12-16

Earl asked: "Is speed really that important?" Mechanics ran about 150,000 simulated fights on the game's real combat code (commit c155c1d), auto play on both sides, through three parallel tests. This led to [[D-115 Speed and Fair Ties]] and [[D-116 First-Strike Passives]].

## Why speed matters less than it looks
Every unit acts exactly once per round. Speed only decides the order inside a round, never how many turns you get. Hero speeds run 88 to 120 and enemy speeds 80 to 112, so most heroes already act before most enemies, and extra speed soon has nothing left to change.

## Results
**One hero boosted** (change in win rate, equal-team fights)

| Boost | +10% | +20% | +40% |
|---|---|---|---|
| Speed | +1.8 | +2.2 | +2.5 |
| Attack | +2.4 | +5.9 | |
| Health | +3.2 | +5.7 | |

+20% speed on one hero is worth about +9% attack. Gains most: Frost Knight, Beekeeper, Alchemist, Herbalist, Stoker. Gains nothing: Acrobat, Conductor (already fastest). Slightly worse: Baker, Bellringer (they heal or cleanse before anything has happened).

**Campaign, Tower, bosses** (change in power needed to win)

| Change | Campaign | Tower 1-100 | Bosses |
|---|---|---|---|
| Speed +20% | about -1% | -1% to -1.5% | about 0% |
| Speed -20% | about +6% | +5% to +7% | +6% (mini-bosses) |
| Attack +20% | about -9% | about -9% | -9% to -10% |
| Health +20% | about -8.5% | about -8.5% | |

Losing 20% speed costs about 1.5 to 3 hero levels. Speed helps most against fast Lurkers (floors 17, 28, 39...) and the Swift rule; being slow hurts most on 3-Slinger floors (7, 41, 52...).

**Equal-stat duels:** speed decides about 1 fight in 6. Average team speed has almost no link to win rate (r = 0.02); kits and team makeup decide.

## Problems found
- **Speed ties always went to the player side**, which won about 80% of mirror matches. Fixed by D-115.
- For PvP and Duo Tower later: the 60-round limit counts as a player loss, both teams dying on the same turn counts as a player win, and Tower rules only ever help the enemy side.
- The Clock Boss text "break it before my next turn" is not a speed check: every hero gets exactly one turn in between. The median team also needs nearly max power to beat it.
- The late Tower (about floor 85+) needs more than max power for the median team, and difficulty jumps between some floors (7 to 8, 58 to 59).
- The code uses Burn = 50% of attack per turn; earlier notes say 30% was approved with Pyre (D-080). Not resolved yet.

Sent to the Boss challenges, Tower and Duo Tower threads for their areas.
