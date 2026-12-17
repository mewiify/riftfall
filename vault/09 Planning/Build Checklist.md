---
type: planning
status: proposed
updated: 2026-12-15
---
# Riftfall: Build Checklist

Every task left to build Riftfall, with an effort score and what counts as finished.

- **Live page with current ticks, percent and time estimates:** https://claude.ai/artifact/SjHHEp3ZdkmvwECvuMC1ny
- **Full plan behind the tasks:** https://claude.ai/artifact/GnGDC2TGKJGMspPFh5L2n6

> [!warning] A listed task is not approval to build it
> The task list comes from a proposed blueprint. Earl still approves each design first. Approved rules are in the [[Decision Log]].

## Where it stands on 2026-12-15
- Full launch: 26% done (189 of 730 effort points)
- Public beta: 42% done
- Estimates: public beta in 1 to 2 weeks, full release in 3 to 5 weeks. These assume the pace of the first three days, or half of it.

## How to use this note
1. The ticks below are a copy from 2026-12-15. If this note and the live page differ, trust the live page.
2. When you finish a task and it fully meets its "done when" text, tick it on the live page and here. Drafts and partly built features do not count.
3. To tick the live page from Claude, use the artifact database tool `db_write` on slug `d05bbcdb-a0a3-490c-950a-4e41d7b65fa2`: op `set`, path `status/<task id>`, data `{"done": true, "by": "auto", "at": "<UTC time>"}`. If the record already exists, read its version first and pass it as `ifVersion`.
4. Never change a record whose `by` is `owner`. Earl set it by hand.
5. A daily check at about 9:12 PM ticks finished work on the live page. It does not edit this note.

Effort points are estimates by Claude. The task id is in code style at the end of each line.

## Already in the game

- [x] **Turn-based battle engine** (13 pts): Server runs speed-ordered fights `engine`
- [x] **Formation and personal row bonuses** (5 pts): 2 front, 3 back, bonuses apply in battle `formation`
- [x] **Shared effects and Taunt** (8 pts): All seven effects plus Taunt work in the battle engine `effects`
- [x] **28 hero kits** (20 pts): Every launch hero can fight `kits`
- [x] **Manual play, auto and battle speed** (5 pts): Player can choose actions, switch auto and change speed `manual-auto`
- [x] **Win and loss screen with rewards** (3 pts): The fight ends with a result and its rewards `results-basic`
- [x] **Balance simulator** (5 pts): Compares teams using the real battle rules `simulator`
- [x] **Battle hub and menus** (8 pts): Campaign, modes, units, Index and summon open from the hub `hub`
- [x] **Team builder with auto-fill** (5 pts): Teams can be built, saved and auto-filled `builder`
- [x] **Hero Index** (3 pts): Shows owned and missing heroes `index`
- [x] **Keyword hints** (2 pts): Tapping a keyword explains it `keywords`
- [x] **Player levels and unlocks** (3 pts): XP opens team slots and features `levels`
- [x] **Hero levels to 30 with refunds** (3 pts): Gold and Cores raise heroes, reset returns 80% `hero-levels`
- [x] **Stars from duplicates** (2 pts): Each star adds 15% stats `stars-basic`
- [x] **Basic summons and pity** (5 pts): Single and ten pulls with pity per rarity `summon-basic`
- [x] **Offline gold and XP** (2 pts): Pays up to 12 hours (D-128) `offline-basic`
- [x] **Player saving code** (5 pts): Progress loads and saves with ProfileStore `saving-code`
- [x] **Chapter 1 stages** (5 pts): 10 stages are playable `chapter1`
- [x] **Chapter 2 stages** (5 pts): 10 stages are playable `chapter2`
- [x] **First 7 regular enemies' rules** (5 pts): Seven regular enemies fight with their own rules `enemy-kits`
- [x] **Tower with floor rules** (10 pts): Endless floors with rotating rules and boss floors `tower`
- [x] **Clock Boss and Timekeeper shards** (8 pts): Boss Challenge, shard drops and auto replay work `clock-boss`
- [x] **Guided first battle** (5 pts): New players fight with Guard and Pyre, then summon `first-battle`

## Phase 0: Secure the base

- [x] **Back up the uncommitted art and interface work** (1 pt): Earl approves it, then git shows no uncommitted files in the game repo `backup`
- [ ] **Publish a private test build** (2 pts): A private Roblox place runs the current game `private-test`
- [ ] **Pass ten save and rejoin tests** (3 pts): Ten rejoins and a server move keep all progress, recorded in the vault `save-test`
- [ ] **Test on an older phone** (3 pts): Memory, loading and text size measured on a real phone, recorded in the vault `phone-test`
- [ ] **Move art to a phone-safe delivery method** (8 pts): A chosen method is recorded and the finished heroes load through it `art-delivery`
- [x] **Bring the vault up to date** (2 pts): Hero count, roadmap and open questions match the game `vault-update`

## Phase 1: Prove the fun

- [ ] **Smart auto** (8 pts): Every ability has one plain condition for when auto uses it `smart-auto`
- [ ] **Focus target** (4 pts): Tapping an enemy makes heroes prefer it where rules allow `focus`
- [ ] **Combo detection** (8 pts): The engine names moments when two heroes help each other `combo-detect`
- [ ] **Rift meter and Surge** (8 pts): Combos fill a meter that gives one extra action `rift-meter`
- [ ] **Results that explain why you lost** (4 pts): The result screen lists combos and the main mistake `loss-reason`
- [ ] **Battle log and statistics** (4 pts): Damage, healing and effects can be reviewed after a fight `battle-log`
- [ ] **Rebalance all 28 heroes by rarity** (8 pts): Simulator scores fall inside the blueprint's bands for each rarity `rebalance`
- [ ] **Test the new combat with ten new players** (4 pts): Eight of ten can name a combo and explain a loss, recorded in the vault `fun-test`

## Phase 2: Make the beta complete

- [ ] **Automatic summoning** (8 pts): Free summons run in batches, speed up by chapter and run offline `auto-summon`
- [ ] **New odds, pity and star costs** (4 pts): The blueprint's rarity odds, limits and duplicate costs are live `new-odds`
- [ ] **Full odds list** (2 pts): Every hero's percentage shows before a summon `odds-list`
- [ ] **Star cosmetics** (5 pts): Each star unlocks its cosmetic `star-looks`
- [ ] **Combo Codex** (6 pts): Discovered combos have pages and missing ones have hints `codex`
- [ ] **Daily tasks and weekly goals** (6 pts): Three daily tasks and five weekly goals pay gems `daily`
- [ ] **First-week rewards** (3 pts): Seven non-consecutive rewards can be claimed `first-week`
- [ ] **Daily Timekeeper chance** (1 pt): The first boss win each day uses the 5% roll `daily-shard`
- [ ] **Daily Riddle with 30 puzzles** (8 pts): One preset puzzle fight a day, with 30 ready `riddles`
- [ ] **Practice mode** (3 pts): No-reward fights with restart tools `practice`
- [ ] **Settings and accessibility** (5 pts): Sound, text, motion and controls can be changed and are saved `settings`
- [ ] **Sound and music** (13 pts): Battles, menus and bosses have sound effects and music `audio`
- [ ] **Analytics and live values** (5 pts): Key steps are tracked and values can change without an update `analytics`
- [ ] **Improved tutorial** (4 pts): Teaches Focus, the Rift meter and the Codex `tutorial`
- [ ] **Hub with your team in the chapter scene** (5 pts): The hub shows the player's own heroes between battles `hub-scene`
- [ ] **Enemy preview beside the team** (2 pts): Enemies are visible while building a team `scout`
- [ ] **Phone layout for every screen** (5 pts): All beta screens pass a real phone check `phone-layout`
- [x] **Guard art** (5 pts): Animated cutout is playable `art-guard`
- [x] **Herbalist art** (5 pts): Animated cutout is playable `art-herbalist`
- [x] **Stoker art** (5 pts): Animated cutout is playable `art-stoker`
- [x] **Tracker art** (5 pts): Animated cutout is playable `art-tracker`
- [x] **Warden art** (5 pts): Animated cutout is playable `art-warden`
- [x] **Pyre art** (5 pts): Animated cutout is playable `art-pyre`
- [x] **Brawler art** (5 pts): Animated cutout is playable `art-brawler`
- [x] **Skater art** (5 pts): Animated cutout is playable `art-skater`
- [x] **Sniper art** (5 pts): Animated cutout is playable `art-sniper`
- [x] **Alchemist art** (5 pts): Animated cutout is playable `art-alchemist`
- [ ] **Falconer art** (5 pts): Animated cutout is playable `art-falconer`
- [ ] **Mason art** (5 pts): Animated cutout is playable `art-mason`
- [x] **Beekeeper art** (5 pts): Animated cutout is playable `art-beekeeper`
- [ ] **Ice Fisher art** (5 pts): Animated cutout is playable `art-icefisher`
- [ ] **Baker art** (5 pts): Animated cutout is playable `art-baker`
- [ ] **Lamplighter art** (5 pts): Animated cutout is playable `art-lamplighter`
- [x] **Frost Knight art** (5 pts): Animated cutout is playable `art-frostknight`
- [ ] **Timekeeper art** (5 pts): Animated cutout is playable `art-timekeeper`
- [x] **Grunt enemy art** (4 pts): Animated cutout is playable `enemy-grunt`
- [ ] **Slinger enemy art** (4 pts): Animated cutout is playable `enemy-slinger`
- [ ] **Brute enemy art** (4 pts): Animated cutout is playable `enemy-brute`
- [ ] **Mender enemy art** (4 pts): Animated cutout is playable `enemy-mender`
- [ ] **Shieldbearer enemy art** (4 pts): Animated cutout is playable `enemy-shieldbearer`
- [ ] **Spitter enemy art** (4 pts): Animated cutout is playable `enemy-spitter`
- [ ] **Lurker enemy art** (4 pts): Animated cutout is playable `enemy-lurker`
- [ ] **Art for the three beta bosses** (15 pts): Both chapter bosses and Clock Boss have finished animated art `boss-art-beta`
- [ ] **Scenes for chapters 1 and 2, Tower and Clock Boss** (10 pts): Four approved backgrounds are in the game `scenes-beta`
- [ ] **New player hour test** (2 pts): A new player plays for an hour without help or a blocked path `beta-hour`

## Phase 3: Run the public beta

- [ ] **Complete Roblox's public release steps** (3 pts): Verification, two-step login, questionnaire and review are finished `public-steps`
- [ ] **Open the public beta** (3 pts): Invited testers, then the public, can play `beta-live`
- [ ] **Fix what the beta finds** (13 pts): Two weeks with no known progress loss and 30% next-day return `beta-fixes`

## Phase 4: Build the full launch

- [ ] **Friendly Duel** (10 pts): Two players can fight live with equal stats `duel`
- [ ] **Rejoin a shared battle** (5 pts): Auto plays for a missing player, who can return `rejoin`
- [ ] **Quick signals** (2 pts): Partners can communicate without typing `signals`
- [ ] **Duo Tower** (15 pts): Two teams climb together, with a weekly race `duo`
- [x] **Chapters 3 to 5** (15 pts): 30 more stages are playable `chapters35`
- [ ] **Main story scenes** (10 pts): Short scenes run across all five chapters `story`
- [ ] **Hero backstories** (6 pts): Each launch hero has three entries `backstories`
- [ ] **Eight more regular enemies with art** (40 pts): Eight new enemies fight and have finished art `enemy-new`
- [ ] **Three campaign bosses and two challenge bosses** (30 pts): Five more bosses fight and have finished art `bosses-launch`
- [ ] **Scenes for chapters 3 to 5** (8 pts): Three approved backgrounds are in the game `scenes-launch`
- [ ] **Brewer art** (5 pts): Animated cutout is playable `art-brewer`
- [ ] **Drummer art** (5 pts): Animated cutout is playable `art-drummer`
- [x] **Acrobat art** (5 pts): Animated cutout is playable `art-acrobat`
- [ ] **Bellringer art** (5 pts): Animated cutout is playable `art-bellringer`
- [ ] **Lancer art** (5 pts): Animated cutout is playable `art-lancer`
- [ ] **Storm Caller art** (5 pts): Animated cutout is playable `art-stormcaller`
- [ ] **Duelist art** (5 pts): Animated cutout is playable `art-duelist`
- [ ] **Puppeteer art** (5 pts): Animated cutout is playable `art-puppeteer`
- [ ] **Conductor art** (5 pts): Animated cutout is playable `art-conductor`
- [ ] **Riftwalker art** (5 pts): Animated cutout is playable `art-riftwalker`
- [ ] **Hero Mastery** (8 pts): Using a hero earns looks and story `mastery`
- [ ] **Hero levels to 50** (2 pts): The cap rises with chapters 3 to 5 `level50`
- [ ] **Achievements and collection score** (5 pts): Permanent goals and Index milestones pay rewards `achievements`
- [ ] **Player profiles** (5 pts): Players can view each other's identity and team `profiles`
- [ ] **Friends and parties** (5 pts): Players can join, compare and stay together `friends`
- [ ] **Guilds** (13 pts): Weekly goals, guild board and management work `guilds`
- [ ] **Leaderboards** (5 pts): Friends, Duo and guild boards use server-checked results `boards`
- [ ] **Shop and cosmetics** (13 pts): Purchases, previews and receipts pass a test order and a retry `shop`
- [ ] **Purchase policy checks** (4 pts): Sales adapt to what each player is allowed to buy `policy`
- [ ] **Season track** (8 pts): A free first-season track works at launch; the paid track comes later ([[D-135 Launch Shop]]) `season`
- [ ] **First seasonal event** (13 pts): A three-week story, rule and hero can run `event`
- [ ] **Controller support** (5 pts): Every action works without touch `controller`
- [ ] **News and update page** (2 pts): Events, changes and known problems are listed `news`

## Phase 5: Live PvP update

- [ ] **Casual and Ranked PvP** (20 pts): Cross-server equal-stat matches run with seasons `pvp`
- [ ] **Replays** (8 pts): A stored fight can be watched and shared `replays`
- [ ] **Two more languages** (6 pts): All text comes from one table in three languages `translation`

## Phase 6: Later updates

- [ ] **Rift Run** (15 pts): A solo build-as-you-go run is playable `rift-run`
- [ ] **Traits** (8 pts): Each hero can hold one random personal bonus `traits`
- [ ] **Gear** (13 pts): Each hero can wear a weapon and a charm `gear`
- [ ] **Trading** (10 pts): Safe exchange of event heroes and cosmetics `trading`
- [ ] **Gauntlet** (8 pts): Three teams fight linked bosses `gauntlet`
- [ ] **Guild Expedition** (13 pts): Guilds share a weekly map `expedition`
- [ ] **Rift Lab** (6 pts): Short tests of strange rules `lab`
- [ ] **Spectating** (5 pts): Players can watch a friend in the same server `spectate`
- [ ] **Rework all units** (40 pts): Earl has approved every hero's reworked kit and the new kits are in the game `rework-units`
