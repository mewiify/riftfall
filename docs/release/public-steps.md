# Roblox public release steps (plan ids `public-steps`, `tagline`, `teen-trial`)

On Earl's calendar for Thu Jan 7, ahead of release on Sun Jan 10. These are account and game-page steps only a
person can do. **Publishing needs an explicit OK from Earl, Gabr or Spencer**, from merged, up-to-date `main`.
Roblox's rules change often: check each step against the Creator Hub page linked below on the day.

Riftfall is owned by the group **Cryptic Art Studios**.

## 1. Who can play: two tiers
Roblox has two audience tiers (Creator Hub docs, "Roblox Kids and Select",
https://create.roblox.com/docs/production/publishing/kids-and-select, read Dec 21 2026):

**On release day only the first tier can be open.** The second needs 100 engaged 16+ players first, so players
under 16 can't join on Jan 10 unless the expedited review is paid for and passed in time.

**Ages 16+ and trusted friends** (what Riftfall can open with on Jan 10):
- [ ] Owner account in good standing and at least 2 days old.
- [ ] Owner age-verified (face estimate or government ID).
- [ ] Content questionnaire: answer the first age-restricted question. "No" gives "Content May Vary" and opens
      to age-checked 16+ players.
- No fee, no 2-step and no evaluation needed for this tier.

**Under 16 (Kids and Select)**, which most of Riftfall's audience needs:
- [ ] Owner age-verified and **2-Step Verification on**.
- [ ] Full **Content Ratings Questionnaire**, with a result of Minimal, Mild or Moderate (Riftfall has cartoon fighting, no
      blood, preset-only guild chat, and paid random items: gems buy summons).
- [ ] Either Roblox Plus/Premium for 2 months in a row, or the one-time **refundable fee** (refunded 90 days
      after the game qualifies, or 90 days after paying if it never does).
- [ ] **Evaluation:** the game starts at 16+ only, and passes at **100 unique plays by highly engaged,
      age-checked 16+ players within 60 days** (an engaged player has account age, real playtime in Riftfall, and
      bought something anywhere on Roblox in the last 60 days). Progress: Creator Hub > Riftfall > Publish Settings
      > Manage Audience. This is plan task `teen-trial`.
- Optional: an expedited review for a one-time refundable 50,000 Robux, which skips the wait for 100 players.

## 2. Game page (Creator Hub > Riftfall > Configure)
- [ ] **Name and tagline** (see the options below).
- [ ] **Description:** what the game is in two lines, then what to do first, then codes and the group link.
- [ ] **Genre:** Strategy (or RPG); subgenre for hero collectors / tower defense style if offered.
- [ ] **Icon** 512 x 512 and **thumbnails** (at least 3, 1920 x 1080): a battle with combos, the summon
      reveal, the hub scene. No text that claims rewards the game doesn't give.
- [ ] **Devices:** Computer, Phone, Tablet, Console (controller support is in, PR 219; untested on a real pad).
- [ ] **Server size:** the team picks; 8 to 12 is a suggestion (Riftfall is mostly solo; Duo needs 2 per server).
- [ ] **Paid random items:** the summon screens show odds and pity before every summon (PRs 172, 176). Check
      once on the published build.
- [ ] **Privacy:** Public, only after the steps above and the team's go.

## 3. Taglines to pick from (`tagline`)
Roblox titles are short; most hero games put a tag in brackets. Pick one, or write your own:
1. `Riftfall [Hero Auto Battler]`
2. `Riftfall [Winter Event]` (while the Winter Tower runs, then back to option 1)
3. `Riftfall: Summon Heroes`
4. `Riftfall [CODES] Hero Battler`
5. `Riftfall [NEW] Hero Combos`

Share links: Creator Hub > Riftfall > Configure > Share links (or the game page "Share") makes a link per code
post, so each post's joins show up separately. Use one for every code post (Discord, TikTok, Shorts).

## 4. On release day
- [ ] Final go from the team, written on issue #6.
- [ ] Beta wipe and Founder frames (docs/tests/save-test.md, "Beta wipe"), with Gabr.
- [ ] **Set the season start:** in `src/shared/Progression/DuoTower.luau`, change `DuoTower.SEASON_START` from `nil` to
      the launch time in Unix seconds, and merge it before publishing. Without it, Tower and Duo Tower stay in
      preseason: no resets and no season rewards.
- [ ] Publish from `main`, then watch the F9 server log, saves and purchases for the first hours.

## Results
Questionnaire done: ______ · Rating: ______ · Tier open: ______ · Name used: ______ · Evaluation progress: ____ / 100
