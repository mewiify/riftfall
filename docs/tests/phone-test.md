# Older phone test (plan id `phone-test`)

Done when: memory, loading time and text size have been measured on a real older phone. On Earl's calendar for
Tue Jan 5. Needs the private test build from `private-test.md` (a phone can't run Studio).

Use the oldest phone you can get, held **sideways** (landscape only: Riftfall doesn't support upright phones).
A phone with 3 GB of memory or less is the best test. Close other apps first.

The seconds and MB limits below are suggested starting points, not team decisions.

## Write down first
Phone model: ______ · Memory (GB): ______ · OS version: ______ · Wi-Fi or mobile data: ______

## Steps

| # | Do this | Record | Pass when |
|---|---------|--------|-----------|
| 1 | Start a timer, tap Play on the private test game. Stop when the hub (or the first battle, for a new account) is on screen and you can tap. | Seconds to playable. | Under 30 seconds on Wi-Fi. |
| 2 | Open the developer console: type `/console` in chat (or Roblox menu > Settings > Developer Console). Open **Memory**. | Total client memory (MB), and the **GraphicsTexture** / image lines. | Under about 1,500 MB total on a 3 GB phone; nothing keeps climbing while you sit still. |
| 3 | In the console **Log** tab, look for lines starting with `[ImageMemory]`. | Copy any such line. | No "out of image memory" warning. |
| 4 | Do a 10-summon and watch every reveal (don't skip). Check Memory again. | Memory after. | No crash, no blank hero cards, memory settles back down within a minute. |
| 5 | Play 3 campaign battles at 2x speed. | Does it stutter? Rough FPS (console **Stats** or the top-right counter if shown). | Smooth enough to follow; no freezes over a second. |
| 6 | Open every main menu once: Modes, Units, Events, Campaign, Summon, Rewards, Codex, Shop, News, Settings. | Any screen where text is cut off, overlaps, or a button is too small to tap with a thumb. | Every button tappable on the first try; no cut-off text. |
| 7 | Settings > Display: set text size to **Larger**. Repeat step 6 quickly. | Screens that break at Larger. | Still readable and nothing hidden. |
| 8 | Settings: turn on **Reduce effects**. Play one battle. | Does it feel smoother than step 5? | Not worse; effects simpler. |
| 9 | Lock the phone for 1 minute, then come back. | | The game is still connected, or reconnects without losing progress. |
| 10 | Play for 15 minutes in total. | Did the phone get hot, and battery used (%). | No crash in 15 minutes. |

Take a screenshot of anything that looks wrong and note which screen it was.

## Results
Load time: ______ s · Peak memory: ______ MB · ImageMemory warnings: ______ · Screens with problems: ______
Copy these results into the vault (Phase 0 test sheet) when done; Claude sessions don't edit `vault/`.
