# Motion kit

Builds the full motion sets that `src/client/MotionPlayer.luau` plays. Each hero has a folder in `art/HeroSheets/<Hero>/Motion`:

| File | What it is |
|---|---|
| `parts.py` | Recuts the approved painting into `Sheet.png` and `regions.json` (needs numpy, opencv, cairocffi, Pillow, rectpack) |
| `rig.js` | The joints, and the hair, cloth and bag that swing on top |
| `clips.js` | Every move and its effects, written as a few key poses each. This is the file to edit |

Then run `node art/MotionKit/export.js Guard` (or `Skater`, `Mason`, `Falconer`, `Brewer`, `IceFisher`, `Beekeeper` or `Lancer`) (Node 22.15 or newer, plus Python with Pillow).
It rewrites `Rig`, `Sheet1..`, `Clips1..` and `Effects1..` in `src/client/GuardArt`, `src/client/SkaterMotion`, `src/client/MasonMotion`, `src/client/FalconerMotion`, `src/client/BrewerMotion`, `src/client/IceFisherMotion`, `src/client/BeekeeperMotion` or `src/client/LancerMotion`.
Each hero uses one 1024 px sheet embedded in the code, so nothing has to be uploaded.
