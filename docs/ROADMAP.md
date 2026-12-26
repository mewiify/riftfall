# Riftfall roadmap: now through launch and 3 updates

From the team checklist of December 18, 2026 ("Riftfall checklist: now through launch and 3 updates"). Items marked "Needs OK" are open decisions, not decided. No tuning numbers live here: the testing software sets them.

## 1. Terms used in this roadmap

- Needs OK: a decision that needs an explicit OK from at least one of the three devs (Earl, Gabr, Spencer) before anyone builds it. Every price needs Earl's OK. Anything touching save data or publishing needs an explicit OK.
- FE: front end work (screens, UI, art, animation). Earl prefers these.
- BE: backend work (balance, performance, server systems, save data). Gabr prefers these. Spencer fills gaps in either.
- Testing software: Gabr's nightly balancer and fast battle simulator. They set every tuning number.
- Hotspot file: a file several devs touch often. Claim it in docs/WORKING_ON.md before editing.
- Handoff feed: GitHub issue #6. Every session starts by reading it and ends by posting a handoff there.
- Summon: spending gems for a random hero. Pity: a rarity guaranteed after enough summons without it.
- Dupe: a duplicate copy of a hero. Merging dupes raises the hero's star level.
- Stars: a hero's star level, up to 5. Evolution: a one-time upgrade for a 5-star hero.
- Passive: a hero's always-on ability. Active skills: up to 2 per hero; some Commons have none.
- Smart Auto: the new Auto mode (PR #96, merged) that scores each possible move and picks the best. It wins more often than the old Auto and makes PvE easier.
- Rift Clash: two Mythics on one team weaken each other.
- DoT: damage over time.
- Wipe: resetting all player progress at launch.

## 2. Game facts the roadmap relies on

- Riftfall is a Roblox hero-collector auto-battler. Teams have 5 heroes in two rows: the front row gets bonus health, the back row gets bonus attack. Battles are turn-based and most players use Auto.
- Players start with 3 Common heroes (Herbalist, Guard, Stoker) plus some gems and gold.
- Players summon one hero or ten at a time with gems. Rarities: Common, Rare, Epic, Legendary, Mythic. Pity guarantees an Epic, a Legendary and a Mythic after enough summons, and the first 10-summon guarantees an Epic. The testing software sets all odds, pity counts and costs.
- 29 heroes:
  - Common (9): Brawler, Guard, Mason (tanks); Falconer, Skater, Stoker (DPS); Brewer, Drummer (support); Herbalist (healer).
  - Rare (7): Acrobat, Beekeeper, Lancer, Tracker (DPS); Bellringer, Ice Fisher (support); Baker (healer).
  - Epic (6): Duelist, Warden (tanks); Sniper, Storm Caller (DPS); Puppeteer (support); Lamplighter (healer).
  - Legendary (4): Frost Knight (tank); Alchemist, Pyre (DPS); Conductor (support).
  - Mythic (3): Riftwalker (DPS); Snowglobe Keeper, Timekeeper (support). Timekeeper is earned with shards from Boss Challenge, not summoned. Timekeeper is the strongest hero but needs one hero of every rarity on the team.
- Campaign: 5 chapters of 10 stages. Chapter 1 is the tutorial. The hardest walls are the 4-10 and 5-10 bosses, and small changes there swing them from wall to free win.

## 3. Decided (plan around these)

- Publish target: before the end of winter, about March 20, 2027, after a closed beta.
- Smart Auto (PR #96) is merged. All difficulty tuning uses it from now on.
- Difficulty goal: about half of players reach the end of the campaign (beat stage 5-10) within about 3 hours of play, while summoning a lot so dupes raise star levels. The testing software tunes toward this goal.
- The 4-10 and 5-10 bosses stay as they are until the nightly balancer and more testing agree on a change.
- Stars make each hero's passive stronger by boosting what that passive already does. For example, a heal passive heals more at each star. The testing software sets how much.
- The 5-star evolution changes from two paths (A or B) to a choice from every option for the hero's role:
  - DPS: raw attack, or DoT damage.
  - Tank: HP, damage reduction, or guard.
  - Support: buff potency, cooldown reduction, or an extra target.
  - Healer: heal amount, or overheal becomes a shield.
- All 19 heroes with old passive designs get new passives. Draft options are in the "Riftfall new hero passives" doc (https://claude.ai/artifact/WiLgJxowqCm6Fth3faTV2c). Earl picks one passive per hero.
- Mythic checkpoint: Gabr's nightly balancer runs each night. If Snowglobe Keeper and Riftwalker are still weaker than Timekeeper after the run on Friday night, December 18, 2026, Snowglobe Keeper gets reworked.
- Every one of the 29 heroes needs battle art before launch. About half have it now. Stoker now uses Blast Mitts. Guard, Sniper, Tracker, Pyre and Warden are getting new art. Concept art goes through the team Discord. 15 heroes have battle art in the repo (`src/client/HeroArt.luau`). These 14 still show the pencil-sketch stand-in (`SketchCard`) instead: Mason, Falconer, Brewer, Lancer, Bellringer, Ice Fisher, Baker, Duelist, Puppeteer, Lamplighter, Conductor, Riftwalker, Snowglobe Keeper and Timekeeper. Riftwalker's art is in open PR #95.
- Closed beta: friends and family, 10 to 20 people.
- At launch all progress is wiped. Beta players get an exclusive title and an exclusive profile border.
- Launch modes and their status are in section 4.
- Monetization at launch: gem packs; a paid season track (beside the existing free first-season track); cosmetics; a starter pack (one-time purchase: gems plus a guaranteed Epic); the convenience pass. 2x battle speed is free for everyone; 3x battle speed is part of the convenience pass. No prices are set; every price needs Earl's OK.
- Marketing at launch: Roblox ads, a Discord server, TikTok and YouTube Shorts clips, and launch codes (free gems for joining the Roblox group or for like goals).
- Update order and timing: Update 1 about 2 weeks after launch, Update 2 about 5 weeks after, Update 3 about 8 weeks after. Contents are in sections 8 to 10. A rebalance (if needed) and new codes can ride along in any update.
- Updates avoid nerfs and any change that makes heroes players already own worth less. This comes from the "Roblox update order research for Riftfall" doc (https://claude.ai/artifact/Mx8Qsshwk83UBgk9pp4tR9), which found that the worst backlash came from such changes, and that games keeping their launch players shipped a content update within about two weeks.
- Nobody is assigned items. Each dev's Claude chooses what to build. Tag items FE or BE so each dev can find theirs.

## 4. Mode status at launch

| Mode | At launch? | Current state | Work left |
| --- | --- | --- | --- |
| Campaign chapters 1-5 | Yes | Built, one painted battlefield per chapter | Difficulty tuning; "coming soon" after 5-10 |
| Tower | Yes | Built: endless, same for everyone, regular rule floors and boss floors | Final tuning |
| Boss Challenge | Yes | Built; drops Timekeeper shards | Final tuning |
| AFK rewards | Yes | Server side done | Hub screens (FE) |
| Dailies, codes, news, Codex | Yes | Built | Codex entries for new passives |
| Shop | Yes | Convenience pass, free first-season track, cosmetics built | Robux products and prices (Needs OK) |
| Duo Tower | Yes | Built, placeholder numbers | Final tuning (Needs OK) |
| Weekly Challenge | Yes | Built; shape not confirmed | Confirm shape (Needs OK), final tuning |
| Expeditions | Yes | Built, placeholder numbers | Final tuning (Needs OK) |
| Winter Tower (launch event, Jan 10 to 24) | Yes, winter theme without Christmas (Earl, 2026-12-22) | Built, placeholder numbers; pays bells for an event-hero banner | Real event fights, final tuning |
| Echo Duels (live PvP) | No, Update 2 | Built, switched off | Four decisions (section 9) |

## 5. Suggested phase dates (Needs OK)

- Now: December 18 to 24, 2026
- Before beta: December 26, 2026 to February 7, 2027
- Closed beta: February 8 to 28, 2027
- Launch readiness: March 1 to 14, 2027
- Launch day: a weekday, March 15 to 20, 2027
- Update 1: about week 2 after launch. Update 2: about week 5. Update 3: about week 8.

## 6. Checklist: now through launch

### Now
- [x] Merge Smart Auto (PR #96)
- [ ] Earl picks one new passive for each of the 19 heroes from the passives doc (Needs OK)
- [x] Friday night, December 18: read the balancer result; rework Snowglobe Keeper if it and Riftwalker still trail Timekeeper (Gabr: both reworked, D-178)
- [x] Decide Riftwalker: buff, rework or nothing (Gabr: rework, D-178)
- [x] Agree how star scaling works for passives, and whether it differs by rarity; the testing software sets the amounts (Earl, December 22: every star adds the same amount, same goal for every rarity)
- [x] Agree the role evolution options listed in section 3 (Earl, December 25: https://claude.ai/artifact/HeWoctqfGjjnxT8TjLytau)
- [ ] Agree how much summoning the first 3 hours should allow, as a goal for the testing software (Needs OK)
- [ ] Confirm the launch mode list in section 4 and the Weekly Challenge shape (Needs OK)
- [ ] Agree the wipe plus beta title and border plan (Needs OK, save data)
- [ ] Agree the phase dates in section 5 (Needs OK)
- [ ] Review PR #95 (Riftwalker art and motion) and PR #76 (AGENTS.md change), then merge or close

### Before beta: hero systems (BE)
- [x] Star scaling: each star boosts the hero's passive, data-driven per hero
- [x] Role-based evolution system replacing paths A and B
- [x] Plan for heroes already evolved on A or B in dev and beta saves (Earl, December 25: they stay paid and pick a new option for free)
- [ ] Implement the 19 new passives, with a Lune rule test for each
- [x] Rework Snowglobe Keeper if the Friday checkpoint calls for it (D-178)
- [ ] Rerun the balancer after passives, stars and evolutions land

### Before beta: difficulty and economy (BE)
- [ ] Add a time model to the simulator (for example: time per battle, summon and menu time) so it can report how many players finish within about 3 hours
- [ ] Let the testing software tune gold, gem and Rift Core income for heavy summoning in the first 3 hours (Needs OK)
- [ ] Retest the campaign with Smart Auto against the about-half-in-about-3-hours goal
- [ ] Ease 4-10 and 5-10 only after the balancer and playtests agree, in small steps (Needs OK)
- [ ] Let the testing software replace placeholder numbers in Expeditions, Duo Tower and Winter Tower (Needs OK)
- [ ] Build real event fights for Winter Tower

### Before beta: tech and safety (BE)
- [ ] Save safety: retries, session locking, autosave, save on server shutdown
- [ ] Server validates every summon, currency change, reward and purchase; rate-limit remotes
- [ ] Keep Echo Duels behind an off switch
- [ ] Analytics events: stage reached, time played, summons made, shop opened, purchases
- [ ] Store beta player IDs where the launch wipe won't touch them (Needs OK, save data)
- [ ] First performance pass on a low-end phone: battle frame rate, memory

### Before beta: screens (FE)
- [ ] AFK rewards hub screens
- [x] Show the passive at every star, and the evolution choice at 5 stars
- [ ] Shop screens: gem packs, paid season track, cosmetics, starter pack, convenience pass
- [ ] Battle speed: 2x free, 3x in the convenience pass
- [ ] Finish Expeditions, Duo Tower, Weekly Challenge and Winter Tower screens
- [ ] Beta title and profile border on profiles
- [ ] Team Power (proposed, Needs OK; FE and BE): show a rough power number for your team and the enemy team in battle, the team builder and stage select, with no win chance. Plan: [docs/design/team-power.md](design/team-power.md)
- [ ] Check every screen on phone, tablet and PC

### Before beta: art (FE)
- [ ] Battle art for the 14 heroes that still show the sketch stand-in: Mason, Falconer, Brewer, Lancer, Bellringer, Ice Fisher, Baker, Duelist, Puppeteer, Lamplighter, Conductor, Riftwalker, Snowglobe Keeper and Timekeeper
- [x] Finish Stoker’s Blast Mitts redesign for battle, loading, roster, party and summons
- [ ] Finish new art for Guard, Sniper, Tracker, Pyre and Warden
- [ ] Agree the art order, most-seen heroes first, for example the starters, then Epics and Legendaries (Needs OK)

### Before beta: content
- [ ] Codex entries for new passives and reworked heroes
- [ ] Beta codes and first news posts

### Closed beta (10 to 20 friends and family)
- [ ] Choose a separate beta place or a private server (Needs OK, publish)
- [ ] Publish the beta build there only (Needs OK, publish)
- [ ] Invite testers; one Discord channel for feedback and bugs
- [ ] Measure: how many finish 5-10 and how long it took, summons in the first 3 hours, star levels reached, where players quit, heroes used, purchase flows (tested in Studio, where test purchases are free), lost progress and errors
- [ ] Feed beta results into the testing software; tune once; ship a second beta build (Needs OK for balance changes)
- [ ] Record every tester's Roblox user ID for the title and border
- [ ] Exit criteria: no lost progress; finish rate close to the about-half-in-about-3-hours goal; no error that blocks a mode, purchase or reward

### Launch readiness
- [ ] Content: every launch mode in section 4 on final tuning; Echo Duels off
- [ ] Difficulty: final testing-software run with all changes in; signed off (Needs OK)
- [ ] Monetization: every product set up as a Robux product (each price Needs OK from Earl)
- [ ] Monetization: summon odds and pity shown before every summon
- [ ] Monetization: check Roblox's current rules on paid random items, including restricted regions, since Robux-bought gems pay for summons
- [ ] Monetization: every product granted on the server, safe from double grants
- [ ] Art: all 29 heroes; summon, hub and shop art; beta title and border; game icon and thumbnails
- [ ] Tech: second performance pass on a low-end phone; full-server test including Duo Tower with two real players; save safety recheck
- [ ] Tech: launch wipe written and tested on a copy of beta data (Needs OK, save data); beta title and border granted after the wipe
- [ ] Tech: Lune tests and nightly content suite green on main
- [ ] Publishing: Roblox maturity and compliance questionnaire; name, description, genre, icon, thumbnails; server size; rollback plan
- [ ] Publishing: final go from all three devs (Needs OK, publish)
- [ ] Marketing: Roblox group; Discord server (rules, announcements, codes, bugs); TikTok and Shorts clips (for example summon reveals, Mythic pulls, boss wins); launch codes (group join, plus like-goal codes since a game can't check who liked it)
- [ ] Marketing: Roblox ads budget and schedule (Needs OK, money)

### Launch day (a weekday, March 15 to 20, 2027)
- [ ] Agree who watches which hours of the first two days (coverage, not ownership)
- [ ] Run the wipe (Needs OK, save data), then grant the beta title and border
- [ ] Publish (Needs OK, publish)
- [ ] Post codes, the Discord announcement and clips; start ads (Needs OK, money)
- [ ] Watch errors, save failures, server memory and purchase grants; hotfix only blockers, each by PR
- [ ] Day 1 and week 1: check results against the about-half-in-about-3-hours goal and choose Update 1 fixes

## 7. Rule for every update

Avoid nerfs and changes that make heroes players already own worth less. Prefer buffing weak heroes. A rebalance (if needed) and new codes can ride along in any update.

## 8. Update 1, about 2 weeks after launch: QoL, performance, two new heroes
- [ ] QoL and bug fixes from beta and launch feedback (FE and BE)
- [ ] Performance fixes for the slowest phones (BE)
- [ ] Choose the two new heroes: rarity, role, theme (Needs OK)
- [ ] Their passives, star scaling and evolution options (BE, Needs OK)
- [ ] Their battle art and Codex entries (FE), started before launch
- [ ] Add them to the summon pool and rerun the balancer (BE)
- [ ] New codes and a news post

## 9. Update 2, about 5 weeks after launch: chapter 6 and Echo Duels
- [ ] Chapter 6 story and boss design (Needs OK)
- [ ] Chapter 6: ten stages and a new painted battlefield (FE)
- [ ] Chapter 6 tuned by the testing software to stay harder than 5-10 without becoming a wall (BE)
- [ ] Replace "coming soon" after 5-10
- [ ] Echo Duels: decide how stats are equalized (Needs OK)
- [ ] Echo Duels: decide which heroes are allowed (Needs OK)
- [ ] Echo Duels: decide the ranking system (Needs OK)
- [ ] Echo Duels: decide the rewards (Needs OK)
- [ ] Echo Duels: build what the decisions need and load-test live matches before switching it on (BE)
- [ ] Echo Duels: ranked screens and match flow (FE)

## 10. Update 3, about 8 weeks after launch: spring event
- [ ] Design a brand new spring event: mode, rules, currency (Needs OK)
- [ ] Spring event hero and its banner (Needs OK)
- [ ] Spring event screens and art (FE)
- [ ] Spring event fights and rewards tuned by the testing software (BE)
- [ ] Decide what happens to Winter Tower and unspent bells (Needs OK; save data if bells are removed)
- [ ] Spring codes and a news post

## 11. Risks

- Art volume: many heroes need new or first art before mid-March. This is the biggest schedule risk. Decide early whether launch waits or some heroes launch with emblems.
- New passives, star scaling and new evolutions all change hero power. Rerun the balancer after each lands.
- A 3-hour campaign ends fast; Tower, Duo Tower and dailies carry players until Update 1.
- Save data: the evolution change, the beta tester list, the wipe and any bell removal each need an explicit OK.
- Paid summons: odds display and regional rules must be right before publish.
- Most Roblox players are on phones; test performance and screens there.
