# Save and rejoin test (10 steps)

Run before the beta wipe and before any update that touches saves. Use a **private test place** whose
DataStores you can lose (Game Settings > Security > Enable Studio Access to API Services = on), never the
live game. Studio without API access keeps saves in memory only, so steps 3 onward need API access or a
private server. Write down your gold, gems, XP, stage and one hero's level before each step.

| # | Do this | Check |
|---|---------|-------|
| 1 | **New player.** Join with an account that has never played this place. | You start at stage 1 with the 3 starter heroes and the starting gold and gems; the guided first battle starts. Output shows no ProfileStore warnings. |
| 2 | **Earn.** Win 2 campaign stages, level a hero once and do one summon. | Gold, gems, XP, stage and the hero's level change on screen as expected. |
| 3 | **Leave and rejoin.** Leave normally, wait 10 seconds, join again. | Everything from step 2 is still there (stage, hero level, the summoned hero, gold, gems). |
| 4 | **Quick rejoin.** Leave and rejoin within 2 seconds. | You load in (it may take up to about a minute while the old server lets go of the save). No progress lost, and you are not kicked. |
| 5 | **Two servers.** Join server A. In a second Studio or client, join server B with the same account while still in A. | Server A kicks you with "Your data was loaded on another server". Server B loads your save with the latest progress from A. |
| 6 | **Shutdown while saving.** Earn something, then at once end the server (Studio: stop the test; live private server: Shut Down from the game page). | On the next join the progress from just before the shutdown is there. Output shows no "save failed" errors. |
| 7 | **Crash without a clean save.** Earn something, wait over 5 minutes (one autosave), earn more, then kill the server process (Studio: close Studio from Task Manager). | Rejoin after about a minute: progress up to the autosave is there; at most the last 5 minutes are missing. The save is not locked forever (you can load within about 1 minute). |
| 8 | **Buy, then leave.** In a private server, buy a gem pack (a real Developer Product; Studio test buys skip the receipt path), then leave right away. | On rejoin the gems are there once. The purchase is not paid twice, and the receipt id is in your save's shop receipts list. |
| 9 | **Buy while loading.** Prompt a purchase and complete it while your save is still loading after a server hop (or with a second session). | Roblox retries the receipt; you get the gems exactly once after the save has loaded, never twice and never zero. |
| 10 | **Old save.** Load a save made by an older build (or a save with a hero removed from HeroData), then rejoin on the current build. | The save loads, version is the current SaveMigrations version, every hero is still there (a removed hero waits in retiredHeroes and comes back when it returns), and nothing else changed. |

Automated part: `lune run tests/lune/rules` runs `tests/saves.luau` (every old save version migrates with
all heroes kept) and `tests/wipe.luau` (the private-test wipe).

## Beta wipe (D-165), only with Earl or Gabr's OK

1. Put the testers' Roblox user IDs in `src/server/BetaTesters.luau`.
2. In Studio with API access to the game (the dev panel's requests only work in Studio), from the client command bar:
   `game.ReplicatedStorage.RiftfallRemotes.DevRequest:InvokeServer("betaWipe", { dryRun = true })`
   and read the dry-run list in the server Output. Nothing is changed.
3. Ask testers to leave the game. Then, still in Studio with API access, run
   `DevRequest:InvokeServer("betaWipe", { dryRun = false, confirm = "WIPE PRIVATE TEST SAVES" })`.
   It also clears their Weekly Challenge score for this week, so the old score can't pay the new save.
4. Check the Output: each wiped ID is listed; anything skipped says why (run again for those).
5. Join as one tester: fresh save, and the Founder Frame shows as owned in the shop.
