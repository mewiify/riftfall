# Private test build (plan id `private-test`)

Done when: a private Roblox place runs the current game, published with the team's OK. On Earl's calendar for
Sun Jan 3, so friends can play before release on Sun Jan 10.

**Publishing needs an explicit OK from Earl, Gabr or Spencer** (CLAUDE.md). Publish only from merged,
up-to-date `main`, never from a feature branch. A Claude session never publishes.

## Before you start
- [ ] `main` is up to date and the checks pass: `lune run tests/lune/rules`, `lune run tests/headless/run`,
      `lune run tests/nightly/run`.
- [ ] Nobody else is syncing into the place you will publish (one Rojo sync at a time).
- [ ] The team said OK to this publish, in writing (issue #6 or Discord). Write who and when here: ______

## Steps

| # | Do this | Record | Pass when |
|---|---------|--------|-----------|
| 1 | In Creator Hub, open the existing Riftfall experience under the **Cryptic Art Studios** group. Use this one, not a new one: the beta wipe and the Founder Frame (D-165) work on this game's own saves. | The experience ID. | It is owned by the group and set to **Private**. |
| 2 | On up-to-date `main`, run `rojo build -o private-test.rbxl`, open that file in Studio and use **File > Publish to Roblox As**, picking the Riftfall experience. Don't commit the .rbxl. | The `main` commit you built from (`git log -1 --oneline`). | Publish succeeds. |
| 3 | Game Settings > Security: turn **Enable Studio Access to API Services** on (needed for saves in Studio tests). Leave HTTP off unless the game needs it. | | Saves work in a Studio test of the published place. |
| 4 | Game Settings > Permissions / the group's Roles page: make a role (for example "Tester") with **Play** access to this experience. Invite each friend to the group and give them that role. Roblox's own guide calls this a closed access beta. If your Creator Hub shows **Experience Betas** or an "Invite testers" option, that works too. | Each tester's Roblox name and user ID. | A tester can open the game page and press Play; someone not in the role can't. |
| 5 | Put every tester's user ID in `src/server/BetaTesters.luau` (one line each, with a note of who they are) in a small PR. This is the list the beta wipe resets and gives the Founder Frame. | PR number. | PR merged. |
| 6 | Join the published place yourself on PC. Play the guided first battle, one summon and stage 1-2. | Any errors in the F9 console (Server and Client tabs). | No red errors; the first battle, summon and 1-2 all work. |
| 7 | Leave and rejoin. | Gold, gems, stage before and after. | Progress kept. |
| 8 | Check the Dev panel is hidden for a tester account (it shows only in Studio). | | A tester sees no DEV tab and no F2 panel. |
| 9 | Check Robux items say "Not on sale yet" (product IDs aren't set up until Jan 9). | | No real purchase prompt opens. |
| 10 | Send testers the link plus the "what to try" list below. | Date sent. | |

## What to tell testers
Play like you normally would for 20 to 60 minutes. Try the first battle, summons, the campaign, the Tower and
the Daily Challenge. Tell us anything that confused you, felt slow, too hard, or broke, and where you were.
Progress in this test is wiped before release, and every tester gets the Founder card frame.

## Results
Date: ______ · Built from commit: ______ · Testers invited: ______ · Problems found: ______
