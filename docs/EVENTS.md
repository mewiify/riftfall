# Seasonal events

An event is one data file in `src/shared/Events/`. It gives the game an endless event tower that pays a currency, and
a banner where players spend it for a chance at an event hero. The winter event is `Winter.luau`.

## Add an event

1. Copy `docs/event-template.luau` to `src/shared/Events/<Name>.luau`, for example `Spring.luau`.
2. Replace every `"TODO"` and `-1`. Look at `Winter.luau` for examples. `id` is the file name.
   Prices, odds, rewards, names, heroes and dates need an OK from Earl, Gabr or Spencer first.
3. Add the name at the end of `LIST` in `src/shared/Events/init.luau`.
4. Add its odds under `banners` in `src/shared/Progression/SummonTable.luau`, with the same name. They must add up to 100.
   The banner screen's "Odds for each hero" list comes from `EventTower.heroOdds`, so it follows these odds by itself.
5. Give it its own save entry (see below).
6. Run `lune run tests/lune/rules` in the repo folder. It names the file and the field if something is wrong or
   missing. Pull requests run the same test.
7. Play it in Studio, then set `start` and `finish`.

The event hero itself is built like any hero. Set `event = true` on it in `HeroData.luau` (see `SnowglobeKeeper`), so
normal summons never give it.

## Dates

- `start` and `finish` are UTC. The event runs from `start` up to, but not including, `finish`. Two events may not overlap.
- Both `nil` = not scheduled: only Studio can play it.
- The running event is on the Events screen. When none runs, the last one in `LIST` is shown as "Not running now", and
  Studio plays that one. So a name in `LIST` is visible to players as soon as it ships.
- A run that is still going when the date changes pays its own event.

## Save entry

`save` names the two entries in `TEMPLATE` in `src/server/PlayerData.luau` where progress goes:

- `entry`: `{ best = 0, bells = 0 }`, the best floor and the unspent currency. The inside name is `bells` for every event.
- `team`: `{ Front = {}, Back = {} }`, the saved team.

Two events cannot share an entry, and the test fails if an entry is missing. New save entries need an explicit OK
(see `CLAUDE.md`). Never rename or reuse one after players have it: that loses their progress.

## Where things are

| What | File |
|---|---|
| Event data | `src/shared/Events/<Name>.luau` |
| List of events, checks, which event runs | `src/shared/Events/init.luau` |
| Tower and banner rules, the same for every event | `src/shared/Progression/EventTower.luau` |
| Tests | `tests/lune/events.luau`, `tests/winter.luau` |

Some code names still say `winter` (`startWinter`, `winterSummon`, `view.winter`). They mean "the event being shown".
