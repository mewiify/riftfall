-- After a hero balance change: re-fits the Daily Challenges that tests/challenge.luau now fails, keeping each one's name,
-- pool, enemies and trait. Only the enemy level changes, and the answer if a different pool team now does the job.
--   lune run tests/lune/challenge_refit SHARE SHARES [MARGIN]   prints "index scale F1,F2|B1,B2,B3" for every challenge it changed
-- tools/balance/challenges.py runs it on every CPU core and writes the result into src/server/DailyChallengeList.luau.
-- The rule is the one tests/challenge.luau checks, with the finder's margin: the answer wins 3% above the level and
-- the Power Fill and Auto Fill teams lose 3% below it.
local process = require("@lune/process")
require("./roblox")("tests/lune/ChallengeRefit.luau")(tonumber(process.args[1]) or 0, tonumber(process.args[2]) or 1, tonumber(process.args[3]))
