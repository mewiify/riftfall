# Headless game checks

These run the real game scripts from `src/` on a fake Roblox inside Lune, with test players, so most
"does it still work" questions don't need Studio.

```
lune run tests/headless/run              # every scenario
lune run tests/headless/run shop duo     # only scenarios whose file name contains a word
lune run tests/headless/run -- --verbose # also print notes (unfaked calls, idle threads)
```

A scenario fails on any script error, on a thread stuck on `WaitForChild` or `require`, and on its
own checks. Warnings fail too unless the scenario lists them in `ignoreWarnings`.

## What's in the fake

- `lib/Universe.luau`: one fake Roblox universe with a virtual clock, shared DataStores,
  MessagingService, MemoryStore, accounts and receipts. `u:server()` boots a server from
  `default.project.json`; several servers can run at once. `u:advance(seconds)` moves time.
- `lib/World.luau`: one server. `server:join(userId)` adds a test player and returns a `Client`;
  `server:module("ServerScriptService.Server.X")` requires a module as the server so a scenario can
  read or change its tables; `server:shutdown()` runs BindToClose.
- `lib/Client.luau`: one test player. `client:fire(remote, ...)`, `client:invoke(remote, ...)`,
  `client:received(name)`, `client:buyProduct(id)`, `client:leave()`, and for screens
  `client:loadScreens()`, `client:buttons()`, `client:tap(button)`.
- `lib/Stores.luau`: DataStore, OrderedDataStore and MemoryStore fakes with Roblox's 6 second
  write cooldown and atomic UpdateAsync. `u:failStores({ service = "DataStore", times = 50, message = "503: ..." })`
  makes them fail; `u:clearFailures()` ends the outage.
- `lib/Layout.luau`: works out where the GUI ends up on a phone screen, for universes made with
  `device = "phone"` (iPhone 16 held sideways). `21_phone_sizes` uses it to check text and button sizes.
  Text sizes are estimates; Studio's device emulator has the last word.
- `lib/Scheduler.luau`: the virtual clock. A thread that pauses on something the fake doesn't run
  (a raw `coroutine.yield` or a Lune call) is reported as an error, so a missing fake is loud.
- `api/members.json`: the Roblox class list the fake checks property names against.
  `lune run tests/headless/api/update` refreshes it.

## Adding a scenario

Copy one in `scenarios/` and keep it short. Every scenario gets `t.universe(opts)`, `t.check(ok, msg)`,
`t.equal(got, want, msg)`, `t.note(msg)` and `t.clean(u, { allowErrors, ignoreWarnings })`.

## Lune rules for lib code

Inside a game thread, Lune's `fs` calls and `require` pause to Lune's own scheduler and let the
thread escape the fake clock. So every lib file puts its `require`s at the top, and game files are
read once up front through `lib/Files.luau`.

## What still needs Studio

Looks (layout, art, animation), sound, physics and feel. The fake checks that scripts run and react,
not how the game looks.
