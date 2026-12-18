---
type: planning
status: proposed
updated: 2026-12-15
---
> [!warning] Proposal, not canon
> This is a dated copy of the full blueprint from 2026-12-15. The live version, which can change, is at https://claude.ai/artifact/GnGDC2TGKJGMspPFh5L2n6. Approved rules are in the [[Decision Log]]. What is built is tracked in [[Build Checklist]].

# Riftfall: complete game blueprint

Dec 15, 2026 · @Earl

**Riftfall should be the auto-battler where every win has a readable reason: one hero sets something up, another pays it off, and the player found that pairing themselves.** The combat, the 28 hero kits and three modes already exist. The finished game needs a stronger reason to experiment, a steady income after the campaign, enemy art, sound, and people to play with.

## How to read this blueprint

Everything here is a proposal until Earl approves it. Systems marked **Built** were found in the code on 15 December 2026. Names for new places, enemies, bosses, modes and combos are working labels. Numbers for new systems are starting points for playtests.

### Changes to what is already decided or built

Most of this plan builds on approved decisions. These are the places where it changes or adds to them.

| Today | Proposed | Why |  |
| --- | --- | --- | --- |
| Each star adds 15% health and attack | Each star keeps 15%, plus cosmetic rewards | Gems will be sold for Robux, and duplicates come from summons. At 15%, buyers can get up to a 60% stat lead outside PvP. That gives people a reason to spend, while the game stays fully playable for free. |  |
| Rarity means a richer kit, not more power (D-024) | Rarer heroes are also somewhat stronger, except in equal-stat modes | Rare pulls should feel powerful, while good lower-rarity teams stay close |  |
| Auto uses the first ready ability (D-062) | Each ability gets one plain condition for when auto should use it | Support heroes look weak mostly because auto wastes their timing |  |
| Abilities pick their own targets (D-012) | Players can tap an enemy to set a Focus | Adds a real decision each turn without adding a button |  |
| No shared combat resource | Combos fill a Rift meter that grants one extra action | Gives the game a signature moment and rewards mixed teams |  |
| Duplicates only raise stars | No change: duplicates only raise stars | Filling the Index should take a lot of summons. Earl chose rarity pity over a new-hero guarantee (D-032), and pity keeps working that way with much larger limits. |  |
| Level cap 30 | Level cap 50, opened by chapters 3 to 5 | One hero needs only 3 Rift Cores to finish today |  |
| Timekeeper shards: 0.1% per win (D-107) | Keep that, and make the first win each day a 5% roll | Active players get a fair path beside all-day farming. It is still never guaranteed. |  |
| Duo Tower and guilds at launch (D-051) | Keep both for full launch, after a smaller public beta | Shared battles are the riskiest work and need a tested base |  |
| Disconnects undecided | Auto plays for the missing player, who can rejoin | Assumption, so the multiplayer design is complete |  |
| First stage clears pay 350 gems and little is repeatable | Free automatic summons reach 1 to 2.5 million a week. First clears pay 200 gems, and regular play adds about 960 gems a week | Players should summon in the millions each week. Summoning should not stop when the campaign does |  |

### Assumptions

- The team stays at Earl, Claude, and Astra for character art.
- The game stays 2D, drawn as interface, and run by the server (D-068, D-069).
- The name Riftfall stays a working title, because another Roblox game uses it.
- Gear and traits come in later updates, not at launch. Heroes, levels and stars are enough to manage across 28 or more heroes at first.

## Part 1: Game overview

### Game concept

Riftfall is a 2D chibi auto-battler RPG on Roblox. Players collect original heroes pulled from other worlds, build teams of five, and watch them fight in a visible turn order while choosing the moments that matter.

The story gives the collecting a reason. A villain's creations, the Strays (first called the Mess, [[D-156 The Mess Renamed the Strays]]), broke loose. He tore open a rift to summon heroes who can clean up for him, and every victory secretly feeds that rift (D-044).

### Core identity: set it up, pay it off

Most team-builders reward matching labels: three knights, two mages. Riftfall rewards cause and effect. Stoker sets an enemy on fire, then hits Burning enemies twice as hard. Ice Fisher makes a Chilled enemy skip its turn. Nothing on the team screen hands out a bonus for matching; the passives do the work.

Three things make that identity stronger than it is today:

- **The Combo Codex** records every pairing the player discovers.
- **The Rift meter** turns varied combos into one big moment per fight.
- **No hidden dice.** The battle engine contains no random rolls. The same teams and the same choices give the same result, so a loss is a puzzle and not bad luck.

### Target player experience

| Moment | What the player should feel |
| --- | --- |
| First five minutes | "I tapped one button and two heroes did something clever together." |
| First loss | "I can see why I lost. I want to swap one hero." |
| New hero | "This makes my old Common useful in a new way." |
| Hard boss | "I saved Detonate for exactly the right turn." |
| Logging off | "I finished what I wanted, and nothing is expiring tonight." |

The audience is teens first, with a first hour that works for younger players and depth that shows itself slowly (D-002). Every screen works on a phone before it grows for PC (D-008).

### Main gameplay loop

Each loop feeds the next one up. A fight gives a reason to change the team, the changed team opens new content, and new content brings heroes that restart the cycle.

*Diagram: Every fight gives a reason to change the team (The main gameplay loop, from scouting to a new challenge)*

### Design pillars

The five approved pillars stay (D-005). This is how each one decides features.

1. **Every hero is a new way to build.** A hero ships only if it creates at least two new pairings with heroes that already exist. Rarer heroes are stronger in the end, but a well-built team of lower-rarity heroes can come close.
2. **Every hero is earnable.** The main collection can be finished without paying, within a stated time.
3. **Readable at a glance.** Any result can be explained from the battle screen or the results screen.
4. **Discovery is rewarded.** The game records and celebrates a first-time combo before it pays out for a win.
5. **Respect the player's time.** Daily play is short and optional, and missed days cost little.

### What makes Riftfall different

- **Deterministic fights.** They make daily Riddles, shareable replays, fair leaderboards and honest PvP possible.
- **A Rift meter that rewards variety.** New combos fill it quickly and repeats fill it slowly, so a clever mixed team beats one trick repeated.
- **Commons that stay useful.** Rarer heroes end up stronger, but a good team of Commons and Rares comes close. Stoker, a Common, currently has the highest strength score in the game, so the balance pass must bring it under the rarer heroes.
- **A borrowed-hero run mode.** Rift Run lets a new player try heroes they do not own, on equal stats.
- **A villain who is also the host.** He explains, complains and takes credit, and the player slowly learns what the victories are for.

**Memorable moments** come from four places: the first time a new combo lands, the extra action that steals a fight, a boss Shield broken one turn before disaster, and a duo partner's Burn set off by your own Pyre.

## Part 2: Current game audit

The base is stronger than its art coverage suggests. Combat, kits and the single-player modes work; the long-term game around them is mostly missing. This audit read the source code, saved-data format, design notes and screenshots. It did not include a new playtest.

### Already implemented

| System | What exists |
| --- | --- |
| Combat | Server-run turns, visible order, 2 front and 3 back, cooldowns, manual and auto, 1x and 2x speed, End Battle |
| Effects | Burn, Poison, Chill, Mark, Regen, Rally, Shield, plus Taunt |
| Heroes | All 28 planned heroes are playable, with passives and up to 3 abilities |
| Campaign | 2 chapters, 20 stages, 7 regular enemies and the Mess Boss |
| Tower | Endless shared floors, a rule every 5th floor, a boss every 10th, its own saved team |
| Boss Challenge | Clock Boss, Timekeeper shards, auto replay, idle rejoin code |
| Growth | Levels to 30, 5 stars, partial refunds, offline gold and XP capped at 8 hours |
| Summoning | Single and ten pulls, odds by rarity, pity for Epic, Legendary and Mythic |
| Onboarding | Guard's guided first battle with Pyre as a guest, then the first ten-summon |
| Screens | Battle hub, Campaign, Modes, Tower, Boss, Units, Index, Summon, keyword hints |

### Partially implemented

| System | What is there | What is missing |
| --- | --- | --- |
| Hero art | 8 heroes have approved animated art | 20 heroes are lettered circles |
| Enemy art | None | All 7 regular enemies and 2 bosses are lettered circles |
| Environments | One painted Rift glade, still a draft look | Other chapters, Tower, boss and menu scenes |
| Phone layout | Menus collapse and sizes adapt | Small text is hard to read, and no real phone test is recorded |
| Saving | Full save format with ProfileStore | Never tested in a published game |
| Idle farming | Moves the player to a new server before the idle cutoff | Cannot be tested until the game is published |
| Social, Events, Settings | Buttons are on screen | No screens behind them |

### Planned but not implemented

Combo Codex, daily tasks, 7-day rewards, campaign story, hero backstories, Duo Tower, guilds, friends features, events, the event and premium collections, cosmetics, the Robux shop, season pass, live PvP, the gauntlet and trading all have approved decisions and no code.

### Completely missing

These have neither a decision nor code: sound and music, achievements, Hero Mastery, battle statistics, replays, a practice mode, accessibility options, controller support, translation, analytics, moderation tools and a beta plan.

### Systems to improve or redesign

1. **Gems run dry.** Campaign stages pay gems once and Tower floors pay once. Boss wins pay none after the first. When a player stops progressing, summoning stops too.
2. **Paid strength needs a free-play check.** A 5-star hero has 60% more health and attack than a 1-star hero. That advantage outside PvP is intended, but no test yet proves free players can clear everything they need to.
3. **Rift Cores have little use.** A hero needs 3 in total to reach level 30.
4. **Manual play is thin at low rarity.** Guard is the only starter with an ability, so many early turns have one option.
5. **Auto undersells support heroes.** The strength scores used by auto-fill run from 0.82 for Herbalist to 1.35 for Stoker.
6. **Bosses repeat.** The Mess Boss ends both chapters and every Tower boss floor.
7. **Timekeeper is mostly an idle farm.** At about 45 seconds a win, five shards take 63 hours on average. One player in ten would need more than 100 hours.
8. **Summon odds need more detail.** The screen shows odds by rarity. Roblox asks for every possible result and its percentage before purchase.

### Important observations

- **Speed is already under control.** Every unit acts once per round, and speed only sets the order. The old worry about speed ruling the game does not apply to the current engine.
- **Ties favor the player.** When two units have the same speed, the player's side goes first. PvP needs a neutral rule.
- **Art is not backed up.** Six heroes' art folders and newer Pyre and Tracker files are on Earl's PC but not on GitHub.
- **Art will need a new delivery method.** Eight heroes use about 16 MB of source files. At that rate, 28 would use about 57 MB of Roblox's 100 MB place limit. The images also load as editable images, which have a strict memory budget on players' devices.
- **Publishing gates shape the launch.** Roblox first releases a game to age-checked players 16 and older. Reaching everyone else needs more steps, listed in Part 13.

## Part 3: Core gameplay systems

A fight has three layers of decision: who you bring, where they stand, and when you spend your best moves. Auto handles the third layer well enough for easy content. Hard content asks the player to take over.

### Match structure

| Phase | What happens | Target length |
| --- | --- | --- |
| Scout | The player sees every enemy, their rows, what they do, and any special rule | 5 to 30 seconds |
| Build | The player picks a saved team or swaps heroes and rows | Optional |
| Fight | Units act one at a time in speed order, once per round | 45 to 90 seconds at 1x |
| Explain | The results screen shows rewards, combos and the main reason for a loss | 5 to 10 seconds |

Riftfall has no shop phase between rounds and no bench. The team is the strategy, and the preparation happens on the Scout screen.

### Team and formation (Built)

A team has two front spots and three back spots. New players start with three spots and unlock the fourth and fifth at player levels 3 and 5. Each hero has a suggested row with a personal bonus, usually 20% health in front or 15% attack in back. A few flexible heroes have a different bonus in each row.

This makes placement a trade. Pyre hits harder in back, but she can stand in front when the team has only one tank.

### Turn order (Built)

A strip at the top shows who acts next. Each living unit acts once per round, fastest first. Only a few special rules, such as Sniper's passive and Timekeeper's Fast Forward, grant an extra action. Chill slows a unit so it acts later in the round, and a hero that skips its turn loses the action entirely.

Keep this rule. It makes speed useful for setup, because a fast Tracker can Mark a target before a slow hitter arrives. It never lets one fast hero take three turns in a row.

### Targeting and Focus (Built, with an addition)

Attacks go to the front row first. Some heroes break the rule: Acrobat jumps to the back and Sniper hunts the weakest. Taunt pulls single-target attacks to one unit.

**Focus** is new. The player taps an enemy to mark it as the team's preferred target. Heroes follow it whenever their normal rules allow, so a front-row attacker still cannot reach the back. It costs nothing, can change on any of the player's turns, and gives starters a decision before they own ability heroes. Auto uses a simple default: finish the weakest reachable enemy.

### Abilities (Built)

Heroes have up to three abilities. A hero uses one ability or a normal attack each turn, and every ability has its own cooldown counted in that hero's turns. Abilities that would do nothing are greyed out with the reason.

**Smart auto** gives each ability one condition, written on the hero card. Examples: "Detonate when Burn would defeat the target, or when it has 3 or more Burns" and "Protect when an ally is below 70% health". Players can read the rule, trust it for easy fights, and beat it with better timing in hard ones.

### The eight shared effects

| Effect | What it does now | Its job in a team |
| --- | --- | --- |
| Burn | 50% of the applier's attack each turn, for 2 turns by default | Fast damage that other heroes can cash in |
| Poison | 15% of the applier's attack for 3 turns; the target deals 10% less damage | Slow damage that also protects |
| Chill | 40% less speed for 2 turns | Delays enemies and sets up freezes |
| Mark | 25% more damage from attacks until an ability hits it | Picks the next target |
| Shield | Absorbs 50% of each hit until it breaks | Buys time, and powers Mason |
| Regen | 5% of max health each turn for 2 turns | Steady recovery |
| Rally | 35% more damage for 2 turns | Creates a burst window |
| Reserved | An eighth effect for a later season | Keeps the approved limit of 8 (D-020) |

Every effect has a plain-language hint when tapped. New heroes must use these before anyone proposes another one.

### Combos and the Codex

A **combo** happens when one hero's effect improves another hero's action. The battle shows its name, a short line linking the two heroes, and a small sound. The Combo Codex then records it.

- **How it works:** undiscovered entries show a silhouette and a hint. Discovered ones show both heroes, the rule and a replay of the moment.
- **Purpose:** it makes learning collectible and answers "what can I build around this hero?"
- **Connections:** each first discovery pays 25 gems, fills the Rift meter faster, and links to the heroes involved. Part 4 lists the launch set.

### The Rift meter and Rift Surge

The cracked rift in the background becomes a shared meter for the player's team. It brightens as combos land.

- **Filling it:** the first time each combo triggers in a fight adds 25 points. Repeats add 5. Basic attacks add nothing. The meter holds 100.
- **Using it:** at 100, the player can tap **Surge** on any hero's turn. That hero acts, then immediately acts once more. Cooldowns still apply, so the second action must be a different ability or an attack.
- **Limits:** one Surge can be stored. Auto spends it on the next hero with a ready ability. Bosses show in advance if they punish a Surge.
- **Purpose:** one exciting, easily explained moment that rewards several small combos over one repeated trick.
- **Story link:** the villain is delighted every time. Later the player learns why.

This is the plan's biggest combat gamble. It should be tested with the existing heroes first. If testers cannot explain it after two fights, or if it makes fights more than 10% shorter on average, it gets reduced or cut.

### Randomness

Fights have no random damage, no critical-hit chance and no dodge. Uncertainty comes from the choices available, enemy designs, Rift Run offers and summons. PvP adds the opponent's choices. This keeps losses explainable and makes replays small to store, because only the teams and choices need saving.

### Winning, losing and pacing

A side wins when every enemy falls. After 60 rounds the attacker loses, as a safety limit. PvP uses sudden death from round 15 and ends at round 30 (D-136). Normal fights should end in 4 to 8 rounds, hard fights in 8 to 15, and major bosses in 12 to 20.

Losing costs nothing. The results screen names the biggest cause in one sentence, such as "Your front row fell in round 3" or "Mender healed 4,200 health". It then suggests one owned hero that answers it, without filling the team automatically.

### Difficulty and balancing

- **Campaign:** gentle until each chapter's stages 8 to 10. Those may need a changed team or some levels.
- **Tower:** climbs forever, so every player finds their own wall.
- **Bosses:** test a specific idea more than raw stats.
- **Equal-stat modes:** Duo Tower rankings, PvP and Rift Run ignore levels, stars and the rarity bonus.

Balance targets: strength scores rise slightly with rarity: Common 0.90 to 1.00, Rare 0.95 to 1.05, Epic 1.00 to 1.10, Legendary 1.05 to 1.15 and Mythic 1.10 to 1.20. At the same level and stars, a good combo team of Commons and Rares should win at least 45% of fights against a team of Legendaries and Mythics. No hero appears in more than 35% of winning top-level teams. The extra strength comes from health and attack, so equal-stat modes can switch it off and keep PvP fair. The existing simulator already compares thousands of random teams. Extend it with smart auto and the Rift meter, then rerun it after every hero change.

## Part 4: Units and content

The launch roster is already designed and playable at 28 heroes. The remaining work is making every hero look finished, giving each one a clear partner, and giving the enemies the same care.

### How a hero works

A hero is defined by one passive, which is always on and shows what the hero is for. Abilities add timing choices. Rarer heroes have richer kits and are also somewhat stronger. This changes the earlier rule that rarity adds no power (D-024).

| Rarity | Count | Typical kit | Role in the collection |
| --- | --- | --- | --- |
| Common | 9 | A passive, rarely an ability | Teaches one effect and stays useful as a setup hero |
| Rare | 7 | A passive and 1 ability | Breaks one rule or cashes in one effect |
| Epic | 6 | A passive and 2 abilities | Reacts to what the rest of the team does |
| Legendary | 4 | A passive and 2 abilities | Becomes the center of a team |
| Mythic | 2 | A passive and 3 abilities | Changes how the whole fight is planned |

**Stats** are health, attack and speed. Health and attack grow with levels and stars. Speed never grows, so turn order stays readable.

**Roles and groups** stay informal, as already decided (D-021). The game shows DPS, Tank, Support and Healer tags as suggestions only (D-146), and gives no bonus for matching groups. A hero card instead shows the effects a hero uses and a "Works well with" row, built from combos the player has discovered.

### The launch roster

Every kit below exists in the code. Kits and numbers for the 22 newest heroes are drafts that Earl has not signed off.

| Hero | Rarity | Row | What they do | Build around them with |
| --- | --- | --- | --- | --- |
| Guard | Common | Front | Takes 10% less damage and Shields the weakest ally | Mason, or any fragile back row |
| Stoker | Common | Back | Burns targets and deals double damage to Burning enemies | Pyre |
| Herbalist | Common | Back | Attacks give the weakest ally Regen | Lamplighter, Brawler |
| Brewer | Common | Back | Attacks Rally the ally with the highest attack | One heavy hitter |
| Skater | Common | Back | Attacks Chill | Ice Fisher, Frost Knight |
| Drummer | Common | Back | Rallies the front row for 3 turns at the start | Brawler, Lancer, Duelist |
| Falconer | Common | Back | Marks targets and hits Marked enemies 40% harder | Tracker, Sniper |
| Mason | Common | Front | Deals 75% more damage while Shielded | Guard, Warden |
| Brawler | Common | Front | Deals up to 100% more damage as he loses health | Herbalist, Timekeeper |
| Tracker | Rare | Back | Poisons and Marks; Volley hits everyone | Beekeeper, Falconer |
| Acrobat | Rare | Front | Attacks skip to the back row | Teams that must remove a healer |
| Beekeeper | Rare | Back | Poison spreads when a Poisoned enemy falls | Tracker, Alchemist |
| Ice Fisher | Rare | Back | Attacking a Chilled enemy makes it skip a turn | Skater, Frost Knight |
| Baker | Rare | Back | Gives the team Regen and heals everyone | Lamplighter, long fights |
| Bellringer | Rare | Back | Clears bad effects | Poison and Chill stages |
| Lancer | Rare | Front | Attacks also hit the back row for half damage | Drummer, Brewer |
| Warden | Epic | Front | Shields the front row, Taunts, Shields himself | Mason |
| Storm Caller | Epic | Back | Lightning jumps to every enemy with a bad effect | Pyre, Tracker |
| Duelist | Epic | Front | Strikes back when hit, and can Taunt | Guard, Herbalist |
| Puppeteer | Epic | Back | Copies bad effects and turns enemies on each other | Pyre, Alchemist |
| Sniper | Epic | Back | Hunts the weakest; acts again after defeating a Marked enemy | Tracker, Falconer |
| Lamplighter | Epic | Back | Healing past full health becomes Shield | Baker, Mason |
| Pyre | Legendary | Either | Burns everyone, then sets off all Burn on one enemy | Stoker, Puppeteer |
| Alchemist | Legendary | Back | Sets off all Poison and heals the team | Tracker, Beekeeper |
| Frost Knight | Legendary | Either | In front, doubles damage to Chilled enemies; in back, Chills everyone | Skater, Ice Fisher |
| Conductor | Legendary | Back | Rallies the team and repeats an ally's last ability | Pyre, Alchemist |
| Riftwalker | Mythic | Either | Grows stronger with every bad effect on the enemy team | Puppeteer, Pyre |
| Timekeeper | Mythic | Back | Saves one ally from defeat, resets cooldowns, gives extra turns | Any strong ability hero |

**Roster gap:** only 7 heroes belong in front, against 18 in back and 3 who work in either. The first four heroes added after launch should include at least two for the front row.

### The launch Combo Codex

An entry is one setup plus one payoff. Any hero who can supply the setup counts, so the page also teaches substitutions. Names are working labels.

| Combo | Setup | Payoff |
| --- | --- | --- |
| Kindling | Another hero Burns the target | Stoker's double damage |
| Set It Off | Another hero adds Burn | Pyre's Detonate |
| Cold Snap | Another hero Chills the target | Ice Fisher makes it skip a turn |
| Shatter | Another hero Chills the target | Frost Knight's front-row damage |
| On the Trail | Another hero Marks the target | Falconer's bonus damage |
| One More | Another hero Marks the target | Sniper defeats it and acts again |
| Outbreak | Another hero Poisons an enemy | It falls and Beekeeper spreads the Poison |
| Bad Medicine | Another hero adds Poison | Alchemist's Catalyst |
| Solid Ground | Another hero Shields Mason | Mason's bonus damage |
| Safe Challenge | Another hero Shields Duelist | Duelist strikes back through the Shield |
| Spillover | Another hero heals past full | Lamplighter's Shield |
| Live Wire | Two enemies carry bad effects | Storm Caller's lightning |
| Pass It On | The target carries another hero's effect | Puppeteer copies it |
| Piled High | Six bad effects are on the enemy team | Riftwalker attacks |
| Second Verse | An ally uses an ability | Conductor repeats it |
| Comeback | Timekeeper saves Brawler | Brawler attacks while badly hurt |

Sixteen entries is enough for launch. Each new hero should add at least two.

### Growing a hero

- **Levels** cost gold and raise health and attack. Some milestones also cost Rift Cores. Levels are the main source of strength.
- **Stars** come from duplicates. Each star adds 15% stats, as it does today, and would also unlock a cosmetic: a card frame, a portrait, an entrance and a gold name.
- **Evolution.** At 5 stars, a hero can evolve and pick one of two paths. See [[D-154 Hero Evolution]]. (This draft first said "no evolution". Earl decided otherwise on 2026-12-17.)
- **Hero Mastery** rewards using a hero. It is explained in Part 6, because it connects every mode.
- **Resetting** a hero returns 80% of level costs, as it does today, so experiments are cheap.
- **Traits (later update).** Each hero can hold one random trait, a small personal bonus such as "Burns this hero applies last one extra turn". Rerolling costs gold, so no new currency is needed. A trait belongs to one hero and never gives a bonus for matching teammates.
- **Gear (later update).** Each hero gets two slots, a weapon and a charm. Pieces drop from bosses, the Tower and Duo Tower, and move freely between heroes. Gear should support a combo, not only add stats.
- **Where they count.** Traits and gear work in modes that use a player's own stats. They are switched off in PvP and every other equal-stat mode.

### Unlocking and collecting

Players start with Guard, Herbalist and Stoker. New heroes come from summons, shards and events. The Index shows all heroes, with silhouettes and a "how to get" line for missing ones.

There are three collections. The **main collection** can always be completed for free. The **event collection** and **premium collection** are tracked apart, so a missed event never leaves a hole in the main page.

### Team strategies the roster supports

| Team | Plan | Weak against |
| --- | --- | --- |
| Wildfire: Guard, Warden, Pyre, Stoker, Puppeteer | Burn everyone, copy it, set it off | Fast single bosses with Shields |
| Deep Freeze: Frost Knight, Guard, Skater, Ice Fisher, Baker | Deny turns and win slowly | Clock Boss, who never skips a turn |
| Poison Garden: Warden, Duelist, Tracker, Beekeeper, Alchemist | Spread Poison, then cash it in for healing | Enemies that clear effects |
| Fortress: Warden, Mason, Herbalist, Baker, Lamplighter | Keep Shields up and let Mason hit hard | Enemies that hit the back row |
| Headhunter: Guard, Acrobat, Falconer, Tracker, Sniper | Mark, defeat, act again | Taunting Shield enemies |

### Enemies

Each enemy carries one clear idea, so a mixed wave becomes a readable puzzle. Today there are 7 regular enemies: Grunt, Slinger, Brute, Mender, Shieldbearer, Spitter and Lurker. Three more chapters need about 8 new ones.

| New enemy idea | What it does | What it asks for |
| --- | --- | --- |
| Scrubber | Clears bad effects from one ally | Remove it first, or hit hard before it acts |
| Firefly Jar | Bursts when defeated and Burns your front row | Choose when to defeat it |
| Frostling | Attacks Chill | Bring a cleanser or accept slower turns |
| Banner Carrier | Rallies the strongest ally | Focus it, or Taunt the strong ally |
| Copycat | Repeats your team's last ability at half power | Think about what you use before its turn |
| Splitter | Becomes two small units when defeated | Bring damage that hits everyone |
| Anchor | Taunts for its team | Bring abilities that hit everyone |
| Rift Leech | Drains 15 points from your Rift meter | Spend Surge early or stop it |

### Chapters, places and bosses

Five chapters tell one complete first story at launch. Chapters 1 and 2 exist as fights and need places, art and story.

| Chapter | Place (working label) | Idea it teaches | Boss |
| --- | --- | --- | --- |
| 1 | The Glade, where the rift opened | Rows, Shields, simple combos | Mess Boss: Shield and Smash |
| 2 | The Spill, a village buried in failed inventions | Healers, Poison, enemies who reach the back | The Caretaker: heals until its helpers fall |
| 3 | The Frozen Harbor, a broken piece of another world | Turn order and Chill | The Icebreaker: hits harder each round it is not Chilled |
| 4 | The Clockworks, the villain's old factory | Cooldowns and timing | The Assembly Line: rebuilds one defeated enemy every 3 turns |
| 5 | The Workshop, his home and the source of the rift | Everything together | The First Mistake: copies an effect each time your team lands a combo |

**Story delivery** is a few lines before and after key stages, always skippable and replayable from an Archive page. The villain guides the player and grows harder to trust. Chapter 5 reveals that victories fed the rift and opens the next season's question.

Hero backstories are three short entries per hero, opened at Mastery ranks 2, 5 and 8. They explain where the hero was pulled from and what they miss. The villain, his creations and the larger threat still need names and designs that Earl approves.

## Part 5: Game modes

Every mode must ask a different question about the same heroes. A mode that only offers more fights for more gold does not belong in the game.

| Mode | The question it asks | Players | Stats used | Arrives |
| --- | --- | --- | --- | --- |
| Campaign | Can you learn this idea? | 1 | Your own | Built, 2 of 5 chapters |
| Tower | How far can your roster climb? | 1 | Your own | Built |
| Boss Challenges | Can you solve this one enemy? | 1 | Your own | Built, 1 of 3 bosses |
| Daily Riddle | Can you find the winning line? | 1 | Fixed | Public beta |
| Practice | What happens if I try this? | 1 | Your own | Public beta |
| Friendly Duel | Is your team better than your friend's? | 2 | Equal | Full launch |
| Duo Tower | Can two teams work as one? | 2 | Your own, equal for the weekly race | Full launch |
| Live PvP | Can you outplay a person? | 2 | Equal | First big update |
| Rift Run | What can you build from what you find? | 1 | Equal | Second update |
| Seasonal events | How do your heroes handle this strange rule? | 1 or 2 | Varies | Every season |
| Rift Lab | Is this experimental rule fun? | 1 | Equal | Later |
| Gauntlet | How deep is your collection? | 1 | Your own | Later |
| Guild Expedition | What can your whole guild achieve? | Guild | Your own | Later |

### Campaign: the backbone (Built, to expand)

**What it is.** A story path of 50 stages across 5 chapters. It is the main source of first-time gems and unlocks every other mode.

**How it works.** The player sees the next stage from the hub, scouts the enemies and presses Battle. Auto-fill is available here only (D-064). Cleared stages can be replayed for gold, XP and Rift Cores, and the furthest stage sets the offline rate.

**Unique mechanics.** Each stage from 5 onward introduces or tests one idea. Stages 5 and 10 of each chapter have one optional **star goal**, such as "win with no Legendary heroes". Goals pay a few gems once and encourage a second look without blocking progress.

**Rewards.** Gems on first clear; gold, XP and Cores on every win; story scenes and places.

**Why play and how it differs.** It is the calm teaching mode, and the only one that tells the main story.

### Tower: the solo climb (Built, to polish)

**What it is.** An endless climb that gets harder each floor and tests how strong and flexible a roster is.

**How it works.** It opens after stage 1-5. The team heals fully between floors, and the same heroes can be used every time. Every 5th floor has a special rule and every 10th has a boss.

**Unique mechanics.** The five rules rotate: enemy Shields, starting Chilled, weaker healing, Rallied enemies and faster enemies. New rules can be added one at a time, such as "the first combo each round fills double Rift meter". Boss floors should rotate between all campaign bosses.

**Rewards.** Every floor pays once. Rule floors add 150 gems and a Core; boss floors add 300 gems and 3 Cores. Floors 25, 50, 75 and 100 unlock Tower cosmetics.

**Why play and how it differs.** It is the long-term measure of a whole account. Friends can compare best floors. There is no global prize, because the climb depends on time spent as well as skill.

### Boss Challenges: a focused exam (Built, to expand)

**What it is.** A small set of demanding fights, each built around one mechanic.

**How it works.** The player picks a boss, reads its pattern and brings any team. Wins are unlimited. Auto replay can continue for players who prefer to farm (D-107).

| Boss | Status | Mechanic | Teaches |
| --- | --- | --- | --- |
| Clock Boss | Built | Raises a Shield every 3rd turn, then punishes a team that cannot break it | Saving damage |
| Mirror Boss | Proposed | Uses the last ability your team used, at 60% power | Order of abilities |
| Twin Bosses | Proposed | When one falls, the other Rallies permanently | Spreading damage evenly |

**Unique mechanics.** Each boss has three **feats**, such as winning without losing a hero. Feats unlock a title, a background and a boss-themed frame. Mirror Boss also has a damage-score version with equal stats, compared on a friends board (D-047).

**Rewards.** A large first-win reward, gold and XP each win, feats, and Timekeeper shards from Clock Boss. The 0.1% shard chance stays on every win. The first win each day uses a 5% chance instead.

**Why play and how it differs.** Campaign asks for a decent team. Bosses ask for a plan. A player who wins once a day averages 100 days to five shards, while farming shortens that.

### Daily Riddle: one perfect fight (proposed)

**What it is.** A small puzzle battle with preset heroes, enemies and turn order. The player must win within a shown number of rounds.

**How it works.** Every player gets the same riddle. Tries are unlimited, failure is free, and the last three riddles stay open. A hint appears after three failed tries.

**Unique mechanics.** It works because Riftfall has no hidden dice. The simulator can check that a solution exists and reject riddles that auto-play solves.

**Rewards.** 20 gems per riddle, and progress toward riddle titles.

**Why play and how it differs.** It takes about three minutes, needs no roster strength, and lets players control heroes they do not own. It is the best short reason to return.

### Practice: a safe test bench (proposed)

**What it is.** A no-reward fight against any enemy, boss or saved team the player has already met.

**How it works.** The player chooses the opponent and can restart instantly or step back one turn. A panel shows damage, healing and effect totals.

**Purpose.** It turns "why did I lose?" into an experiment. It uses the normal battle screen, so there is little extra to learn or build.

### Friendly Duel: friends first (approved, not built)

**What it is.** A live fight between two friends in the same server, with equal stats and no ranking.

**How it works.** One player invites, both pick a saved team, and they fight with the PvP timer. It supports an instant rematch and a "swap teams" option.

**Rewards.** The first duel with a friend each week counts toward weekly goals. Nothing depends on winning.

**Why play and how it differs.** It is private, quick and safe. It also proves the live two-player technology before ranked PvP depends on it.

### Duo Tower: two teams, one fight (approved, not built)

**What it is.** A two-player climb where each player brings five heroes and controls only their own.

**How it works.** Players invite a friend or pick up anyone in the server. Ten heroes face larger enemy groups on a shared turn order. Each player has 10 seconds per turn before auto acts.

**Unique mechanics.**

- Effects belong to the battlefield, so one player's Burn can power the partner's Detonate.
- **Shared Surge:** both players fill one Rift meter. When it is full, either player can offer a Surge to a partner's hero.
- Quick signals, such as "Focus this" and "Wait for me", replace typing. This matters because many Roblox players cannot use chat.
- If someone leaves, auto controls their heroes and they can rejoin.

**Two ways to play.** The **climb** uses each player's own stats and pays once per floor. The **weekly race** uses equal stats on the same ten floors for everyone. It ranks floor reached, then fewest rounds.

**Rewards.** Gems and Cores on first clears, 100 gems for a weekly race finish, and duo titles, banners and victory poses.

**Why play and how it differs.** It is the only place where one player's setup becomes another's payoff. It should produce the stories friends tell each other.

### Live PvP: the main competitive mode (approved for the first big update)

**What it is.** Live one-on-one battles with equal stats. Casual and Ranked use the same rules.

**How it works.**

1. Both players queue with a saved team. Matching works across servers (D-070).
2. Each sees the other's five heroes for 20 seconds and may change rows, but not heroes.
3. The fight uses a 10-second timer, then auto chooses (D-049).
4. Equal-speed ties go to a different side each round. The first side is shown before the fight.
5. From round 10, all healing and Shields weaken by 10% per round, so matches end.

**Casual** has no rank and can offer a clearly labeled bot after 30 seconds. **Ranked** never uses bots. It has six named tiers, and losing cannot drop a player out of a tier during a season.

**Fair access.** Five heroes rotate each week for anyone to borrow in PvP. New players can compete before they own the roster.

**Rewards.** Weekly play rewards stop after 5 wins, so nobody needs to grind. Season tiers award cosmetics only: frames, banners and one alternate victory animation.

**Why play and how it differs.** Other modes test teams against known enemies. PvP tests reading a person, such as baiting a Shield before using Detonate.

### Rift Run: build from what you find (proposed)

**What it is.** A 20-minute solo run that starts with one chosen hero and builds a team along the way. It is the replayable endgame mode.

**How it works.** The player travels through nine fights on a branching map. After each win, they choose one of three offers. Offers show heroes they may not own, all with equal stats.

**Unique mechanics.**

- **Rift Twists** change a rule for the run. Examples: "Burn lasts 1 more turn" or "Your first Shield each fight also Rallies".
- Health carries over between fights. Two rest stops offer healing or a better Twist.
- Three of the nine fights are optional and harder, with a stronger offer.
- The run ends with a boss chosen at the start, so players can plan for it.

**Rewards.** The first three completed or failed runs each week pay by distance, up to 150 gems total. Higher difficulties unlock cosmetics. Trying a hero for three fights also opens its Index page early.

**Why play and how it differs.** Campaign rewards a planned team. Rift Run rewards adapting. It also works as a free trial of unowned heroes, which makes summoning more meaningful.

### Seasonal events and pop-ups (approved, not built)

**What they are.** A seasonal event runs for three weeks with a short story, an original hero and one special rule. A pop-up runs for a weekend and reuses existing content with a twist.

**How they work.** Playing any mode earns event progress, and the event's own stages earn it faster. The hero arrives at a fixed point that takes about 8 short sessions. There is no random event summon.

**Rewards.** One event hero, cosmetics and gems. Event heroes go in the event collection and may not return, as approved. They must not be the best answer to any permanent content.

**Why play and how they differ.** Events are temporary reasons to use neglected heroes. An example is a festival where Rally also clears Chill.

### Later modes

- **Rift Lab** tests one strange rule for a weekend, such as two Surges or a four-hero front row. It pays a flat first-play reward. Popular rules may move into events or Rift Run.
- **Gauntlet** asks for three teams with no repeated hero against three linked bosses. It gives deep collections a purpose and needs at least 15 leveled heroes.
- **Guild Expedition** gives a guild a weekly map of themed fights. Each member adds progress with different teams, so ten casual players can help as much as one expert.

### Modes to leave out

- **Eight-player lobbies** with a shared shop would copy the genre's standard and compete with team building outside battle.
- **A wave-survival mode** would repeat the endless Tower.
- **Offline raids on players' bases** punish absence and conflict with respecting time.

## Part 6: Progression and economy

Progress comes in three forms: stronger heroes, more heroes and proof of skill. Only the first gives power. The economy's job is to keep all three moving after the campaign ends.

### Progression systems

**Player level (Built).** Wins and offline time give XP. Levels open team slots at 3 and 5, then features in a steady order. After level 30, each level gives a small gold gift, and every tenth gives a profile banner. It paces learning and connects to onboarding.

**Hero levels (Built, cap to rise).** Gold raises a hero's health and attack by 8% per level. Chapters 3, 4 and 5 raise the cap to 37, 44 and 50. This gives gold and Rift Cores a reason to matter past the first strong team.

**Stars (Built, cosmetics to add).** Duplicates raise a hero to 5 stars. At 15% per star, the total bonus is 60%. Cosmetic unlocks make each star feel like an event. Campaign stages, challenge bosses and the first 30 Tower floors must be beatable with 1-star heroes, so stars make fights easier but are never required.

**Hero Mastery (new).** Each hero earns Mastery by being used in any mode. Progress favors variety: combos, boss wins and first wins of the day count more than repeated farming.

| Rank | Unlock |
| --- | --- |
| 1 | Hero statistics: wins, favorite partner, best combo |
| 2, 5, 8 | Backstory entries |
| 3 | Profile badge |
| 4 | New color for the hero's effects |
| 6 | Alternate portrait |
| 7 | Victory pose |
| 9 | Title |
| 10 | Mastered card border and an animated Index page |

Mastery never adds stats. It gives favorite heroes a long life and lets a Common show real dedication.

**Collection score (new).** The Index gives milestones for owning 10, 15, 20, 25 and all main heroes. Rewards are gems, gold and one profile scene. It turns each new hero into progress, even if that hero never joins the main team.

**Achievements (new).** About 60 permanent goals cover modes, combos and odd challenges. They pay about 2,000 gems in total, plus titles. They guide players toward content they have missed and contain no goals that require spending.

**Daily tasks (approved, not built).** Three tasks refresh each day. Each can be done in any mode and pays 20 gems. Example: "Trigger 5 combos". The set takes about 10 minutes, and one can be swapped for free.

**Weekly goals (new).** Five goals last all week and pay 300 gems if finished. They can be completed in two or three sessions. This protects players who cannot log in every day.

**Season track (launch has a free track only; the paid track comes later, D-135).** Each season lasts 8 weeks. Playing any mode earns track progress. The track can be finished with about four 25-minute sessions a week, and progress never depends on spending.

### Long-term goals

| Horizon | Goal |
| --- | --- |
| First day | Finish chapter 1 and find five combos |
| First week | Choose an Epic hero, reach the Tower and beat Clock Boss once |
| First month | Build three different teams and finish chapter 3 |
| Three months | Finish the story and most of the main collection |
| Six months and beyond | Timekeeper, mastered heroes, Duo race, PvP tiers, Rift Run difficulties |

### Currencies

Four are enough. Nothing in this plan needs event coins, guild coins or a PvP currency.

| Currency | Earn it from | Spend it on |
| --- | --- | --- |
| Gold | Every win, offline time, tasks | Hero levels |
| Gems | First clears, tasks, goals, season track, Robux | Summons and cosmetics |
| Rift Cores | Hard stages, Tower, Duo Tower, events | Level milestones |
| Hero shards | Boss Challenges and some events | Unlocking one specific hero |

Rift Core milestones become 1 at level 15, 2 at level 20, 5 at level 30 and 10 at level 40. A fully leveled hero then needs 18 Cores and 49,980 gold.

### Summoning

**Automatic summoning (new).** The rift summons all the time, for free, while the player fights, browses menus or waits. It also runs offline at half speed for up to 8 hours. Finishing a chapter makes it faster, so campaign progress is how a player summons more.

| Progress | Summons per second | Free summons per week |
| --- | --- | --- |
| New player | 2 | About 250,000 |
| Chapter 1 finished | 4 | About 500,000 |
| Chapter 2 finished | 8 | About 1 million |
| Chapter 3 finished | 12 | About 1.5 million |
| Chapter 4 finished | 16 | About 2 million |
| Chapter 5 finished | 20 | About 2.5 million |

These totals assume an hour of play a day and a full 8 hours offline each day. Playing longer gives more.

**Gems buy instant summons.** 100 gems give 10,000 summons at once, instead of one summon today. The guided first ten-summon stays, is free and still guarantees an Epic.

**New odds.** Today's odds would fill the Index within minutes at this volume, so higher rarities become far rarer. Pity still works per rarity and can still return an owned hero.

| Rarity | Chance | Guaranteed within | Duplicates per star |
| --- | --- | --- | --- |
| Common | All other summons | None | 100,000 |
| Rare | 1 in 50,000 | None | 10 |
| Epic | 1 in 500,000 | 1.5 million | 2 |
| Legendary | 1 in 5 million | 15 million | 1 |
| Mythic | 1 in 50 million | 150 million | 1 |

A simulation of 20,000 accounts measured how many summons it takes to own all 27 summonable heroes. A full Index is meant to be a long-term goal. These are starting numbers to tune in playtests.

|  | Half of players finish by | Nine in ten finish by |
| --- | --- | --- |
| New odds | 52 million summons | 119 million summons |

### Gem income and pacing

Today, finishing both chapters gives enough for about 80 summons with the starting gems, and then the income nearly stops. In this plan, automatic summoning supplies most summons. Gems are a burst on top, so running out never stops summoning.

| Source | Amount | Type |
| --- | --- | --- |
| Starting gift | 1,000 | Once |
| 50 campaign stages at 200 each | 10,000 | Once |
| Tower to floor 30 | 1,350 | Once |
| First wins over two challenge bosses | 2,000 | Once |
| First-week rewards | 1,000 | Once |
| Codex, star goals and achievements | 2,400 | Once |
| Daily tasks | 420 | Weekly |
| Weekly goals | 300 | Weekly |
| Daily Riddle | 140 | Weekly |
| Duo race | 100 | Weekly |

That is about 17,750 gems once and 960 each week, worth about 1.8 million summons once and 96,000 each week. With automatic summoning, a typical regular player completes the summonable collection in about six months. An unlucky one takes about a year. A typical player summoning half as much needs about ten months. These times assume one chapter a week for the first two, then about one a month.

The season track adds about 800 more gems per season on its free side. Use that margin for new heroes.

### Reward design

- **Match rewards** are small and reliable. A loss in PvP or Duo pays half, so nobody stalls or quits.
- **Daily rewards** come from playing, not from a login streak. There is no streak to lose.
- **First-week rewards** unlock on seven separate days, not seven in a row. Day 7 lets the player choose one of three Epic heroes.
- **Offline rewards** stay capped at 8 hours and give gold, XP and half-speed summons. **Changed by D-128:** gold and XP now build for up to 12 hours.
- **Returning players** get a one-time summary, a team suggestion and a small gold gift after 14 days away.

### Shop and monetization

The shop has three pages: cosmetics, passes and gems. It never interrupts a loss, and it shows no countdown unless the item truly leaves.

| Product | What the player gets | Limit |
| --- | --- | --- |
| Gem packs | Gems for summons and cosmetics | Not sold to players whose region restricts paid random items |
| Hero cosmetics | Outfits, effect colors, victory poses | Must keep the silhouette and effect readable |
| Season pass (after launch, D-135) | More cosmetics and some gems | Free track keeps the season's hero and most gems |
| Convenience pass | 3x speed, auto-next for campaign stages, ~~12-hour offline cap~~ (now free, D-128), extra saved teams, VIP badge and gold card frame (D-135). Bought once. This one pass also replaces a separate VIP pass. | Auto and 2x speed stay free |
| Premium heroes | Early access and separate variants | Never stronger, and tracked in their own collection |
| Starter bundle | One outfit, gold and gems, bought once | Shown after day one, never as a pop-up |

**Fairness rules.** Paid and free players use the same stats in every ranked mode. Outside PvP, spending can give a real advantage through faster collecting and more stars. Free players can earn the same stars and finish the same content. Money cannot buy Mastery, titles, ranks or a unique strongest hero.

**Roblox rules.** Gems sold for Robux make summons a [paid random item](https://create.roblox.com/docs/production/monetization/paid-random-items.md). The screen must list every hero's percentage, totaling 100%, before purchase. The game must also check each player with [PolicyService](https://create.roblox.com/docs/reference/engine/classes/PolicyService.md).

For restricted players, the game stops selling every product that contains gems. Any gems they already bought can be spent only on cosmetics. Their earned gems still work, which follows Roblox's option for an unpaid, earnable path.

### Keeping the economy healthy

Track the median days to chapter 2, 15 heroes, the first Legendary and a full collection. Change future rewards before changing past ones. Never reduce something a player already owns without returning its cost.

Gold should support one fully leveled team by the end of chapter 5. If players finish with more than 100,000 unused gold, add level costs before adding another currency.

## Part 7: Social and multiplayer

Social features should make other people useful and visible without making the solo game feel incomplete. Friends come first, guilds second and strangers third.

### Player profile

**What it is.** A small page that shows a player's favorite hero, title, badges, Codex progress and best Tower floor.

**How it works.** Tapping a player opens it, along with their public team. The player can copy that team's layout, even if some heroes are missing.

**Purpose and connections.** Profiles give Mastery, feats and season cosmetics a place to be seen. Players can hide their statistics.

### Friends and parties

Friends in the same server appear first in the Social panel, with buttons to duel, climb or view a team. Friends elsewhere appear with a Join option when Roblox allows it.

Playing in the same server as a friend gives 10% more gold from wins. It does not stack with more friends, so it rewards company without creating pressure.

Roblox already has its own Party feature. Riftfall should read it and keep those players together when moving servers, instead of building another party system.

### Private matches

Friendly Duels are the private match. A host can choose Equal stats or Own stats, and can ban up to two heroes. No ranks or rewards are affected, so friends can set their own rules.

### Spectating and replays

**Spectating** lets players in the same server watch a friend's Tower, boss or duel. Viewers see the battle only, with no control and no hidden information.

**Replays** store the starting teams and each choice, because fights have no random rolls. Players can save 10 and share them with friends or guildmates. A replay must remember its rules version and expire when a balance patch makes it inaccurate.

### Leaderboards

| Board | What it ranks | Reset |
| --- | --- | --- |
| Friends: Tower | Highest solo floor | Never |
| Duo race | Equal-stat floors, then fewest rounds | Weekly |
| PvP | Season rating | Each season |
| Guild | Weekly goal progress | Weekly |

Spending and raw power never have a global board. The top 100 earn a title, not extra gems. Results from impossible fights are removed by replaying them on the server.

### Guilds

**What they are.** Groups of up to 30 players with a name, a banner built from preset parts and a weekly shared goal.

**How they work.** Any normal play adds to the weekly goal. Each member's counted progress is capped, so one player cannot carry everyone and nobody must play daily. Three reward levels pay gold and a guild banner effect.

**Keeping them alive.** Guild search favors active groups. A leader who is away for 30 days passes leadership to an active officer. Groups with fewer than five active members are offered a merge.

**Connections.** Guildmates can share teams and replays, join Duo Tower quickly, and later take part in Guild Expeditions. Guild ranks grant management permissions, not combat bonuses.

### Communication and safety

Roblox requires an [age check before chat](https://about.roblox.com/newsroom/2026/01/roblox-age-checks-required-to-chat), and limits who can chat by age group. Every cooperative action must therefore work without typing.

- **Quick signals** cover Focus, Wait, Use your Shield, Good one and Thanks.
- **Guild boards** use preset messages with hero and stage icons.
- **Free text** uses Roblox's own chat where a player is allowed to use it.
- **Guild names** are filtered on the server, limited in how often they change, and can be reported.
- **Mute, block and report** appear on every profile.

### Matchmaking

Ranked PvP first searches for close ratings, then widens every 10 seconds. After 60 seconds it shows the quality of the available match and lets the player keep waiting. The first five ranked matches set a starting tier.

Duo Tower starts with friends and players in the same server. Cross-server duo search waits until the player count can support it. All queues can be left without penalty before a match starts.

### Trading

Trading stays a later feature (D-055). When it comes, players trade only event heroes and cosmetics, one for one, with a 24-hour hold and a confirmation on both sides.

Main-collection heroes, currencies and Mastery are never tradeable. Roblox also restricts trading of paid items for some players, so each trade must check that rule for both sides.

### Social progression

Playing together unlocks shared cosmetics. A **duo bond** grows when the same two friends finish Duo floors or duels, and it unlocks matching banners and victory poses. It has no stats and never decays.

## Part 8: UI and UX

The battle screen stays the hub (D-060), so the player is never more than one tap from a fight. Every screen answers one main question and has one large next step.

### Rules for every screen

- Design at phone size first. Body text is never smaller than 14 px on a phone, and tap targets are at least 44 px.
- Never overlap controls or cover the active hero. This is already an approved rule.
- Use an icon and a word for effects and rewards, never color alone.
- Back always returns to the previous place, including an ongoing battle.
- One red dot means something can be claimed now. Shops never use red dots.

### Entry and main screens

**Title and loading.** The purpose is to get a player in quickly. It shows the rift, the logo and a Play button while art loads in the background. Returning players skip straight to the hub.

**Main menu and lobby: the hub (Built, to polish).** The hub shows the player's own team standing in the current chapter's scene. This fixes today's empty field between battles. Key parts are the Battle button, current stage, offline rewards and the six existing menu tabs.

There is no separate walking lobby. A 3D lobby would add loading, art and empty time without helping team building. Social life appears through friend portraits along the edge of the hub.

**Modes (Built, to expand).** A card grid explains each mode with one question, time needed, player count and next reward. Locked cards show the exact unlock step. Only one "Suggested" label appears at a time.

### Team and hero screens

**Scout screen (new, joined to team building).** Its purpose is to turn the enemy preview into a decision. Enemies stand on one side and the player's team on the other. Tapping any unit opens its card, and special rules sit at the top.

**Team builder (Built, to improve).** Players drag or tap heroes into five spots, switch saved teams and see row bonuses. A quiet "Combos found" strip lists only discovered combos that the chosen heroes can make. It does not predict undiscovered ones, because the live combo preview was rejected.

**Units and inventory (Built, to improve).** This is the owned roster, with filters for rarity, row, effect and level. The inventory is also here: currencies, Cores and shards appear at the top, so no bag screen is needed until gear arrives.

**Hero page (Built, to expand).** Large art comes first, then passive, abilities, stats and row bonus. Tabs cover Upgrade, Mastery, Story and Looks. The upgrade button shows exact before and after numbers.

**Collection and Codex (Index built, Codex new).** The Index shows heroes and how to get them. The Codex shows combos and hints. Both show progress without treating a missing event hero as failure.

### Battle HUD

| Element | Purpose | Change from today |
| --- | --- | --- |
| Turn order strip | Shows who acts next | Larger portraits on phone, fewer shown |
| Health bars | Show survival and Shields | A separate Shield segment with a number on tap |
| Effect icons | Show active effects and turns left | At most three on phone, then a "+2" |
| Ability buttons | Offer the current hero's choices | Reason shown when unavailable |
| Focus marker | Shows the player's chosen target | New |
| Rift meter | Builds toward Surge | New, drawn into the rift |
| Combo banner | Names a combo for under a second | New |
| Auto, speed, log | Control the pace and explain events | Log is new |
| End Battle | Leaves safely, with a confirmation | Keep |

### Match results

The results screen shows the outcome, rewards and what changed. A win highlights the best combo and one next step. A loss shows its main cause, a useful owned hero and buttons for Retry, Change team and Watch replay.

Detailed damage, healing, effect and turn charts sit behind a Details button. This keeps the first view simple and still supports serious players.

### Summon, shop and progression

**Summon (Built, to improve).** It shows a live summon counter, summons per second, the hero pool, pity and a visible "Details and odds" button with every result's percentage. Duplicates only add to a running tally. New heroes and Legendary or better pulls get a reveal, which waits until a battle ends and can be skipped.

**Shop (new).** Its purpose is honest browsing. Every item can be previewed on the hero, shows its full price and says whether it returns. Cosmetics come first and gems come last.

**Rewards and quests (partly built).** One page holds daily tasks, weekly goals, first-week rewards and achievements. A single Claim All button covers finished items. Offline rewards stay on the hub.

**Season track (new).** It shows the season story, free and paid rows, the end date and how to earn progress. All rewards are visible before purchase.

**Profile (new).** It shows identity rather than power: favorite hero, title, badges, Codex and public team.

### Multiplayer screens

**Matchmaking.** It shows the selected team, estimated wait, rating range and Cancel. Players can browse heroes while they wait, and a clear sound announces a match.

**Ranked.** It shows tier, season end, next reward, last ten matches and the weekly borrowed heroes. Promotion gets a short celebration. Demotion protection is explained in words.

**Duo room.** Both teams appear side by side, with roles unassigned and known cross-team combos highlighted after discovery. Ready buttons and quick signals stay near the thumbs.

**Social and guild.** Friends in this server come first, then friends elsewhere, then the guild. The guild page shows the weekly goal, active members and preset message board.

### Settings

| Group | Options |
| --- | --- |
| Battle | Default speed, auto behavior, confirm End Battle, skip repeated animations |
| Sound | Master, music, effects, voices, mute when unfocused |
| Display | Text size, effect intensity, screen shake, flashing, damage numbers |
| Accessibility | Color-safe effect patterns, reduced motion, longer tutorial hints |
| Controls | Key list, controller layout, tap or drag team building |
| Privacy | Hide profile statistics, who can invite, block list |

### Tutorial and onboarding

The existing Guard battle stays. After it, lessons appear only when they matter: Focus at 1-2, rows at 1-4, the Codex on the first found combo, and the Rift meter at 1-6.

Each lesson lasts under 20 seconds, asks for one action and can be replayed from Help. A player who already performs the action never sees the lesson. Complex modes open with one sample fight and no penalty.

## Part 9: Player journey

The game should change its main question as a player grows. It moves from "What does this hero do?" to "What can my whole collection do?"

### First-time player: the first hour

| Time | Experience | Lesson |
| --- | --- | --- |
| 0 to 3 minutes | Guard's first battle, with Pyre as a guest | Heroes set each other up |
| 3 to 6 minutes | First ten-summon, with an Epic guaranteed | New heroes create new choices |
| 6 to 15 minutes | Stages 1-1 to 1-4 | Rows, Focus and upgrades |
| 15 to 25 minutes | Stage 1-5 and the first Tower floors | A second place to use the team |
| 25 to 60 minutes | Chapter 1 and its boss | Change a team to solve a problem |

The villain speaks in short lines and lets the player start fighting quickly. The fourth and fifth team slots arrive during this hour, so each one feels like a gift.

**What keeps them:** the first combo, the first Epic and a clear next fight. **The main risk** is too much information, so the shop, guilds and seasons stay quiet until day two.

### Early progression: days 1 to 7

The player finishes chapter 1, enters chapter 2 and tries Boss Challenges. They learn that a second team can solve a fight their favorite team cannot.

The first-week rewards give gems, gold and a chosen Epic hero. Riddles teach heroes they do not own. Daily tasks appear on day two, after the player understands the modes.

**What keeps them:** each session adds a hero, a combo or a chapter. A player should own about 18 heroes by the end of the week.

### Midgame: weeks 2 to 8

Chapters 3 to 5 bring slow teams, timing puzzles and the story's turn. Two or three teams become useful. Boss feats and Tower rules reward heroes that were easy to ignore.

Players join a guild or climb Duo Tower with a friend. The Index keeps missing heroes in view, and Mastery gives favorites their own path.

**What keeps them:** nearby goals across several modes, with no need to do all of them. **The main risk** is a strength wall. Any stage should be beatable with a better-suited team before it needs more than three extra hero levels.

### Endgame: after the campaign

The player has at least one full team near the level cap and most summonable heroes. Power gives way to skill, collection and expression.

The main activities are high Tower floors, boss feats, the Duo race, PvP and Rift Run. A player can enjoy any two and still earn most weekly rewards.

**What keeps them:** new situations for the same heroes. Equal-stat modes keep the challenge honest even when the roster is fully leveled.

### Long-term engagement: month three onward

Each season adds a story chapter or event, at least one hero, new combos and one rule change. A returning player can join the new content within ten minutes.

Veterans work toward ten mastered heroes, Timekeeper, Rift Run's highest difficulty and rare titles. They also become useful to others through replays, duo partners and guilds.

**What keeps them:** identity and curiosity. The design does not rely on streaks, expiring power or fear of falling behind.

### Progress without grind or pay-to-win

- Every long goal shows its expected effort.
- Weekly rewards fit into about 90 minutes across the week, apart from optional season-track progress.
- Auto and replays remove repetition after a fight is solved.
- Spending speeds up collecting and makes fights outside PvP easier. It is never required and never buys a ranked advantage.
- A player who misses a season can still complete the main collection.

## Part 10: Live service and future content

Riftfall should run on a calm eight-week season that a small team can keep up. New heroes must deepen old teams, and every event should leave something useful in the permanent game.

### A season

| Week | Content |
| --- | --- |
| 1 | One new main-collection hero, at least two combos, new season track |
| 2 | Balance update, based on the first week |
| 3 to 5 | Seasonal event with a story, a special rule and its hero or variant |
| 6 | A new Tower rule, boss feat or Riddle pack |
| 7 | Weekend pop-up using existing content |
| 8 | Catch-up week, season ending and a story tease |

**Hero release.** A new hero joins summons on release day. Players can try them in a short challenge before spending gems. Premium early access lasts at most one week and never overlaps the start of a ranked season.

**Event release.** Alternate a new event hero with a variant or a returning event's refreshed story. Making two fully animated heroes every season may be too much for one character artist.

### Example season themes

These show how rules, story and rewards fit together. They are starting ideas, not approved canon.

| Season | Story hook | Temporary rule | Permanent addition |
| --- | --- | --- | --- |
| Lanterns in the Rift | Lost travelers follow lights between worlds | Healing past full adds Rift meter | A front-row healer idea |
| The Great Freeze | A cold world leaks into the Glade | Chill spreads once each round | New Frozen Harbor Tower rule |
| Stage Fright | The Conductor's world mistakes battles for a show | Repeated abilities win applause | Replay sharing upgrade |
| Inventor's Day | The villain celebrates himself | Copied abilities cost no cooldown | Mirror Boss feat set |

### Seasonal rewards

The free track includes gems, gold, Cores, a title and one hero outfit. The paid track adds more outfits, effect colors and scenes. No hero, ability or ranked benefit sits only on the paid track.

Old season outfits can enter the shop after six months if the original page said so. Event heroes follow their approved rule and may never return.

### Balance updates

Small balance changes arrive on a set day every four weeks. Urgent fixes can happen sooner. Each note gives the old number, the new number and the reason.

Prefer small upgrades to weak heroes over large cuts to popular ones. If a bought or leveled hero becomes clearly weaker, offer a full level reset for 14 days.

### Keeping players informed

A short News page shows the next event, known problems and recent changes. The in-game villain can introduce updates, but practical information stays plain.

Players may vote on cosmetics, Riddles or returning pop-ups. They should not vote directly on balance or canon.

### What can grow later

| Expansion | Why it is worth having | When to consider it |
| --- | --- | --- |
| Rift Run | Adds replayable team building on equal stats | After PvP is stable |
| Traits | Makes two copies of a hero play differently and gives gold a long-term use | After Rift Run, once hero balance is steady |
| Gear | Gives bosses and the Tower lasting rewards to chase | After traits, so each one can be balanced alone |
| Trading | Gives missed event heroes another path | After event supply and safety tools are proven |
| Gauntlet | Uses a deep collection | When many players own 20 heroes |
| Guild Expedition | Gives guilds a shared activity | When at least 30% of weekly players use guilds |
| Rift Lab | Tests new rules safely | When the team can support regular experiments |
| Second story arc | Explores the threat behind the rift | After chapter 5 is finished by many players |
| Eighth effect | Opens a new family of combos | Only if several new heroes need it |

### Measures that guide updates

Track where players quit, which modes they return to, which heroes win and how long goals take. Useful early targets are 30% returning the next day and 10% after a week.

Those targets are assumptions for this project, not Roblox averages. Interview ten testers alongside the numbers, because data shows where a problem is but rarely why.

## Part 11: Polish and quality of life

Polish should make cause and effect clearer first and prettier second. The most valuable missing pieces are enemy art, sound, readable phone text and a useful loss screen.

### Animation and battle feedback

Every hero needs idle, attack, ability and hurt motions that meet the Guard standard. Defeat and victory can use short poses. Important hits pause for a few hundredths of a second, so the eye can catch them.

| Event | Picture | Sound |
| --- | --- | --- |
| Basic hit | Small impact and number | Soft hit that fits the weapon |
| Effect added | Its icon lands on the target | One short sound for that effect |
| Combo | A thin light joins both heroes, with its name | Two notes that answer each other |
| Rift Surge | The rift opens behind the chosen hero | Music drops, then returns stronger |
| Shield breaks | Pieces scatter in its own color | Clear crack |
| Big threat next | Enemy glows and the turn marker pulses | Low warning tone |
| Win or loss | Team pose, or the rift dims | Short musical ending |

Repeated effects become shorter at 2x and 3x speed. They must never delay input.

### Music and audio

Each chapter has one calm theme and a battle layer. Boss music adds a clear turn pulse. The villain gets a small musical phrase that slowly becomes darker.

Heroes use short non-word voice sounds at first. They travel well across languages and cost less than full voice acting. Nothing important is communicated by sound alone.

### Environments

Each place needs one background with three moving layers: far scenery, the battle area and light foreground effects. The center stays simple so heroes remain readable. Tower, Clock Boss, PvP and Rift Run need their own scenes or color versions.

### Accessibility

- Effects differ in icon, shape and pattern as well as color.
- Text size has three steps, and layouts must support the largest.
- Reduced motion removes shake, zoom and fast background movement.
- Solo manual turns have no timer. Live modes show time with a shape and a number.
- All main actions work with touch, mouse, keyboard and controller.
- Plain wording comes first, with exact numbers one tap away.

### Quality-of-life features

- Copy a team from another mode or a friend's profile.
- Level a hero several times with one action and see the full cost first.
- Repeat a solved stage with a chosen stopping point, such as "until level 30 is affordable".
- Search heroes by effect or words in their ability.
- Lock a hero against accidental resets.
- Restart a fight from the pause menu.
- Rejoin an unfinished solo battle after a disconnect.
- Claim several rewards at once.

### Enemy AI, auto and bots

Enemies follow the rules shown on their cards. Bosses show dangerous actions one turn ahead. Higher difficulty may combine ideas, but enemies never secretly react to a player's hidden plan.

Player auto uses the visible conditions from Part 3. PvP bots use the same auto and always carry a Bot label. Riddles and Tower floors are tested with auto, so easy solutions can be found early.

### Performance

The target is 60 frames per second on a typical phone and a steady 30 on an older one. First play should begin within 10 seconds on a normal connection. The exact test phones still need choosing.

The present art system rebuilds pictures from code at runtime. Roblox says [editable images](https://create.roblox.com/docs/reference/engine/classes/EditableImage.md) are costly in memory and are off by default in published games. Test normal uploaded images first. If editable images remain, convert finished ones to fixed content and release the editable copy.

Load only the two teams in battle, then other art when its page opens. Use smaller portraits in lists. Set a memory limit before finishing all 28 heroes.

### Saving and fair play

The server already decides battles, rewards and summons. Keep that rule for every new mode. Automatic summons are worked out in batches: the server rolls how many of each rarity a batch contains and saves the totals. It never runs, sends or saves millions of separate summons.

- Accept an action only from the player whose turn it is, once, and within the time limit.
- Give every paid purchase one receipt that cannot be processed twice.
- Keep records for rare rewards and trades.
- Save after important changes and retry safely.
- Use version numbers so old saves gain new fields without losing progress.
- Replay suspicious leaderboard results on the server.

### Language support

Keep all player text in one table from now on. English is first. Add Spanish and Brazilian Portuguese once the interface is stable, then choose more from player data. Buttons need room for text that is 30% longer.

### Quality checks before each release

Test a new account, an old save, a poor connection and a disconnected duo partner. Check a small phone, tablet, PC and controller. Run the balance simulator and watch at least three people play without help.

## Part 12: Complete feature checklist

The game needs everything marked Beta or Launch before its full release. Update and Later items are optional expansions. "Missing" means no code exists, even if the idea is already approved.

### Core gameplay

| Feature | Brief description | Status | Importance | Depends on | When |
| --- | --- | --- | --- | --- | --- |
| Turn-based battle engine | Server runs visible, speed-ordered fights | Implemented | Critical | None | Beta |
| Formation and row bonuses | 2 front, 3 back, personal bonuses | Implemented | Critical | Battle engine | Beta |
| Shared effects | Seven effects plus Taunt | Implemented | Critical | Battle engine | Beta |
| Manual play, auto and speed | Choose actions or let the game act | Implemented | Critical | Battle engine | Beta |
| Smart auto | One visible condition per ability | Needs Redesign | Critical | Hero kits, simulator | Beta |
| Focus target | Tap a preferred enemy | Missing | High | Targeting rules | Beta |
| Combo detection | Names moments when two heroes help each other | Missing | Critical | Effects, hero kits | Beta |
| Rift meter and Surge | Combos earn one extra action | Missing | High | Combo detection, playtest | Beta |
| Results and loss reason | Explains rewards, combos and the main mistake | Partial | Critical | Battle events | Beta |
| Battle log and statistics | Damage, healing and effect details | Missing | Medium | Battle events | Beta |
| Balance simulator | Compares teams using real game rules | Implemented | High | Smart auto | Beta |

### Units and world

| Feature | Brief description | Status | Importance | Depends on | When |
| --- | --- | --- | --- | --- | --- |
| 28 hero kits | Every launch hero can fight | Implemented | Critical | Balance approval | Launch |
| Hero art and motion | 8 of 28 heroes are finished | Partial | Critical | Earl's design approval | Launch |
| Regular enemies | 7 exist; about 8 more are planned | Partial | Critical | Enemy art | Launch |
| Enemy and boss art | Readable designs at Guard quality | Missing | Critical | Design approval | Beta |
| Campaign bosses | One distinct boss per chapter | Needs Redesign | High | Enemy art, chapters | Launch |
| Combo Codex | Collectible combo pages with hints | Missing | Critical | Combo detection | Beta |
| Hero Index | Owned heroes and how to get others | Implemented | High | Hero data | Beta |
| Main story | Short scenes across five chapters | Missing | High | Villain names and designs | Launch |
| Hero backstories | Three optional entries each | Missing | Medium | Mastery, approved lore | Launch |
| Chapter scenes | A distinct place for each chapter | Partial | High | Art direction | Launch |

### Game modes

| Feature | Brief description | Status | Importance | Depends on | When |
| --- | --- | --- | --- | --- | --- |
| Campaign | 20 of 50 stages exist | Partial | Critical | Enemies, scenes, story | Launch |
| Tower | Endless climb with rotating rules | Implemented | High | Boss variety | Beta |
| Boss Challenges | Clock Boss exists; two more are planned | Partial | High | Boss art | Launch |
| Timekeeper daily chance | First win each day uses a 5% shard roll | Needs Redesign | High | Boss Challenges | Beta |
| Daily Riddle | One preset puzzle fight a day | Missing | Medium | Stable battle rules | Beta |
| Practice | No-reward fights and restart tools | Missing | Medium | Battle statistics | Beta |
| Friendly Duel | Equal-stat fights with friends | Missing | High | Live two-player battles | Launch |
| Duo Tower | Two teams climb together | Missing | High | Two-player battles, rejoin | Launch |
| Casual and Ranked PvP | Cross-server equal-stat matches | Missing | High | Duels, matchmaking, seasons | Update 1 |
| Seasonal events | Three-week story, rule and hero | Missing | High | Content tools, art | Launch |
| Rift Run | A solo build-as-you-go run | Missing | Medium | Offers, Twists, equal stats | Update 2 |
| Rift Lab | Short tests of strange rules | Missing | Low | Event tools | Later |
| Gauntlet | Three teams against linked bosses | Missing | Low | Large player rosters | Later |
| Guild Expedition | Weekly shared guild map | Missing | Low | Healthy guilds | Later |

### Progression and economy

| Feature | Brief description | Status | Importance | Depends on | When |
| --- | --- | --- | --- | --- | --- |
| Player levels and unlocks | XP opens slots and features | Implemented | Critical | Saving | Beta |
| Hero levels | Level 30 now; cap rises to 50 | Partial | Critical | Chapters 3 to 5 | Launch |
| Stars | 15% stats per star, with cosmetics to add | Partial | High | Balance, cosmetics | Beta |
| Hero Mastery | Use a hero to earn looks and story | Missing | High | Cosmetic art, statistics | Launch |
| Summons and pity | Automatic free summons, with gems for instant batches and rarity pity | Needs Redesign | Critical | Automatic summoning, new odds, full odds list | Beta |
| Offline rewards | Gold, XP and half-speed summons, capped at 8 hours | Partial | High | Saving | Beta |
| Daily tasks and weekly goals | Short optional goals with steady gems | Missing | Critical | Mode events | Beta |
| First-week rewards | Seven non-consecutive rewards | Missing | High | Saving | Beta |
| Achievements and collection score | Permanent goals across the game | Missing | Medium | Statistics | Launch |
| Season track | Eight-week free and paid rewards | Missing | Medium | Cosmetics, shop | Launch |
| Shop and cosmetics | Honest previews and purchases | Missing | High | Receipts, policy checks | Launch |
| Traits | One random personal bonus per hero | Missing | Medium | Steady hero balance | Later |
| Gear | A weapon and a charm for each hero | Missing | Medium | Traits, inventory screen, item art | Later |

### Social and multiplayer

| Feature | Brief description | Status | Importance | Depends on | When |
| --- | --- | --- | --- | --- | --- |
| Profiles and team viewing | Show identity and public teams | Missing | High | Saving, text safety | Launch |
| Friends and parties | Join, compare and stay together | Missing | High | Roblox friend and party tools | Launch |
| Guilds | Weekly goals, board and management | Missing | Medium | Cross-server data | Launch |
| Leaderboards | Friends, Duo, PvP and guild boards | Missing | Medium | Verified results | Launch |
| Quick signals | Cooperate without typing | Missing | High | Multiplayer HUD | Launch |
| Replays | Watch or share a stored fight | Missing | Medium | Versioned battle rules | Update 1 |
| Spectating | Watch a friend in the same server | Missing | Low | Replay viewer | Later |
| Trading | Safe event-item exchange | Missing | Low | Policy checks, trade records | Later |

### UI, polish and operations

| Feature | Brief description | Status | Importance | Depends on | When |
| --- | --- | --- | --- | --- | --- |
| Battle hub | Main menu and fights in one place | Needs Redesign | Critical | Scene art | Beta |
| Phone layout | Readable, reachable controls | Partial | Critical | Real phone tests | Beta |
| Scout and team builder | Enemy preview beside the team | Partial | High | Enemy art | Beta |
| Guided tutorial | First battle and timed lessons | Partial | Critical | Focus, meter, Codex | Beta |
| Settings and accessibility | Sound, text, motion and controls | Missing | Critical | Audio, UI text | Beta |
| Sound and music | Effects, themes and boss music | Missing | Critical | Audio direction | Beta |
| Controller support | Every action works without touch | Missing | Medium | Settled screens | Launch |
| Saving | Progress is stored by player | Partial | Critical | Published test | Beta |
| Art delivery and memory | Artwork loads safely on phones | Needs Redesign | Critical | Published phone test | Beta |
| Anti-cheat checks | Server decides fights and rewards | Implemented | Critical | Extend to new modes | Beta |
| Policy checks | Adapt sales and trades to each player | Missing | Critical | Shop | Launch |
| Analytics and live values | Learn from play and adjust safely | Missing | High | Published game | Beta |
| Translation | Two more languages after English | Missing | Medium | One text table | Update 1 |
| News and update page | Events, changes and known problems | Missing | Medium | Live schedule | Launch |

## Part 13: Recommended development roadmap

Protect the work, prove the new combat idea, then release a small polished beta. Multiplayer, paid features and the last chapters should wait until real players can save, return and enjoy that beta.

The order matters more than dates. Each phase has a gate, and work should not move to the next phase until the gate is passed.

*Diagram: Each phase must pass its gate before the next begins (Development roadmap: seven phases and their gates)*

### Phase 0: Secure the base

**Do first:**

1. Back up the uncommitted art and interface work, with Earl's approval.
2. Publish a private test build and test saving, rejoining and server moves.
3. Run it on at least one older phone and measure memory, loading and text size.
4. Choose the final art delivery method before making more atlases.
5. Bring the vault's hero count, roadmap and open questions up to date.

**Gate:** progress survives ten rejoin tests, and one full battle runs steadily on the test phone.

### Phase 1: Prove the fun

**Build small versions of:** smart auto, Focus, combo detection, the Rift meter and the new results screen. Use lettered circles where needed, because this phase tests decisions rather than looks.

Then rebalance the 28 kits with the simulator. Test the Rift meter against a version without it.

**Gate:** at least eight of ten new testers can name one combo and explain one loss. If the meter fails that test, simplify or remove it before making final effects.

### Phase 2: Make the beta complete

**Content:** chapters 1 and 2, Tower, Clock Boss, Practice and the first 30 Riddles. Include the first 17 heroes, 7 regular enemies and 3 bosses with finished art.

The suggested beta roster uses the 8 finished heroes plus Falconer, Mason, Beekeeper, Ice Fisher, Baker, Sniper, Lamplighter, Frost Knight and Timekeeper. It supports Burn, Chill, Mark, Poison, Shield and healing teams.

Riftwalker waits for art. Until then, Mythic summons stay off and their chance goes to Legendary. Timekeeper still comes only from shards.

**Systems:** Automatic summoning, Codex, star cosmetics, tasks, weekly goals, first-week rewards, settings, sound, analytics and the improved tutorial.

**Art needed:** 9 heroes, 7 regular enemies, 3 bosses, 2 chapter scenes, Tower and Clock Boss scenes. This is likely the longest part of the project.

**Gate:** a new player can play for an hour without help, missing art or a blocked path.

### Phase 3: Run the public beta

Start with invited testers, then open to the first allowed audience. Roblox currently releases new public games to age-checked players 16 and older. Its [publishing guide](https://create.roblox.com/docs/production/publishing/publish-games-and-places.md) lists the steps for all ages.

Those steps include account verification, two-step login, a content questionnaire and a review. They also need either two months of Roblox Plus or Premium, or a refundable 1,000 Robux fee. Start them early because Riftfall's teen-first audience depends on them.

Sell nothing during the first beta. Watch saving, difficulty, gem income, hero use and where players stop.

**Gate:** no known progress loss for two weeks, 30% of new players return the next day, and chapter 2 has no unfair wall.

### Phase 4: Build the full launch

Do this in order, because each step supports the next.

1. **Two-player base:** Friendly Duel, rejoin, quick signals, then Duo Tower.
2. **Remaining content:** chapters 3 to 5, 11 heroes, 8 regular enemies, 3 campaign bosses and 2 challenge bosses.
3. **Long-term goals:** Mastery, higher level cap, achievements, profiles and leaderboards.
4. **Community:** friends features, then guilds.
5. **Business and seasons:** receipts, policy checks, cosmetics, season track and the first event.

**Gate:** the story can be finished for free, a lost connection does not ruin Duo Tower, and every purchase passes a test order and a retry.

### Phase 5: First big update, live PvP

Add cross-server Casual and Ranked, rotating borrowed heroes, replays and season tiers. Use Friendly Duel data to settle first-turn advantage and fight length.

Run a four-week unranked preseason first. Ranked opens when the side that goes first wins between 48% and 52% of even matches.

### Phase 6: Grow carefully

Rift Run should be the second major update, because it adds replay value without needing many players online. Traits come next, then gear. After that, choose one large feature at a time from trading, Gauntlet, Guild Expedition or Rift Lab.

### What can wait

Spectating, controller polish for rare screens, more languages, extra guild tools and full voice acting can all wait. Walking lobbies, a fifth currency and larger teams should stay out of the plan.

### Dependencies that should not be skipped

| Before starting | Finish this | Reason |
| --- | --- | --- |
| Final combo effects | Rift meter playtest | The rule may change |
| The next hero atlases | Phone memory test | The art format may change |
| Duo Tower | Friendly Duel | It tests two live players with fewer parts |
| Ranked PvP | Balance data and duel tests | Poor fairness is hard to repair after launch |
| Selling gems | Full odds, receipts and policy checks | Protects players and the game |
| Leaderboards | Server-checked results | Prevents false scores |
| Guild Expedition | Active guilds | Empty guild features feel dead |
| Chapter 5 story | Approved villain and threat | The ending depends on them |

### The strongest version of Riftfall

The finished game wins by making small teamwork feel brilliant. A Common starts the plan, a favorite hero completes it, and the rift opens for one last move. Everything in this roadmap protects that moment, then gives players new reasons to create it.
