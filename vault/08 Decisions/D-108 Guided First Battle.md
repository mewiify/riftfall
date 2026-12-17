---
type: decision
id: D-108
status: approved
date: 2026-12-15
tags: [decision, onboarding]
---
# D-108 Guided First Battle

## Decision (approved by Earl)
- A chibi hero pops up in the bottom right and walks a new player through a bare-bones battle.
- **Guard is the guide for now.**
- Guard is large, comes out of the bottom of the screen cut off at about mid-thigh, and faces the center.
- The side buttons are hidden during the tutorial.
- Guard starts to explain synergies, then gets sad because the team has none.
- **Pyre comes in as a second tutorial chibi**, says she can help, and is added to the team for the tutorial only.
- This is the first guided battle from [[D-066 Onboarding]].

## How it works now (Claude's wording and numbers)
1. Guard says hello.
2. The turn order bar lights up.
3. The player taps Attack for Guard, and the Grunts hit back.
4. Guard starts on synergies, then is sad that the team has none.
5. Pyre pops up on the left and offers to help. She joins the back row.
6. The player taps Flare, which Burns every enemy.
7. Stoker hits a Burning enemy for double damage. Guard calls it a synergy and says to pick heroes that help each other.
8. The player taps Protect.
9. The player taps Detonate to turn all the Burn into one hit.
10. The player picks the next move and the fight ends in a win.
11. Pyre leaves, and Guard points at Summon 10. The starting gems cover it. (Approved later: the game should also say Pyre is a Legendary you can summon. [[D-149 Pyre After the Tutorial]])

- Only the lit control works during a lesson. The hero bar and Attack button move left to make room for Guard.
- It plays once for brand new players. Skip ends it for good. Leaving the game half way starts it over.
- The fight starts as Guard, Herbalist and Stoker against two Grunts, and Pyre joins after round 1. It lasts about 4 rounds. It pays nothing.
- Rows, leveling and Auto are not taught yet.

Code: `Tutorial.client.luau`, `Progression/Tutorial.luau`, `runTutorial` in `BattleService`, commit bdbd0f6, then a8cf92e, 347368c and 73a122d.

![[05 Art and Audio/Assets/Interface/Previews/First-battle.jpg]]
