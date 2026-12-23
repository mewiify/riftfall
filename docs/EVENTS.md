# Seasonal events

An event is one data file in `src/shared/Events/`. It gives the game an endless event tower that pays a currency, and
a banner where players spend it for a chance at an event hero. The winter event is `Winter.luau`.

## Add an event

1. Copy `docs/event-template.luau` to `src/shared/Events/<Name>.luau`, for example `Spring.luau`.
2. Replace every `"TODO"` and `-1`. Look at `Winter.luau` for examples. `id` is the file name.
   Prices, odds, rewards, names, heroes and dates need an OK from Earl or Gabr first.
3. Add the name at the end of `LIST` in `src/shared/Events/init.luau`.
4. Add its odds under `banners` in `src/shared/Progression/SummonTable.luau`, with the same name. They must add up to 100.
   The banner screen's "Odds for each hero" list comes from `EventTower.heroOdds`, so it follows these odds by itself.
5. Give it its own save entry (see below).
6. Run `lune run tests/lune/rules` in the repo folder. It names the file and the field if something is wrong or
   missing. Pull requests run the same test.
7. Play it in Studio, then set `start` and `finish`, in the file or in live config (below).

The event hero itself is built like any hero. Set `event = true` on it in `HeroData.luau` (see `SnowglobeKeeper`), so
normal summons never give it.

`banner.featured` (optional) lists normal heroes that the banner's other pulls give more often, one per rarity, for
example `{ "FrostKnight", "IceFisher" }`. Each gets the share of its rarity in `Config.Featured.share`.

## Floor rules and floor rewards (optional)

- `tower.rules`: rule ids from `src/shared/Progression/Tower.luau` (for example `"Chilled"`, `"ChillProof"`). The event
  tower uses them in turn on the floors where the normal Tower has a rule (every 5th floor), two on boss floors from
  floor 60. Two rules that never share a floor (`CONFLICTS` in Tower.luau) can't both be in the list. Leave it out to
  use the normal Tower's rules.
- `tower.milestones`: rewards paid once per event, the first time a player clears that floor, for example
  `{ floor = 10, gems = 300, cores = 1 }`. Each pays `gems`, `gold` or `cores`. They are worked out from the saved best
  floor, so they need no save entry. Floors go up in order.
- `tower.everyFloorAfter`: every floor above `floor` pays this once per event, for example
  `{ floor = 50, gems = 200, gold = 1500 }`. `floor` is at or above the last milestone floor.

## Dates

- `start` and `finish` are UTC. The event runs from `start` up to, but not including, `finish`. Two events may not overlap.
- Both `nil` = not scheduled: only Studio can play it.
- The running event is on the Events screen. When none runs, the last one in `LIST` is shown as "Not running now", and
  Studio plays that one. So a name in `LIST` is visible to players as soon as it ships.
- News lists the running event by itself. A `news` entry whose title names its tower or banner replaces that line.
- A run that is still going when the date changes pays its own event.

## Live config (no update needed)

The winter event ships with its dates: January 10 to the end of January 24, 2027, US Eastern time (`Winter.luau`).
A live config entry moves them without an update.

The team can change an event's dates, banner heroes, pull costs and floor rewards on the Creator Hub, without a game
update: open the experience's **Configs** page and add an entry named `events`, type JSON. Leave a field out to keep
what shipped in the event file.

```json
{
  "Winter": {
    "start": "2026-12-21",
    "finish": "2027-01-11 18:00",
    "heroes": ["SnowglobeKeeper"],
    "pullCost": 100,
    "tenPullCost": 1000,
    "milestones": [{ "floor": 5, "gems": 300 }, { "floor": 10, "gems": 500, "cores": 2 }],
    "everyFloorAfter": { "floor": 50, "gems": 200, "gold": 1500 }
  }
}
```

- Dates are UTC: `"YYYY-MM-DD"` (midnight) or `"YYYY-MM-DD HH:MM"`. A date left out keeps the one in the event file.
- `heroes` can only name heroes already in `HeroData.luau` with `event = true`. New event heroes still need an update
  (and the team's OK).
- The same checks as the event files run on it. A wrong entry is refused for that event, which keeps what shipped,
  and the server output says why (search the Developer Console for `live config events`).
- Servers pick up a change within a few minutes. Players' screens follow.
- Code: `Events.setLive` in `src/shared/Events/init.luau`, `src/server/LiveEvents.server.luau`,
  `src/client/LiveEvents.client.luau`. Tests: `tests/lune/live_events.luau`.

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
| Tests | `tests/lune/events.luau`, `tests/winter.luau`, `tests/lune/winter_floors.luau` |

Some code names still say `winter` (`startWinter`, `winterSummon`, `view.winter`). They mean "the event being shown".
