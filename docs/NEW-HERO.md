# Adding a new hero

One command sets up a draft hero with placeholders. Run it from the repo folder, on your own branch. It needs
[Lune](https://lune-org.github.io/docs) 0.11.2.

```powershell
lune run tools/new-hero "Snow Fox" Epic DPS
```

- **Name**: letters and spaces, first letter a capital. The id in the code becomes `SnowFox`.
- **Rarity**: Common, Rare, Epic, Legendary or Mythic.
- **Role**: DPS, Tank, Support or Healer.
- **Row** (optional, last): Front, Back or Either. Tanks start in Front, everyone else in Back.
- Add `--dry-run` to check that it would work without changing anything.

It edits hotspot files, so claim them in `docs/WORKING_ON.md` first: `HeroData.luau`, `Evolutions.luau`, `BattleEngine.luau`
and `tools/balance/fast.c`.

## What it makes

| Where | What |
|---|---|
| `src/shared/Combat/HeroData.luau` | The hero with 10 health, 10 attack, 10 speed, a grey color, an empty passive, its skills, its role, and the draft line |
| `src/shared/Combat/Evolutions.luau` | Two empty evolution paths |
| `src/shared/Combat/BattleEngine.luau` | An empty place for each skill's code |
| `tools/balance/fast.c` | The skill names, so the balance simulator can read the hero |
| `art/HeroSheets/<Id>/TODO.md` | The list of everything left to do, art included |

A Common gets no skill, a Rare 1, an Epic or Legendary 2, a Mythic 3. Until the art is in, the game draws its
"Art coming" sketch.

## Finish the hero

Work through `art/HeroSheets/<Id>/TODO.md`. `git grep -n TODO` finds the placeholders. The numbers, kit, story and art need an OK
from Earl, Gabr or Spencer, as always. Then run:

```powershell
lune run tests/lune/rules
```

```powershell
lune run tests/nightly/run
```

For balance tests, export again and rebuild `fast.exe` (see `tools/balance/README.md`). If you give the passive a new id,
add it to the `PASSIVES` list in `fast.c` too.

The nightly tests warn that the number of heroes changed. Once that is meant, run them with `--update-baseline`.

## Putting it in summons

The line `HeroData.<Id>.event = true` keeps the hero out of every normal summon pool. Delete it when the hero is approved.
The rule tests fail if that line is gone while a passive or skill text still says TODO.

For a hero that should only come from an event, keep the line and remove its TODO comment.

**Don't merge a draft into `main`.** It can't be summoned, but players would see it in the Index, and the random teams
in the balance tests would include it.

## Undo

If nothing is committed yet, undo the four edits and delete the art folder. This also drops any other unsaved change in
those files:

```powershell
git restore src/shared/Combat/HeroData.luau src/shared/Combat/Evolutions.luau src/shared/Combat/BattleEngine.luau tools/balance/fast.c
```

```powershell
Remove-Item -Recurse art/HeroSheets/<Id>
```

If it is committed, use `git revert` on that commit.

## If the command says a file has changed

It looks for fixed pieces of text to know where to insert. If someone reworded one, nothing is written and the message
shows which text is missing. Update it in `tools/new-hero.luau`.
